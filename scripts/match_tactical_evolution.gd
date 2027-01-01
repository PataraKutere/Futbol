extends RefCounted
## Match-only coaching plan. Identity remains fixed; actual role positions
## adapt with a short confirmation window, not a different saved player.
const BASE:="BASE"
const CHASING:="CHASING"
const FINAL_PUSH:="FINAL_PUSH"
const TIRED_CHASE:="TIRED_CHASE"
const PROTECT:="PROTECT"
const MANAGE:="MANAGE"
const HIGH_PRESS:="HIGH_PRESS"
const BREAK_BLOCK:="BREAK_BLOCK"
const REST_DEFENCE:="REST_DEFENCE"
const SIDE_COVER:="SIDE_COVER"
const SAMPLE_TICKS:=30
const CONFIRM_TICKS:=90

var phase:String=BASE
var candidate:String=BASE
var candidate_since:int=-100
var last_tick:int=-100
var previous_margin:int=0
var previous_identity:String=""
var previous_rival:String=""
var previous_minute:float=-1.0

static func desired(identity:String,rival:String,margin:int,minute:float,fitness:float,current:String=BASE)->String:
	# Earlier urgency when two goals behind. Tired teams still advance support
	# but do not spend the rest of the match in an exhausted high press.
	var trailing:=margin<0 and (minute>=64.0 or (margin<=-2 and minute>=45.0))
	if trailing:
		if fitness<(0.50 if current==TIRED_CHASE else 0.40): return TIRED_CHASE
		# The last five minutes call for more midfield commitment only if
		# the side still has the legs. A narrow deficit at 70 minutes does
		# not justify sacrificing rest defence or sprinting every player.
		if minute>=85.0 and fitness>=(0.48 if current==FINAL_PUSH else 0.56): return FINAL_PUSH
		return CHASING
	if margin>0 and (minute>=69.0 or (margin>=2 and minute>=54.0)): return PROTECT
	if minute>=50.0 and fitness<(0.53 if current==MANAGE else 0.42): return MANAGE
	if identity=="PRESS" and fitness>=(0.51 if current==HIGH_PRESS else 0.64) and minute<78.0 and margin<=0 and rival!="COUNTER": return HIGH_PRESS
	if rival=="LOW_BLOCK" and margin<=0 and minute>=18.0: return BREAK_BLOCK
	if rival=="COUNTER": return REST_DEFENCE
	if rival=="WIDE": return SIDE_COVER
	return BASE

func update(tick:int,identity:String,rival:String,margin:int,minute:float,fitness:float)->bool:
	var context_changed:=previous_identity!=identity or previous_rival!=rival or previous_margin!=margin or minute<previous_minute
	if not context_changed and tick-last_tick<SAMPLE_TICKS: return false
	last_tick=tick
	previous_identity=identity
	previous_rival=rival
	previous_margin=margin
	previous_minute=minute
	var next:=desired(identity,rival,margin,minute,fitness,phase)
	if next!=candidate:
		candidate=next
		candidate_since=tick
	if next==phase: return false
	# A score change or loaded match can alter its plan immediately; ordinary
	# minute/fatigue thresholds must remain stable for 1.5 physical seconds.
	if not context_changed and tick-candidate_since<CONFIRM_TICKS: return false
	phase=next
	return true

func apply(base:Dictionary)->Dictionary:
	if phase==BASE: return base
	var out:=base.duplicate()
	out["formation_phase"]=phase
	# Bounded deltas to team instructions, never acceleration, kick power,
	# tackle/foul, match events or the human player's input.
	match phase:
		HIGH_PRESS:
			out.press_drive=clampf(float(out.get("press_drive",0.0))+0.12,0.0,1.0)
			out.screen=clampf(float(out.screen)-0.25,2.8,7.5)
		FINAL_PUSH:
			out.press_drive=clampf(float(out.get("press_drive",0.0))+0.16,0.0,1.0)
			out.screen=clampf(float(out.screen)-0.35,2.8,7.5)
			out["progress_preference"]=clampf(float(out.get("progress_preference",0.0))+0.07,-0.25,0.40)
		CHASING:
			out.press_drive=clampf(float(out.get("press_drive",0.0))+0.10,0.0,1.0)
			out.screen=clampf(float(out.screen)-0.25,2.8,7.5)
		TIRED_CHASE,MANAGE:
			out.press_drive=float(out.get("press_drive",0.0))*0.68
			out.press_min_stamina=clampf(float(out.get("press_min_stamina",0.2))+0.08,0.20,0.62)
			out.screen=clampf(float(out.screen)+0.55,2.8,7.5)
		PROTECT:
			out.press_drive=float(out.get("press_drive",0.0))*0.72
			out.screen=clampf(float(out.screen)+0.60,2.8,7.5)
		REST_DEFENCE:
			out.screen=clampf(float(out.screen)+0.40,2.8,7.5)
		SIDE_COVER:
			out.screen=clampf(float(out.screen)+0.25,2.8,7.5)
	return out

# Home slots are stable and keep their existing identity. Only off-ball role
# targets are adjusted; the caller still applies normal legal-run bounds.
static func attack_delta(home:Vector3,ball:Vector3,side:float,phase_name:String)->float:
	var depth:=absf(home.z)
	var wide:=absf(home.x)>=20.0
	var near_flank:=wide and absf(ball.x)>9.0 and signf(home.x)==signf(ball.x)
	var anchor:=depth>=19.0 and depth<27.0 and absf(home.x)<15.0 and home.x>=0.0
	var front_outlet:=depth<12.0 and absf(home.x)<10.0 and home.x>=0.0
	if depth>=27.0:
		# Preserve both centre-backs and far-side fullback. Only the near
		# flank can join after the ball has actually reached forward space.
		if phase_name in [CHASING,FINAL_PUSH] and near_flank and ball.z*side>8.0: return 3.0 if phase_name==FINAL_PUSH else 2.2
		if phase_name in [PROTECT,REST_DEFENCE,MANAGE,TIRED_CHASE]: return -1.5
		return 0.0
	match phase_name:
		FINAL_PUSH: return 1.8 if depth<12.0 else (0.0 if anchor else 4.2)
		CHASING: return 1.2 if depth<12.0 else (0.0 if anchor else 3.0)
		TIRED_CHASE: return 0.6 if depth<12.0 else (0.0 if anchor else 1.8)
		PROTECT: return (-0.6 if front_outlet else -3.8) if depth<12.0 else (-3.2 if anchor else -2.2)
		MANAGE: return -0.8 if depth<12.0 else -1.9
		BREAK_BLOCK: return 1.8 if depth>=12.0 and not anchor else 0.0
		REST_DEFENCE: return -3.8 if anchor else 0.0
		_: return 0.0

static func defence_delta(home:Vector3,ball:Vector3,side:float,phase_name:String)->Vector3:
	var depth:=absf(home.z)
	var front:=depth<12.0
	var middle:=depth>=12.0 and depth<27.0
	var front_outlet:=front and absf(home.x)<10.0 and home.x>=0.0
	var dx:=0.0
	var forward:=0.0
	match phase_name:
		HIGH_PRESS: forward=2.0 if front else (1.3 if middle else 0.0)
		FINAL_PUSH: forward=2.3 if front else (1.7 if middle else 0.0)
		CHASING: forward=1.5 if front else (1.2 if middle else 0.0)
		TIRED_CHASE: forward=0.4 if front else (-0.4 if middle else -0.6)
		PROTECT: forward=(-1.0 if front_outlet else -6.2) if front else (-2.0 if middle else -0.7)
		MANAGE: forward=(-0.8 if front_outlet else -3.8) if front else (-1.5 if middle else -0.5)
		REST_DEFENCE: forward=-1.0 if middle else 0.0
		SIDE_COVER:
			# The far fullback tucks in during a real flank attack, leaving
			# near defender + screener to handle the ball-side corridor.
			if depth>=27.0 and absf(home.x)>=20.0 and absf(ball.x)>17.0 and signf(home.x)!=signf(ball.x):
				dx=-signf(home.x)*2.4
	return Vector3(dx,0,forward*side)
