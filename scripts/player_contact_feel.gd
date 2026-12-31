extends RefCounted
## Deterministic controlled-athlete contact response. Nothing here awards
## possession, moves a player/ball, or creates a foul without the match.
const FirstTouch=preload("res://scripts/first_touch_balance.gd")

static func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0,v.z)

# The unpressured directional first touch retains the established speed
# envelope. A nearby rival changes the quality via a *visible* approach
# direction: open space stays available; a touch toward the rival requires
# more control and leaves more of the incoming momentum.
static func receive_velocity(incoming:Vector3,player_velocity:Vector3,facing:Vector3,manual:Vector3,quality:float,skill:float,stamina:float,rival_offset:Vector3)->Vector3:
	var pressure:=0.0
	var away:=Vector3.ZERO
	if rival_offset.is_finite() and rival_offset.length()>0.02:
		pressure=1.0-smoothstep(0.80,2.25,rival_offset.length())
		away=-rival_offset.normalized()
	# Without manual intent, bias the cushioning foot toward shelter. Do
	# not invent a direction when the ball is unpressured.
	var desired:=FirstTouch.touch_velocity(incoming,player_velocity,facing,Vector3.ZERO,quality)
	if manual.length()<=0.22:
		if pressure>0.0:
			desired=desired.lerp(FirstTouch.touch_velocity(incoming,player_velocity,facing,away,quality),pressure)
		return desired
	var heading:=manual.normalized()
	var alignment:=heading.dot(flat(incoming).normalized())
	var directional_quality:=clampf((0.45+0.45*skill)*lerpf(0.40,1.0,(alignment+1.0)*0.5),0.15,0.90)
	var exposure:=maxf(0.0,-heading.dot(away))
	var toward_rival:=pressure*exposure
	var takeoff:=lerpf(2.5,4.0,smoothstep(0.75,1.20,skill))
	# A close opponent in the very direction the player chooses shrinks
	# the touch, while a skilled/rested player retains more correction.
	takeoff*=1.0-0.28*toward_rival
	directional_quality*=1.0-0.32*toward_rival*(1.0-0.30*smoothstep(0.75,1.20,skill))-0.14*pressure*(1.0-clampf(stamina,0.0,1.0))
	var pointed:=flat(player_velocity).lerp(heading*takeoff,0.65)+heading*0.65
	return desired.lerp(pointed,directional_quality)

# A smaller touch pocket in walking/jogging congestion, with *less*
# guide force, not a stronger magnet. No change in open-field sprinting.
static func tight_dribble(offset:Vector3,pace:float,skill:float,stamina:float,gap:float)->Dictionary:
	var pressure:=1.0-smoothstep(0.85,1.85,gap)
	var slow:=1.0-smoothstep(2.0,4.5,pace)
	var weight:=pressure*slow
	var mastery:=smoothstep(0.65,1.35,skill)
	var pocket:=1.0-weight*lerpf(0.12,0.23,mastery)
	var guide:=1.0-weight*(0.14+0.14*(1.0-mastery)+0.12*(1.0-clampf(stamina,0.0,1.0)))
	return {"offset":offset*pocket,"guide":guide}

# Evaluate one real side-on capsule impact. Rear contact remains the
# referee's responsibility. A shielded far-side ball is not dislodged
# by shoulder contact alone, and this never assigns the rival control.
static func shoulder_response(actor_offset:Vector3,collision_normal:Vector3,actor_velocity:Vector3,victim_velocity:Vector3,facing:Vector3,ball_offset:Vector3,incoming:Vector3,actor_strength:float,victim_strength:float,shield:float)->Dictionary:
	var body:=flat(actor_offset)
	var distance:=body.length()
	var ball_gap:=flat(ball_offset).length()
	if distance<0.05 or distance>0.91 or ball_gap<0.16 or ball_gap>1.10: return {}
	var side:=body/distance
	if side.dot(flat(collision_normal).normalized())<0.50: return {}
	if absf(side.dot(flat(facing).normalized()))>0.62: return {} # not shoulder-to-shoulder
	var relative:=flat(actor_velocity-victim_velocity)
	var closing:=-relative.dot(side)
	if closing<1.7: return {}
	var exposure:=flat(ball_offset).normalized().dot(side)
	if exposure<0.18: return {} # ball on sheltered side
	var leverage:=clampf(actor_strength/maxf(0.55,victim_strength),0.50,1.55)
	var force:=closing*leverage*lerpf(0.62,1.0,exposure)*(1.0-0.42*clampf(shield,0.0,1.0))
	var nudge:=clampf((force-2.8)*0.65,0.0,3.4)
	if nudge<0.25: return {}
	# Victim boot loses the exposed ball away from contact. Preserve
	# longitudinal momentum; the ball continues through normal physics.
	var outgoing:=(flat(incoming)-side*nudge).limit_length(8.5)
	return {"velocity":outgoing,"force":force,"closing":closing}

# The chest/thigh contact is a free-ball absorption, not a catch. Preserve
# the old easy neutral technique; pace, glancing body contact and opponent
# pressure leave a greater share of relative momentum in difficult cases.
# Manual intent can redirect only part of that retained momentum.
static func aerial_receive(incoming:Vector3,player_velocity:Vector3,facing:Vector3,offset:Vector3,manual:Vector3,skill:float,stamina:float,pressure_gap:float,chest:bool)->Dictionary:
	var relative:=flat(incoming-player_velocity)
	var speed:=relative.length()
	var front:=flat(facing).normalized()
	var approaching:=maxf(0.0,-relative.normalized().dot(front))
	var pace:=smoothstep(7.0,22.0,speed)
	var glancing:=1.0-approaching
	var edge:=smoothstep(0.32,0.53,flat(offset).length())
	var pressure:=1.0-smoothstep(0.80,2.25,pressure_gap)
	var mastery:=clampf((skill-0.65)/0.70,0.0,1.0)
	var fatigue:=1.0-clampf(stamina,0.0,1.0)
	var demand:=clampf(pace*0.52+glancing*0.20+edge*0.12+pressure*0.16+fatigue*pace*0.10,0.0,1.0)
	var retain:=clampf((0.13 if chest else 0.20)+demand*lerpf(0.36,0.10,mastery),0.10,0.54)
	var residual:=relative*retain
	var heading:=flat(manual).normalized()
	if manual.length()>0.22 and speed>0.5:
		var direction_quality:=lerpf(0.28,0.62,mastery)*(1.0-0.50*demand)
		# A backwards/stationary touch cannot conjure more momentum than
		# was retained by the actual contact. Strong input only sets aim.
		residual=residual.lerp(heading*residual.length(),direction_quality)
	var down:float=clampf((1.5 if chest else 1.0)+maxf(0.0,-incoming.y-2.0)*demand*0.18,1.0,3.2)
	return {"velocity":flat(player_velocity)+residual+Vector3.DOWN*down,"quality":clampf(0.85-demand*lerpf(0.24,0.07,mastery),0.58,0.85)}
