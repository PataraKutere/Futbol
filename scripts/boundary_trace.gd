extends RefCounted
## Diagnostics ONLY. Active-play simulation seconds, not wall time or
## displayed football minutes. No decisions from this object feed the match.
const WINDOW:=3.0
const SAMPLE_PERIOD:=0.25
const MAX_TRAIL:=40
const MAX_EXITS:=24
const MAX_ATTEMPTS:=24
const WIDE_X:=24.5
const WIDE_Z:=43.0
const INNER_X:=22.5
const INNER_Z:=41.0
const HALF_X:=34.0
const HALF_Z:=52.5
const LOW_SPEED:=0.80
const LOW_DWELL:=0.40
const MAX_ATTEMPT_TIME:=8.0
var trail:Array[Dictionary]=[]
var exits:Array[Dictionary]=[]
var attempts:Array[Dictionary]=[]
var exit_counts:Dictionary={"Taç":0,"Aut":0,"Korner":0,"GOL":0}
var attempt_counts:Dictionary={"crossing":0,"intercepted":0,"shot":0,"stopped_or_slowed":0,"controlled_back_in":0,"controlled_before_wide":0,"goal":0,"unresolved":0}
var active:Dictionary={}
var serial:=0
var dropped_exits:=0
var dropped_attempts:=0
var sample_at:=-1.0
var low_since:=-1.0
var latch:=false

static func v3(v:Vector3)->Array:
	return [snappedf(v.x,0.01),snappedf(v.y,0.01),snappedf(v.z,0.01)]
static func wide(at:Vector3)->bool:
	return absf(at.x)>=WIDE_X or (absf(at.z)>=WIDE_Z and absf(at.x)>4.5)
static func inner(at:Vector3)->bool:
	return absf(at.x)<INNER_X and absf(at.z)<INNER_Z
static func nearest_gap(at:Vector3)->float:
	return minf(HALF_X-absf(at.x),HALF_Z-absf(at.z))
static func outward(at:Vector3,v:Vector3)->bool:
	return (absf(at.x)>=WIDE_X and v.x*signf(at.x)>0.75) or (absf(at.z)>=WIDE_Z and absf(at.x)>4.5 and v.z*signf(at.z)>0.75)

func prune(now:float)->void:
	while not trail.is_empty() and (now-float(trail[0].t)>WINDOW+0.0001 or trail.size()>MAX_TRAIL):
		trail.pop_front()

func event(now:float,kind:String,at:Vector3,v:Vector3,team:int,meta:Dictionary={})->void:
	var entry:Dictionary={"t":snappedf(now,0.001),"e":kind,"p":v3(at),"v":v3(v),"team":team}
	for key in meta: entry[key]=meta[key]
	# A manual tackle may report the same carrier from two legitimate hooks
	# in one physics tick. Keep the observation once, without suppressing a
	# distinct subsequent contact. Sample cadence and episode latch are
	# independently bounded.
	for i in range(trail.size()-1,maxi(-1,trail.size()-5),-1):
		var previous:Dictionary=trail[i]
		if float(previous.t)!=float(entry.t): break
		if previous==entry or (kind=="control" and previous.e==kind and previous.team==team and previous.get("player",-1)==entry.get("player",-2)):
			return
	trail.append(entry)
	prune(now)

func begin(now:float,basis:String,at:Vector3,v:Vector3,team:int)->void:
	if not active.is_empty(): return
	serial+=1
	active={"id":serial,"basis":basis,"started":snappedf(now,0.001),"start":v3(at),"team":team,
		"min_gap_m":nearest_gap(at),"entered_wide":wide(at),"max_planar_mps":Vector2(v.x,v.z).length(),"tags":[]}
	low_since=-1.0
	latch=true
	event(now,"attempt_start",at,v,team,{"basis":basis,"id":serial})

func finish(now:float,reason:String,at:Vector3,v:Vector3,team:int,detail:String="")->void:
	if active.is_empty(): return
	event(now,"attempt_end",at,v,team,{"reason":reason,"detail":detail,"id":active.id})
	var record:Dictionary=active.duplicate(true)
	record["end"]=v3(at)
	record["ended"]=snappedf(now,0.001)
	record["duration_s"]=snappedf(maxf(0,now-float(active.started)),0.001)
	record["min_gap_m"]=snappedf(minf(float(active.min_gap_m),nearest_gap(at)),0.01)
	record["max_planar_mps"]=snappedf(float(active.max_planar_mps),0.01)
	record["end_planar_mps"]=snappedf(Vector2(v.x,v.z).length(),0.01)
	record["reason"]=reason
	record["detail"]=detail
	record["trail"]=trail.duplicate(true)
	attempt_counts[reason]=int(attempt_counts.get(reason,0))+1
	attempts.append(record)
	if attempts.size()>MAX_ATTEMPTS:
		attempts.pop_front()
		dropped_attempts+=1
	active.clear()
	low_since=-1.0

# Opposing control terminates the old team's individual wide episode.
# Without this, a later rival clearance/shot can be attributed to the
# previous attack merely because both happen near the same touchline.
func observe_control_team(now:float,at:Vector3,v:Vector3,team:int)->void:
	if team<0 or active.is_empty() or int(active.team)<0 or int(active.team)==team: return
	finish(now,"intercepted",at,v,team,"measured opposing control ends wide possession")
	latch=false

func kick(now:float,kind:String,at:Vector3,prior_velocity:Vector3,team:int,number:int,target:Vector3,impulse_velocity:Vector3,receiver_number:int,source:String="foot")->void:
	observe_control_team(now,at,prior_velocity,team)
	# "requested_v" is the impulse input, never claimed as post-step motion.
	var meta:Dictionary={"player":number,"requested_v":v3(impulse_velocity),"receiver":receiver_number,"source":source}
	if source!="header": meta["target"]=v3(target)
	event(now,"accepted_"+kind,at,prior_velocity,team,meta)
	if kind=="shot":
		finish(now,"shot",at,prior_velocity,team,"accepted physical shot ended this attempt")
	elif kind=="pass":
		var wide_target:=source!="header" and absf(target.x)>=WIDE_X and absf(target.x)>absf(at.x)+2.0
		if wide_target or wide(at):
			begin(now,"accepted_pass_to_wide_target" if wide_target else "accepted_pass_from_wide_zone",at,prior_velocity,team)

func tag(now:float,label:String,at:Vector3,v:Vector3,team:int)->void:
	# Called only by a successful existing AI outlet, cross or clearance hook.
	begin(now,label,at,v,team)
	if not active.tags.has(label): active.tags.append(label)
	event(now,label,at,v,team)

func interception(now:float,at:Vector3,v:Vector3,from_team:int,by_team:int,number:int)->void:
	event(now,"receiver_intercepted",at,v,by_team,{"pass_team":from_team,"player":number})
	finish(now,"intercepted",at,v,by_team,"authoritative opposing receiver control")

func sample(now:float,at:Vector3,v:Vector3,last_touch:int,carrier_team:int)->void:
	observe_control_team(now,at,v,carrier_team)
	var speed:=Vector2(v.x,v.z).length()
	if inner(at) and active.is_empty(): latch=false
	if active.is_empty() and not latch and wide(at) and outward(at,v):
		begin(now,"measured_outward_ball_in_wide_zone",at,v,last_touch)
	if now>=sample_at:
		event(now,"sample",at,v,last_touch,{"carrier":carrier_team})
		sample_at=now+SAMPLE_PERIOD
	if active.is_empty(): return
	active.min_gap_m=minf(float(active.min_gap_m),nearest_gap(at))
	active.max_planar_mps=maxf(float(active.max_planar_mps),speed)
	active.entered_wide=bool(active.entered_wide) or wide(at)
	# An observed return inside the hysteresis band while actually controlled.
	if carrier_team>=0 and inner(at) and bool(active.entered_wide):
		finish(now,"controlled_back_in",at,v,carrier_team,"ball returned from measured wide zone to controlled interior")
		latch=false
		return
	# Accepted wide target that was controlled inside before reaching wide zone.
	# Wait a short time so the release frame is never counted as a failed pass.
	if carrier_team>=0 and inner(at) and not bool(active.entered_wide) and now-float(active.started)>=0.35:
		finish(now,"controlled_before_wide",at,v,carrier_team,"observed control inside before entering wide zone")
		latch=false
		return
	if carrier_team<0 and at.y<=0.30 and absf(v.y)<=0.40 and speed<=LOW_SPEED:
		if low_since<0.0: low_since=now
		elif now-low_since>=LOW_DWELL:
			finish(now,"stopped_or_slowed",at,v,last_touch,"free ground ball <=0.80 m/s for >=0.40 s")
			return
	else:
		low_since=-1.0
	if now-float(active.started)>=MAX_ATTEMPT_TIME:
		finish(now,"unresolved",at,v,last_touch,"8 s observation limit; no classified ending")

func crossed(now:float,result:String,at:Vector3,v:Vector3,last_touch:int,awarded_team:int)->void:
	# Called exclusively inside the actual existing boundary() award branches.
	var line:="goal_line" if result!="Taç" else "touchline"
	event(now,"boundary_"+result,at,v,last_touch,{"line":line,"awarded_team":awarded_team})
	var details:Dictionary={"t":snappedf(now,0.001),"result":result,"line":line,
		"side":"negative" if (at.x if result=="Taç" else at.z)<0 else "positive",
		"p":v3(at),"v":v3(v),"last_touch":last_touch,"awarded_team":awarded_team,
		"trail":trail.duplicate(true)}
	if not active.is_empty(): details["attempt_id"]=active.id
	exits.append(details)
	exit_counts[result]=int(exit_counts.get(result,0))+1
	if exits.size()>MAX_EXITS:
		exits.pop_front()
		dropped_exits+=1
	finish(now,"goal" if result=="GOL" else "crossing",at,v,last_touch,"actual boundary award: "+result)

func reset(now:float,at:Vector3,v:Vector3,last_touch:int,why:String)->void:
	finish(now,"unresolved",at,v,last_touch,why)
	trail.clear()
	low_since=-1.0
	latch=false
	sample_at=-1.0

func report(now:float,finished:bool,at:Vector3,v:Vector3,last_touch:int)->Dictionary:
	if finished:
		finish(now,"unresolved",at,v,last_touch,"match ended before classified event")
	prune(now)
	return {"schema":1,"time_unit":"active_play_sim_seconds","window_s":WINDOW,"sample_period_s":SAMPLE_PERIOD,
		"limits":{"trail":MAX_TRAIL,"exit_records":MAX_EXITS,"attempt_records":MAX_ATTEMPTS},
		"exit_counts":exit_counts.duplicate(),"attempt_counts":attempt_counts.duplicate(),
		"dropped_exits":dropped_exits,"dropped_attempts":dropped_attempts,
		"exits":exits.duplicate(true),"wide_attempts":attempts.duplicate(true),"active":active.duplicate(true)}
