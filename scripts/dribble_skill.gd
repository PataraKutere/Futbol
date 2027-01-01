extends RefCounted
## Dedicated dribble action. A requested direction is never replaced by AI.
## The physics caller must first confirm real close grounded boot contact.
const DURATION:=0.24
const CONTACT_OPEN:=0.067
const CONTACT_CLOSE:=0.20
const MAX_REACH:=0.98
const EXIT_DURATION:=0.38
const MAX_HEIGHT:=0.34
static func technique(direction:Vector3,facing:Vector3,pace:float)->String:
	if direction.dot(facing)<-0.35: return "chop_cut"
	if pace>5.2: return "step_over"
	if pace<2.2 and absf(direction.dot(facing.cross(Vector3.UP)))>0.68: return "sole_roll"
	return "body_feint"

static func stamina_cost(kind:String,pace:float,skill:float)->float:
	var base:=0.043
	if kind=="step_over": base=0.071
	elif kind=="chop_cut": base=0.058
	elif kind=="sole_roll": base=0.036
	return (base+smoothstep(3.5,7.4,pace)*0.018)/clampf(skill,0.65,1.4)

static func recovery(skill:float,stamina:float)->float:
	return lerpf(0.94,0.62,smoothstep(0.65,1.35,skill))+0.24*(1.0-stamina)

static func choose_neutral(facing:Vector3,opponent_offset:Vector3)->Vector3:
	if not opponent_offset.is_finite() or opponent_offset.length()>2.6 or opponent_offset.normalized().dot(facing)<0.25:
		return (facing*0.56+facing.cross(Vector3.UP)*0.83).normalized()
	var lateral:=facing.cross(Vector3.UP)
	var side:float=-1.0 if opponent_offset.dot(lateral)>0.0 else 1.0
	return (facing*0.55+lateral*side*0.83).normalized()

# Control quality is a continuous physical response, not a success roll.
# A weaker foot retains more of the incoming momentum. Pressure and an
# abrupt cut at full pace reduce correction; no defender is frozen or moved.
static func response(kind:String,direction:Vector3,facing:Vector3,actor_velocity:Vector3,incoming:Vector3,skill:float,stamina:float,path_clearance:float,opponent_ball_gap:float,foot_factor:float=1.0)->Dictionary:
	var pace:=actor_velocity.length()
	var turn:=1.0-clampf((direction.dot(facing)+1.0)*0.5,0.0,1.0)
	var pressure:=1.0-smoothstep(0.40,1.65,path_clearance)
	var quality:=clampf(0.72+0.58*(skill-1.0)-0.27*pressure-0.19*turn*smoothstep(2.0,7.4,pace)-0.12*(1.0-stamina),0.18,0.97)
	# Only the measured contacting foot matters. Lower correction retains
	# more real momentum, especially in a crowded high-speed cut.
	quality=clampf(quality-(1.0-clampf(foot_factor,0.86,1.0))*(0.50+0.35*pressure+0.20*turn),0.18,0.97)
	var touch_speed:=3.7
	match kind:
		"sole_roll": touch_speed=2.45
		"chop_cut": touch_speed=3.30
		"step_over": touch_speed=lerpf(4.5,6.4,smoothstep(3.0,7.4,pace))
		_: touch_speed=lerpf(3.1,5.0,smoothstep(1.5,6.5,pace))
	# In tight but still playable corridors, use a shorter contact rather
	# than the open-space touch. No direction change or forced success.
	var tight:=1.0-smoothstep(0.58,1.65,path_clearance)
	var compact:=lerpf(0.86,0.68,smoothstep(0.65,1.35,skill))
	touch_speed*=lerpf(1.0,compact,tight)
	var desired:=direction*touch_speed+actor_velocity*0.13
	var correction:=(incoming.lerp(desired,quality)-incoming).limit_length(8.0+3.0*clampf(skill,0.6,1.4))
	var outgoing:=incoming+correction
	# An actual opponent in the intended receiving corridor makes this a
	# contested loose touch. Ordinary ownership rules, not the skill, decide
	# whose foot reaches it next. No random success and no guaranteed steal.
	var contested:=opponent_ball_gap<0.95 and path_clearance<0.58
	return {"velocity":outgoing,"quality":quality,"contested":contested}
