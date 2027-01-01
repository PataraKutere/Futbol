extends RefCounted
## Presentation-only first-touch choices from observed contact geometry.
## None of these profiles expands physical reach, claims possession, or writes
## ball velocity. Authored contact poses, not motion-capture recordings.
static func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0.0,v.z)

static func pressure_weight(gap:float)->float:
	return 1.0-smoothstep(0.9,2.8,gap)

static func ground_style(incoming:Vector3,player_velocity:Vector3,facing:Vector3,offset:Vector3,pressure_gap:float,desired:Vector3=Vector3.ZERO)->String:
	var relative:=flat(incoming-player_velocity)
	var ahead:=flat(facing).normalized()
	var right:=ahead.cross(Vector3.UP)
	var speed:=relative.length()
	var contact:=flat(offset)
	var lateral:=contact.dot(right)
	var front:=contact.dot(ahead)
	var side_speed:=relative.normalized().dot(right) if speed>0.1 else 0.0
	# A real closing opponent and fast incoming ball call for knee flex and
	# a compact shoulder brace. The physical cushion coefficients are unchanged.
	if pressure_gap<1.5 and speed>9.0:
		return "pressure_cushion"
	if front< -0.10 or (desired.length()>0.22 and flat(desired).normalized().dot(ahead)<0.15):
		return "turn_cushion"
	if absf(lateral)>0.17:
		return "outside_cushion" if signf(lateral)*side_speed>0.32 else "inside_cushion"
	return "instep_cushion"

static func aerial_style(height:float)->String:
	return "chest_trap" if height>=1.06 else "thigh_control"

static func anticipate(origin:Vector3,ball_world:Vector3,incoming:Vector3,player_velocity:Vector3)->Dictionary:
	var offset:=flat(ball_world-origin)
	var relative:=flat(incoming-player_velocity)
	var t:=clampf(-offset.dot(relative)/maxf(relative.length_squared(),0.01),0.0,0.20) if relative.length()>0.5 else 0.0
	var predicted:=ball_world
	if ball_world.y-origin.y>0.55 and incoming.y< -0.25:
		predicted+=incoming*t+Vector3.DOWN*4.9*t*t
		# Prediction decides a visual preparation only. Actual body contact
		# still uses the engine's current ball height and existing gates.
		if predicted.y-origin.y>=0.62:
			return {"point":predicted,"style":aerial_style(predicted.y-origin.y)}
	return {"point":ball_world,"style":"instep_cushion"}

static func bounded_arc(rest:Vector3,target:Vector3,minimum:Vector3,maximum:Vector3)->Vector3:
	if rest.length_squared()<0.0001 or target.length_squared()<0.0001: return Vector3.ZERO
	var angle:=Quaternion(rest.normalized(),target.normalized()).get_euler()
	return Vector3(clampf(angle.x,minimum.x,maximum.x),clampf(angle.y,minimum.y,maximum.y),clampf(angle.z,minimum.z,maximum.z))


# A visual readiness window is based on relative approaching velocity, not
# a circular trigger that also fires when the ball has already passed.
static func arrival_readiness(origin:Vector3,ball_world:Vector3,incoming:Vector3,player_velocity:Vector3)->float:
	var offset:=flat(ball_world-origin)
	var relative:=flat(incoming-player_velocity)
	var gap:=offset.length()
	if ball_world.y-origin.y>1.80 or (ball_world.y-origin.y>0.48 and incoming.y>=-0.25): return 0.0
	if gap<0.45: return 0.52 if relative.length_squared()<0.25 or offset.dot(relative)<=0.0 else 0.0
	if relative.length_squared()<0.25 or offset.dot(relative)>=0.0: return 0.0
	var t:=-offset.dot(relative)/relative.length_squared()
	if t>0.28 or (offset+relative*t).length()>0.73: return 0.0
	return lerpf(0.24,0.65,1.0-smoothstep(0.04,0.28,t))


# Relative entry into the normal visible boot pocket. This is preview-only:
# no claim radius, actual ball path, or physical receiver target changes.
static func preview_ground_point(origin:Vector3,ball_world:Vector3,incoming:Vector3,player_velocity:Vector3)->Vector3:
	var offset:=flat(ball_world-origin)
	var relative:=flat(incoming-player_velocity)
	var a:=relative.length_squared()
	var dot:=offset.dot(relative)
	var c:=offset.length_squared()-0.53*0.53
	if a<0.25 or dot>=0.0 or c<=0.0: return ball_world
	var discriminant:=dot*dot-a*c
	var t:float=clampf((-dot-sqrt(discriminant))/a,0.0,0.28) if discriminant>=0.0 else clampf(-dot/a,0.0,0.28)
	var point:=origin+offset+relative*t
	point.y=ball_world.y
	return point
