extends RefCounted
## Actual previous-to-current relative sweep; no extrapolated impact.
static func crossing_fraction(a:Vector3,b:Vector3,radius:float)->float:
	var d:=b-a
	var c:=a.length_squared()-radius*radius
	if c<=0.0: return 0.0
	var aa:=d.length_squared()
	if aa<0.000001: return INF
	var bb:=2.0*a.dot(d)
	var disc:=bb*bb-4.0*aa*c
	if disc<0.0: return INF
	var t:=(-bb-sqrt(disc))/(2.0*aa)
	return t if t>=0.0 and t<=1.0 else INF

static func boot_offset(direction:Vector3,elapsed:float,sliding:bool)->Vector3:
	# Extension follows the existing 0.25/0.46s tackle poses.
	var extension:=smoothstep(0.0,0.10,elapsed)
	return direction*lerpf(0.25,0.76 if sliding else 0.52,extension)

static func opportunity(ball_offset:Vector3,relative_velocity:Vector3,body_offset:Vector3,facing:Vector3,stamina:float)->String:
	var distance:=ball_offset.length()
	if distance<0.25 or distance>2.1: return ""
	var direction:=ball_offset.normalized()
	var closing:=relative_velocity.dot(direction)
	var rear:=(-body_offset).normalized().dot(facing)
	var approach:=direction.dot(body_offset.normalized())
	# Do not launch from behind through the opponent; chase/contain instead.
	if rear< -0.46 and approach>0.70: return ""
	if distance<=1.12 and closing> -0.4: return "stand"
	if distance>1.12 and closing>2.2 and stamina>0.36 and approach<0.88 and distance-closing*0.16<1.1: return "slide"
	return ""

# A launch is a prediction, never a foul or contact. Simulate the same
# committed body drive and pose extension through a short horizon. Decline
# tackles whose path reaches the opponent before the projected receiving boot.
static func ball_first_window(ball_offset:Vector3,ball_velocity:Vector3,body_offset:Vector3,victim_velocity:Vector3,actor_velocity:Vector3,direction:Vector3,speed_skill:float,physical_skill:float,sliding:bool)->bool:
	const STEP:=1.0/60.0
	var travel:=Vector3.ZERO
	var velocity:=actor_velocity
	var prior_ball:=ball_offset-boot_offset(direction,0.0,sliding)
	var prior_body:=body_offset
	if prior_body.length()<=0.70: return false
	var target:=direction*0.58*5.0*speed_skill
	for i in range(1,19 if sliding else 13):
		var elapsed:=float(i)*STEP
		if sliding:
			velocity=direction*lerpf(0.3,7.8,maxf(0.0,0.46-elapsed)/0.46)*physical_skill
		else:
			var acceleration:=14.0*physical_skill*sqrt(speed_skill)
			if velocity.length()>1.0 and direction.dot(velocity.normalized())<0.15: acceleration=19.0
			velocity=velocity.move_toward(target,acceleration*STEP)
		travel+=velocity*STEP
		var relative_ball:=ball_offset+ball_velocity*elapsed-travel
		var relative_boot:=relative_ball-boot_offset(direction,elapsed,sliding)
		var relative_body:=body_offset+victim_velocity*elapsed-travel
		var ball_fraction:=crossing_fraction(prior_ball,relative_boot,0.40)
		var body_fraction:=crossing_fraction(prior_body,relative_body,0.70)
		if elapsed>=0.05 and ball_fraction<INF and ball_fraction<=body_fraction and direction.dot(relative_ball.normalized())>0.25:
			return true
		if body_fraction<INF: return false
		prior_ball=relative_boot
		prior_body=relative_body
	return false


# Current boot path, not the player's whole body radius. A manually
# selected challenge cannot claim a ball far to the side of that foot.
# Immediate contact still works if a stationary ball is already within
# the committed toe's reachable segment.
static func boot_contact_now(ball_offset:Vector3,direction:Vector3,defense:float,sliding:bool)->bool:
	var heading:=direction.normalized()
	var scale:=clampf(defense,0.55,1.50)
	var reach:=(1.12 if sliding else 0.90)*scale
	if heading.length_squared()<0.90 or ball_offset.length()>reach: return false
	if ball_offset.length()>0.03 and heading.dot(ball_offset.normalized())<=0.30: return false
	var toe_end:=heading*(0.76 if sliding else 0.52)*scale
	var closest:=Geometry3D.get_closest_point_to_segment(ball_offset,Vector3.ZERO,toe_end)
	return ball_offset.distance_to(closest)<=(0.36 if sliding else 0.38)*scale

# A clean standing interception can trap a manageable ball. A genuinely
# fast or glancing contest instead leaves a live, physically damped ball.
# The incoming momentum and contact normal distinguish a poke from a
# guaranteed ownership exchange; the ball is never moved to a new point.
static func standing_response(incoming:Vector3,actor_velocity:Vector3,contact_normal:Vector3)->Dictionary:
	var actor:=Vector3(actor_velocity.x,0,actor_velocity.z)
	var v:=Vector3(incoming.x,0,incoming.z)
	var relative:=v-actor
	var normal:=Vector3(contact_normal.x,0,contact_normal.z).normalized()
	var relative_speed:=relative.length()
	if relative_speed<=9.0 or normal.length_squared()<0.5:
		return {"secured":true,"velocity":actor+normal*0.65}
	var along:=relative.dot(normal)
	var tangent:=relative-normal*along
	# A fast perpendicular or incoming touch retains useful tangential
	# momentum and only a small normal rebound. A fast departing ball
	# retains motion instead of snapping backwards onto the tackler.
	var normal_speed:=along*0.55 if along>0.0 else -along*0.18
	var outgoing:Vector3=actor*0.40+tangent*0.48+normal*(normal_speed+0.45)
	outgoing=outgoing.limit_length(maxf(1.5,v.length()*0.72+actor.length()*0.20))
	return {"secured":false,"velocity":outgoing+Vector3.UP*0.08}
