extends RefCounted
## Optional application-side measurement, kept only in RAM. This is NOT
## hardware-to-photon latency, GPU present timing or a temperature sensor.
const BIN_US:=500
const BIN_LIMIT:=2000 # 0.5 ms bins through 1000 ms; final bin is open-ended
const SLOW_US:=20000
const SEVERE_US:=33333
static var session_opt_in:=false
static var completed_matches:Array[Dictionary]=[]
static var match_serial:=0
static var benchmark_active:=false
static var benchmark_results:Dictionary={}
static var benchmark_signature:=""

class Histogram extends RefCounted:
	var bins:=PackedInt32Array()
	var samples:=0
	var total_us:=0
	var max_us:=0
	var slow:=0
	var severe:=0
	func _init()->void:
		bins.resize(BIN_LIMIT+1)
	func add_us(us:int,allow_zero:bool=false)->void:
		if us<0 or (us==0 and not allow_zero): return
		var index:=mini(BIN_LIMIT,ceili(float(us)/BIN_US))
		bins[index]+=1
		samples+=1
		total_us+=us
		max_us=maxi(max_us,us)
		if us>SLOW_US: slow+=1
		if us>SEVERE_US: severe+=1
	func percentile_ms(q:float)->float:
		if samples==0: return -1.0
		var rank:=maxi(1,ceili(clampf(q,0,1)*samples))
		var seen:=0
		for i in range(bins.size()):
			seen+=bins[i]
			if seen>=rank: return float(i*BIN_US)/1000.0
		return -1.0
	func summary()->Dictionary:
		return {"samples":samples,"total_s":float(total_us)/1000000.0,
			"mean_ms":float(total_us)/float(samples)/1000.0 if samples>0 else -1.0,
			"p95_ms":percentile_ms(0.95),"p99_ms":percentile_ms(0.99),
			"max_ms":float(max_us)/1000.0 if samples>0 else -1.0,
			"average_fps":float(samples)*1000000.0/float(total_us) if total_us>0 else -1.0,
			"slow_pct":float(slow)*100.0/float(samples) if samples>0 else -1.0,
			"severe_pct":float(severe)*100.0/float(samples) if samples>0 else -1.0}

var frames:=Histogram.new()
var target_fps:=60
var missed_budget_frames:=0
var estimated_missed_slots:=0
var wall_started_us:=0
var wall_elapsed_s:=0.0
var quality_switches:=0
var final_scale:=1.0
var touch_reads:=Histogram.new()
var pending_actions:Dictionary={}
var dropped_touch_actions:=0
const MAX_PENDING_ACTIONS:=64
var start_clock:=0.0
var last_clock:=0.0
var duration_s:=240
var gaps:=0
var completed:=false
var result:Dictionary={}
var draw_samples:=0
var draw_sum:=0
var draw_max:=0
var next_draw_us:=0
# Actual fixed callback work. AI/team includes player animation; never add
# the overlapping animation subtotal to team time. Engine monitors include
# the other scene callbacks and solver. No GPU timings are inferred.
var script_ticks:=Histogram.new()
var team_work_total_us:=0
var animation_work_total_us:=0
var animation_calls:=0
var requested_frame_ranges:Dictionary={}
var effective_frame_ranges:Dictionary={}
var simulation_seconds:Dictionary={}
var engine_process_ms:=0.0
var engine_physics_ms:=0.0
var engine_monitor_samples:=0

func _init(clock:float=0.0,duration:int=240,cap:int=60)->void:
	start_clock=maxf(clock,0.0)
	last_clock=start_clock
	duration_s=maxi(1,duration)
	target_fps=cap if cap in [60,90,120] else 60
	wall_started_us=Time.get_ticks_usec()

func frame_us(us:int,requested_rate:int=1,effective_rate:int=1)->void:
	if completed or us<=0: return
	frames.add_us(us)
	# Rate is the actual label in the preceding sample interval. Each
	# bucket aggregates real wall time rather than averaged instantaneous FPS.
	add_frame_range(requested_frame_ranges,requested_rate,us)
	add_frame_range(effective_frame_ranges,effective_rate,us)
	var budget:=1000000.0/target_fps
	if us>budget*1.20: missed_budget_frames+=1
	estimated_missed_slots+=maxi(0,roundi(us/budget)-1)

func add_frame_range(ranges:Dictionary,rate:int,us:int)->void:
	if not ranges.has(rate): ranges[rate]=[0,0]
	ranges[rate][0]+=1
	ranges[rate][1]+=us

func script_tick(rate:int,delta:float,wall_us:int,team_us:int,pose_us:int,poses:int)->void:
	if completed: return
	script_ticks.add_us(wall_us,true)
	team_work_total_us+=maxi(0,team_us)
	animation_work_total_us+=maxi(0,pose_us)
	animation_calls+=maxi(0,poses)
	simulation_seconds[rate]=float(simulation_seconds.get(rate,0.0))+delta

func engine_monitor(process_seconds:float,physics_seconds:float)->void:
	if completed or not is_finite(process_seconds) or not is_finite(physics_seconds) or process_seconds<0.0 or physics_seconds<0.0: return
	engine_monitor_samples+=1
	engine_process_ms+=process_seconds*1000.0
	engine_physics_ms+=physics_seconds*1000.0

static func range_summary(ranges:Dictionary)->Dictionary:
	var result:Dictionary={}
	for rate in ranges:
		var data:Array=ranges[rate]
		result[rate]={"frames":int(data[0]),"wall_s":float(data[1])/1000000.0,"fps":float(data[0])*1000000.0/maxi(1,int(data[1]))}
	return result

func note_gap()->void:
	if completed: return
	gaps+=1
	discard_actions()

func queue_action(index:int,action:String,event_us:int)->void:
	if completed or event_us<=0: return
	if pending_actions.size()>=MAX_PENDING_ACTIONS and not pending_actions.has(index):
		dropped_touch_actions+=1
		return
	# Index is captured from the same accepted app action array. No keyboard
	# or gesture-start timestamps are interpreted as touch-to-action samples.
	pending_actions[index]={"action":action,"at":event_us}

func has_action(index:int)->bool:
	return not completed and pending_actions.has(index)

func consume_action(index:int,action:String,dispatch_us:int)->void:
	if not has_action(index): return
	var item:Dictionary=pending_actions[index]
	pending_actions.erase(index)
	if item.action!=action or dispatch_us<int(item.at):
		dropped_touch_actions+=1
		return
	touch_reads.add_us(dispatch_us-int(item.at),true)

func discard_actions()->void:
	dropped_touch_actions+=pending_actions.size()
	pending_actions.clear()

func draw_counter(now_us:int,draw_calls:int)->void:
	if completed or now_us<next_draw_us: return
	next_draw_us=now_us+1000000
	# A zero/unavailable renderer counter is not a measured draw-call count.
	if draw_calls<=0: return
	draw_samples+=1
	draw_sum+=draw_calls
	draw_max=maxi(draw_max,draw_calls)

func finalize(clock:float,score:Array)->Dictionary:
	if completed: return result
	completed=true
	wall_elapsed_s=float(Time.get_ticks_usec()-wall_started_us)/1000000.0
	discard_actions()
	match_serial+=1
	result={"id":match_serial,"score":score.duplicate(),"duration_s":duration_s,
		"start_clock":start_clock,"end_clock":clock,
		"coverage_pct":clampf((clock-start_clock)*100.0/duration_s,0.0,100.0),
		"gaps":gaps,"frames":frames.summary(),"target_fps":target_fps,
		"wall_elapsed_s":wall_elapsed_s,"missed_budget_pct":float(missed_budget_frames)*100.0/frames.samples if frames.samples>0 else -1.0,
		"estimated_missed_slots":estimated_missed_slots,"quality_switches":quality_switches,"final_scale":final_scale,"touch":touch_reads.summary(),
		"dropped_touch_actions":dropped_touch_actions,"draw_samples":draw_samples,
		"draw_mean":float(draw_sum)/float(draw_samples) if draw_samples>0 else -1.0,
		"draw_max":draw_max if draw_samples>0 else -1,
		"script_ticks":script_ticks.summary(),"team_ms_tick":float(team_work_total_us)/maxi(1,script_ticks.samples)/1000.0,
		"animation_ms_tick":float(animation_work_total_us)/maxi(1,script_ticks.samples)/1000.0,"animation_calls":animation_calls,
		"requested_rates":range_summary(requested_frame_ranges),"effective_rates":range_summary(effective_frame_ranges),
		"simulated_seconds":simulation_seconds.duplicate(),"engine_monitor_samples":engine_monitor_samples,
		"engine_process_ms":engine_process_ms/maxi(1,engine_monitor_samples),"engine_physics_ms":engine_physics_ms/maxi(1,engine_monitor_samples)}
	completed_matches.append(result.duplicate(true))
	if benchmark_active and frames.samples>0 and result.coverage_pct>=99.0 and start_clock<0.1:
		benchmark_results[target_fps]=result.duplicate(true)
	while completed_matches.size()>2: completed_matches.pop_front()
	return result

static func percentile_text(ms:float)->String:
	if ms<0.0: return "—"
	if ms>=float(BIN_LIMIT*BIN_US)/1000.0: return "≥1000"
	return "~%.1f"%ms

static func history()->Array[Dictionary]:
	return completed_matches

static func benchmark_history()->Array[Dictionary]:
	var reports:Array[Dictionary]=[]
	for cap in [60,90,120]:
		if benchmark_results.has(cap): reports.append(benchmark_results[cap])
	return reports

static func arm_benchmark(signature:String)->void:
	if benchmark_signature!=signature:
		benchmark_results.clear()
		benchmark_signature=signature
	session_opt_in=true
	benchmark_active=true
