extends RefCounted
## 0.19 controlled-athlete execution. Player.skill() already represents
## the actual effective career rating (60 => 1.0); these effects apply at
## existing physical contact points. No reach, ball drag, recipient, or
## controller target is changed here.
const RATING_LOW:=0.775 # 35 attribute under the existing Player.skill mapping
const RATING_HIGH:=1.351 # 99 attribute

static func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0,v.z)

static func weakness(skill:float)->float:
	return clampf((1.0-skill)/(1.0-RATING_LOW),0.0,1.0)

static func mastery(skill:float)->float:
	return clampf((skill-1.0)/(RATING_HIGH-1.0),0.0,1.0)

# GroundPass.speed_for clamps its input to 0.90..1.15. Stretch the existing
# legal career range into that exact envelope so progression at both ends
# still changes real pass pace, without raising the reference speed cap.
static func pass_quality(skill:float)->float:
	return 1.0-0.10*weakness(skill)+0.15*mastery(skill)

# A weaker technique loses extra contact weight only under real nearby
# opponents, especially awkward body angle/fatigue. Neutral 60 and above
# keep the established contact envelope; the solver uses the same weight
# so a pass is never silently redirected to a different recipient.
static func hurried_weight(skill:float,heading:Vector3,facing:Vector3,pressure_gap:float,stamina:float,scale:float=1.0)->float:
	var weak:=weakness(skill)
	if weak<=0.0: return 1.0
	var pressure:=1.0-smoothstep(0.80,2.25,pressure_gap)
	var awkward:=1.0-clampf(flat(heading).normalized().dot(flat(facing).normalized()),0.0,1.0)
	return 1.0-scale*weak*pressure*(0.07+0.06*awkward+0.03*(1.0-clampf(stamina,0.0,1.0)))

# Flight duration varies with technique while the physical ballistic
# solver still lands at the requested directional target.
static func delivery_time_scale(skill:float)->float:
	return 1.0+0.12*weakness(skill)-0.08*mastery(skill)

# Powerful technique previously overwrote the player's shot stat.
# Retain the old 25..29 neutral profile and original engine speed cap.
static func power_shot_speed(power:float,skill:float)->float:
	return clampf(lerpf(25.0,29.0,clampf(power,0.0,1.0))*(1.0-0.16*weakness(skill)+0.10*mastery(skill)),12.0,29.0)

# Bounded contact bias for a weaker player in real difficulty: poor
# plant-foot alignment pulls the shot toward the natural facing; side
# pressure can open the contact away from the challenge. Preserve the
# existing neutral precision and the selected directional intent.
static func shot_aim_error(skill:float,heading:Vector3,facing:Vector3,turn_lean:float,rival_offset:Vector3,stamina:float,reference_error:float)->float:
	var weak:=weakness(skill)
	if weak<=0.0: return reference_error
	var aim:=flat(heading).normalized()
	var front:=flat(facing).normalized()
	var body_angle:=aim.signed_angle_to(front,Vector3.UP)
	var body_load:=clampf(absf(sin(body_angle))+0.35*maxf(0.0,-aim.dot(front)),0.0,1.0)
	var pressure:=0.0
	var pressure_angle:=0.0
	if rival_offset.is_finite() and rival_offset.length()>0.02:
		pressure=1.0-smoothstep(0.80,2.25,rival_offset.length())
		pressure_angle=aim.signed_angle_to(-flat(rival_offset).normalized(),Vector3.UP)
	var lean_load:=clampf(absf(turn_lean)/0.18,0.0,1.0)
	var difficulty:=clampf(0.45*body_load+0.55*pressure+0.18*lean_load,0.0,1.0)
	var bias:=0.0
	if absf(body_angle)>0.10 and absf(sin(body_angle))>0.10: bias=signf(body_angle)
	elif pressure>0.0 and absf(sin(pressure_angle))>0.15: bias=signf(pressure_angle)
	elif absf(turn_lean)>0.025: bias=signf(turn_lean)
	var extra:=deg_to_rad(3.0)*weak*difficulty*bias*(0.85+0.15*(1.0-clampf(stamina,0.0,1.0)))
	return clampf(reference_error+extra,-deg_to_rad(4.0),deg_to_rad(4.0))

# Existing reach/contact envelope is untouched. A real fast/pressured
# contact may leave a weaker dribbler more relative incoming momentum.
# No extra pull or steering after the one physical receiving impulse.
static func receiving_quality(base:float,skill:float,relative_speed:float,pressure_gap:float,stamina:float)->float:
	var pressure:=1.0-smoothstep(0.80,2.75,pressure_gap)
	var pace:=smoothstep(6.0,19.0,relative_speed)
	var difficulty:=maxf(pace*(0.65+0.35*pressure),pressure*0.65)
	var correction:=(skill-1.0)*0.14*difficulty
	if correction<0.0: correction*=1.0+0.20*(1.0-clampf(stamina,0.0,1.0))
	return clampf(base+correction,0.79,0.985)
