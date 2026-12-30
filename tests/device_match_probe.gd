extends SceneTree
const Probe=preload("res://scripts/device_match_probe.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS DEVICE_PROBE ",label)
	else:
		failures+=1
		push_error("FAIL DEVICE_PROBE "+label)

func event(hud,id:int,position:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=position
	e.pressed=pressed
	hud._input(e)

func ticks(n:int)->void:
	for i in range(n): await physics_frame

func run()->void:
	Probe.session_opt_in=false
	Probe.completed_matches.clear()
	Probe.match_serial=0
	var p:=Probe.new(0.0,240)
	for i in range(80): p.frame_us(16667)
	for i in range(15): p.frame_us(25000)
	for i in range(5): p.frame_us(50000)
	p.frame_us(-1)
	p.frame_us(0)
	var s:=p.frames.summary()
	check(int(s.samples)==100 and is_equal_approx(float(s.total_s),1.95836),"exact wall interval total, excludes invalid zero/negative process intervals")
	check(is_equal_approx(float(s.average_fps),100000000.0/1958360.0),"FPS computed from total wall time, not averaged instantaneous FPS")
	check(s.p95_ms==25.0 and s.p99_ms==50.0 and s.max_ms==50.0,"nearest-rank bounded p95/p99 and real maximum")
	check(s.slow_pct==20.0 and s.severe_pct==5.0,"slow >20ms and severe >33.333ms fractions")
	var large:=Probe.Histogram.new()
	large.add_us(1500000)
	check(large.max_us==1500000 and Probe.percentile_text(large.percentile_ms(0.99))=="≥1000","histogram overflow clearly labelled, long stall retained in exact maximum")
	check(large.bins.size()==Probe.BIN_LIMIT+1 and p.frames.bins.size()==2001,"fixed 2001-bin storage")
	p.queue_action(0,"PAS",1000)
	p.consume_action(0,"PAS",9000)
	p.queue_action(1,"ŞUT",10000)
	p.consume_action(1,"ŞUT",10000)
	p.queue_action(2,"PAS",20000)
	p.consume_action(2,"LOB",22000)
	p.queue_action(3,"PAS",23000)
	p.note_gap()
	check(p.touch_reads.samples==2 and is_equal_approx(p.touch_reads.summary().mean_ms,4.0) and p.touch_reads.percentile_ms(0.95)==8.0,"only exact dispatch tokens count, including zero-resolution same-tick event")
	check(p.dropped_touch_actions==2 and p.pending_actions.is_empty() and p.gaps==1,"mismatch and gap discarded, not counted as response")
	p.draw_counter(1,123)
	p.draw_counter(500000,400)
	p.draw_counter(1000001,141)
	p.draw_counter(2000001,0)
	check(p.draw_samples==2 and p.draw_sum==264 and p.draw_max==141,"draw counters sampled at most once per wall second and invalid zero ignored")
	var first:=p.finalize(240.0,[2,1])
	p.finalize(240.0,[9,9])
	check(Probe.history().size()==1 and first.score==[2,1] and first.coverage_pct==100.0,"completion snapshot idempotent, real score and coverage")
	var second:=Probe.new(60.0,240)
	second.frame_us(20000)
	second.finalize(240.0,[0,0])
	var third:=Probe.new(0.0,360)
	third.frame_us(18000)
	third.finalize(360.0,[3,1])
	check(Probe.history().size()==2 and Probe.history()[0].coverage_pct==75.0 and Probe.history()[1].duration_s==360,"two-match RAM history bounded; partial coverage visible")
	Probe.completed_matches.clear()
	Probe.match_serial=0
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	var h=m.controls
	check(not h.telemetry_enabled and h.device_probe==null,"normal mode allocates no match histogram")
	# Real HUD InputEventScreenTouch path, rather than a direct telemetry flag.
	event(h,100,h.telemetry_button().get_center(),true)
	event(h,100,h.telemetry_button().get_center(),false)
	check(h.telemetry_enabled and h.device_probe!=null and Probe.session_opt_in,"Performance touch opts into current and subsequent matches")
	m.restart=""
	m.ball.freeze=false
	m.user.position=Vector3(0,0.02,0)
	m.user.velocity=Vector3.ZERO
	m.user.facing=Vector3.FORWARD
	for p2 in m.players:
		if p2!=m.user:
			p2.position=Vector3(-25.0 if p2.team==0 else 25.0,0.02,20.0)
			p2.velocity=Vector3.ZERO
	m.reset_ball(Vector3(0,0.14,-0.6))
	m.restart=""
	m.ball.freeze=false
	m.carrier=m.user
	m.cooldown=0.0
	m.touch_delay=0.0
	event(h,101,h.btns["PAS"]*h.size,true)
	event(h,101,h.btns["PAS"]*h.size,false)
	check(h.device_probe.pending_actions.size()==1,"screen event accepted and timestamped at actual HUD action index")
	await ticks(3)
	check(h.device_probe.touch_reads.samples==1 and h.device_probe.pending_actions.is_empty(),"real next match physics dispatch consumes action measurement exactly once")
	var keyboard:=InputEventKey.new()
	keyboard.keycode=KEY_E
	keyboard.pressed=true
	h._input(keyboard)
	await ticks(3)
	check(h.device_probe.touch_reads.samples==1,"keyboard action is not incorrectly reported as touchscreen latency")
	var before_gap:int=h.device_probe.gaps
	h._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var samples_before:int=h.device_probe.frames.samples
	h.device_process_frame()
	check(h.device_probe.gaps==before_gap+1 and h.telemetry_last_tick==0 and h.device_probe.frames.samples==samples_before,"focus-out interval excluded")
	h._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	h.device_process_frame()
	check(h.telemetry_last_tick>0 and h.device_probe.frames.samples==samples_before,"first frame after focus reanchors timestamp without fake stall")
	m.restart=""
	m.half=true
	m.clock=float(m.match_duration_seconds)-0.004
	await ticks(3)
	check(m.finished and Probe.history().size()==1 and h.device_probe.completed,"actual completion branch freezes first report")
	var held_samples:int=h.device_probe.frames.samples
	await process_frame
	check(h.device_probe.frames.samples==held_samples,"match-end viewing time not included in match measurement")
	h.actions.append("RESET")
	await ticks(3)
	await process_frame
	check(not m.finished and h.device_probe!=null and not h.device_probe.completed and Probe.history().size()==1,"practice rematch automatically starts second opt-in report")
	m.restart=""
	m.half=true
	m.clock=float(m.match_duration_seconds)-0.004
	await ticks(3)
	check(m.finished and Probe.history().size()==2 and h.device_probe.completed,"second actual completion exposes both completed matches")
	var lines:PackedStringArray=h.device_result_lines(Probe.history()[1])
	check(lines[1].contains("FPS") and lines[2].contains("p99") and lines[3].contains("kare") and lines[5].contains("fizik"),"compact result labels distinguish frame stats and app-side touch")
	h.size=Vector2(1280,576)
	h.inset=44
	h.safe_top=22
	h.safe_bottom=16
	var rect:Rect2=h.device_summary_rect()
	check(rect.position.x>=h.inset and rect.end.x<=h.size.x-h.inset and rect.position.y>=h.safe_top and rect.end.y<=h.size.y-h.safe_bottom,"20:9 result panel respects actual safe insets")
	m.queue_free()
	await process_frame
	var next_match=load("res://main.tscn").instantiate()
	root.add_child(next_match)
	await process_frame
	var next_hud=next_match.controls
	check(next_hud.telemetry_enabled and next_hud.device_probe!=null and Probe.history().size()==2,"actual new match scene retains opt-in and two RAM results")
	next_hud.touch(102,next_hud.telemetry_button().get_center(),true)
	check(not next_hud.telemetry_enabled and next_hud.device_probe==null and not Probe.session_opt_in,"explicit opt-out frees current measurement and prevents next-match sampling")
	next_match.queue_free()
	await process_frame
	Probe.completed_matches.clear()
	Probe.match_serial=0
	print("DEVICE_MATCH_PROBE %d/%d passed"%[checks-failures,checks])
	quit(failures)
