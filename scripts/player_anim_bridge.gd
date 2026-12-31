class_name PlayerAnimBridge
extends RefCounted
# One physical-event input boundary for the weighted skeleton. It is independent
# of touch controls and can later drive imported AnimationTree clips as well.
enum Action { LOCOMOTION, RECEIVE, PASS, SHOOT, TACKLE, FEINT, SAVE, HEADER }
# First frame accepting a lower-priority transition at 60 Hz.
# A whistle always overrides this window. Impact is driven by physics.
const RELEASE_FRAME:=[0,4,7,10,13,6,17,12]
var impact_frame:=-1
var contacts:=0
var cross:=false
var windup_ticks:=0
var windup_total:=0
var follow_duration:=0.0

func frame_index()->int:
	return maxi(0,floori((duration-remaining)*60.0+0.0001))

func interruptible()->bool:
	# A lower-priority pose must not replace a committed kick before impact.
	if windup_ticks>0: return false
	var first:int=RELEASE_FRAME[active]
	if active==Action.TACKLE and duration>0.4: first=24
	if cross: first=9
	# A long preparation is not follow-through. Measure the recovery lock
	# from the actual contact frame for scheduled kicks.
	var recovery_frame:=frame_index()-impact_frame if windup_total>0 and impact_frame>=0 else frame_index()
	return remaining<=0 or recovery_frame>=first

func contact()->bool:
	if active==Action.LOCOMOTION or impact_frame>=0 or windup_ticks>0: return false
	impact_frame=frame_index()
	contacts+=1
	return true

func possession_lost()->void:
	if active in [Action.RECEIVE,Action.FEINT] or windup_ticks>0: clear()

var active:Action=Action.LOCOMOTION
var duration:=0.0
var remaining:=0.0
var power:=0.0
var side:=0.0
var technique:=""
var pace:=0.0
var dribble:=0.0
var sprint:=0.0
var blend:=0.0

func priority(action:Action) -> int:
	match action:
		Action.TACKLE,Action.SAVE: return 4
		Action.PASS,Action.SHOOT,Action.HEADER: return 3
		Action.FEINT: return 2
		Action.RECEIVE: return 1
	return 0

func trigger(action:Action,time:float,strength:float=0.5,lateral:float=0.0,style:String="") -> bool:
	if active!=Action.LOCOMOTION and remaining>0 and priority(action)<priority(active) and not interruptible():
		return false
	impact_frame=-1
	windup_ticks=0
	windup_total=0
	follow_duration=0.0
	cross=false
	active=action
	duration=maxf(time,0.01)
	remaining=duration
	power=clampf(strength,0,1)
	side=clampf(lateral,-1,1)
	technique=style
	blend=1.0
	return true

func begin_windup(action:Action,ticks:int,follow:float,strength:float,style:String="")->bool:
	if action not in [Action.PASS,Action.SHOOT] or ticks<1: return false
	if not trigger(action,float(ticks)/60.0+follow,strength,0.0,style): return false
	windup_ticks=ticks
	windup_total=ticks
	follow_duration=follow
	return true

func advance_windup()->bool:
	if windup_ticks<=0 or active not in [Action.PASS,Action.SHOOT]: return false
	windup_ticks-=1
	remaining=float(windup_ticks)/60.0+follow_duration
	return windup_ticks==0

func follow_progress()->float:
	if windup_total>0 and impact_frame>=0:
		return clampf(1.0-remaining/maxf(follow_duration,0.001),0,1)
	return progress()

func windup_progress()->float:
	return clampf(1.0-float(windup_ticks)/maxi(1,windup_total),0,1)

# Authored render-only action envelopes. Time is normalized against the
# existing physical impact, never used to decide if a ball can be struck.
static func contact_phases(t:float)->Vector3:
	var u:=clampf(t,0.0,1.0)
	return Vector3(smoothstep(0.0,0.48,u),smoothstep(0.10,0.58,u),smoothstep(0.52,1.0,u))

static func save_phases(t:float)->Vector3:
	var u:=clampf(t,0.0,1.0)
	# Reach, landing/load, recovery. End with no residual landing or reach,
	# allowing the ready/hold position underneath to remain continuous.
	return Vector3(1.0-smoothstep(0.20,0.93,u),smoothstep(0.08,0.42,u)*(1.0-smoothstep(0.55,1.0,u)),smoothstep(0.45,1.0,u))

func update(dt:float,speed:float,dribble_input:float) -> void:
	pace=move_toward(pace,maxf(speed,0),dt*20.0)
	dribble=move_toward(dribble,clampf(dribble_input,0,1),dt*10.0)
	sprint=smoothstep(3.8,7.4,pace)
	if active==Action.LOCOMOTION:
		blend=0
		return
	if windup_ticks>0: return
	remaining=maxf(0,remaining-dt)
	blend=1.0-smoothstep(0.55,1.0,follow_progress())
	if remaining<=0:
		clear()

func progress() -> float:
	return clampf(1.0-remaining/maxf(duration,0.01),0,1)

func clear() -> void:
	windup_ticks=0
	windup_total=0
	follow_duration=0.0
	impact_frame=-1
	cross=false
	active=Action.LOCOMOTION
	remaining=0
	duration=0
	blend=0
	power=0
	side=0
	technique=""
