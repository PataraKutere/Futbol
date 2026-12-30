extends RefCounted
## Save quality is evaluated once per actual contact opportunity, never
## once per frame. Central physical contacts remain reliable; fast, high
## or low corner placement and marginal reach can beat a goalkeeper.
static func miss_probability(goal:Vector3,ball_at:Vector3,velocity:Vector3,contact_edge:float) -> float:
	var corner:=smoothstep(1.05,3.40,absf(goal.x))
	var speed:=smoothstep(16.0,29.0,Vector2(velocity.x,velocity.z).length())
	var high:=smoothstep(1.55,2.26,goal.y)
	var low:=1.0-smoothstep(0.16,0.58,goal.y)
	var edge:=clampf(contact_edge,0.0,1.0)
	# Goal placement, velocity and actual glove/body margin all matter.
	# Well-aligned central stops never rely on luck.
	var difficult_height:=maxf(high,low*0.70)
	var risk:=corner*(0.10+0.26*speed+0.21*edge+0.17*difficult_height)
	risk+=corner*speed*0.08*smoothstep(1.70,2.30,ball_at.y)
	return clampf(risk,0.0,0.86)

static func contact_roll(seed_value:int,team:int,attempt_index:int) -> float:
	# Stable seeded contact roll independent of the AI's main RNG stream.
	return float(posmod(hash([seed_value,team,attempt_index]),1000003))/1000003.0

static func parry_velocity(ball_at:Vector3,incoming:Vector3,goal:Vector3,side:float) -> Vector3:
	var speed:=Vector2(incoming.x,incoming.z).length()
	var driven:=smoothstep(15.0,28.0,speed)
	var corner:=smoothstep(1.3,3.40,absf(goal.x))
	var outward:=signf(ball_at.x)
	if absf(ball_at.x)<0.15:
		outward=signf(goal.x) if absf(goal.x)>0.10 else (signf(incoming.x) if absf(incoming.x)>0.10 else 1.0)
	# Most contacts push the ball wide and forward; driven near-post stops
	# can redirect outward and behind the line instead, without teleporting.
	var longitudinal:=side*lerpf(1.0,0.46,corner)
	var lateral_contact:=smoothstep(1.25,3.20,absf(ball_at.x))
	var goal_side:=smoothstep(1.35,3.25,absf(goal.x))
	var glance:=maxf(lateral_contact,goal_side)*driven
	if absf(ball_at.x)>1.45 and absf(ball_at.z)>46.0 and glance>0.25:
		# An angled glove can retain part of the actual incoming momentum,
		# especially at full reach. A central aligned stop still pushes forward.
		longitudinal=side*lerpf(0.40,0.08,glance)+(incoming.z/maxf(speed,0.1))*lerpf(0.18,0.65,glance)
		if longitudinal*side<0.0:
			var distance_to_line:=maxf(0.10,52.5-absf(ball_at.z))
			var distance_outside:=maxf(0.20,3.85-absf(ball_at.x))
			# A keeper's outward glove angle avoids redirecting into the goal mouth.
			longitudinal=-side*minf(absf(longitudinal),0.72*distance_to_line/distance_outside)
	var dir:=Vector3(outward*lerpf(0.75,1.0,corner),0,longitudinal).normalized()
	var retained:=clampf(speed*lerpf(0.38,0.56,driven),6.5,16.0)
	var loft:=clampf(0.65+driven*0.85+absf(incoming.y)*0.12,0.65,2.6)
	return dir*retained+Vector3.UP*loft
