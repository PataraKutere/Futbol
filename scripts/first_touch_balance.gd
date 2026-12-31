extends RefCounted
## 0.12.18 receiving profile; frozen reference ball, pass and shot tuning untouched.
## Pure geometric and kinematic estimates plus a bounded real-contact impulse.

const PROFILE_ID: String = "0.12.18-first-touch"
const MAX_REACH_INTENDED: float = 1.48
const MAX_REACH_FREE: float = 1.10
const MAX_REACH_USER: float = 1.15
const SWEEP_CURRENT_MARGIN: float = 0.26
const CLEAN_CONTROL: float = 0.985
const MIN_CONTROL: float = 0.85
const PRESSURE_NEAR: float = 0.9
const PRESSURE_FAR: float = 3.0

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

static func reach_gap(athlete: Vector3, ball_at: Vector3, ball_velocity: Vector3, dt: float, radius: float) -> float:
	var planar_offset := flat(ball_at - athlete)
	if planar_offset.length() > radius + SWEEP_CURRENT_MARGIN:
		return INF
	# Swept geometry of this physics tick only; no moving the ball to the player.
	var from := flat(ball_at - ball_velocity * maxf(0.0, dt))
	if from.distance_squared_to(flat(ball_at))<0.000001:
		return planar_offset.length()
	var nearest := Geometry3D.get_closest_point_to_segment(flat(athlete), from, flat(ball_at))
	return flat(athlete).distance_to(nearest)

static func rolling_travel(speed: float, drag: float, t: float) -> float:
	var pace:=maxf(0.0,speed)
	var duration:=maxf(0.0,t)
	if drag<=0.0: return pace*duration
	var elapsed:=minf(duration,pace/drag)
	return maxf(0.0,pace*elapsed-0.5*drag*elapsed*elapsed)

static func travel_distance(speed: float, vertical: float, height: float, t: float, ground_drag: float, air_drag: float, radius: float) -> float:
	if height < radius + 0.055 and absf(vertical) < 0.8:
		return rolling_travel(speed, ground_drag, t)
	var airborne := maxf(0, (vertical + sqrt(maxf(0.0, vertical * vertical + 19.6 * maxf(0.0, height - radius)))) / 9.8)
	var air_time:=clampf(t,0.0,airborne)
	var pace:=maxf(0.0,speed)
	var drag:=maxf(0.0,air_drag)
	var speed_after:=pace/(1.0+drag*pace*air_time)
	var distance_air:=pace*air_time if drag<0.000001 else log(1.0+drag*pace*air_time)/drag
	return distance_air + rolling_travel(speed_after, ground_drag, maxf(0, t - air_time))

static func approach_distance(offset: Vector3, velocity: Vector3, run_speed: float, accel: float, t: float) -> float:
	if offset.length_squared() < 0.001:
		return 0.0
	var current := clampf(flat(velocity).dot(offset.normalized()), -run_speed, run_speed)
	if t<=0.0: return 0.0
	if accel<=0.0001: return maxf(0.0,current*t)
	var accelerate_time := minf(t, maxf(0.0, (run_speed-current)/accel))
	return maxf(0.0, current*accelerate_time+0.5*accel*accelerate_time*accelerate_time+run_speed*(t-accelerate_time))

static func contact_quality(incoming: Vector3, player_velocity: Vector3, facing: Vector3, contact_gap: float, pressure_gap: float, skill: float) -> float:
	var relative := flat(incoming-player_velocity)
	var pace := smoothstep(11.0, 26.0, relative.length()/maxf(0.8,skill))
	var behind := 0.5 if relative.length_squared()<0.01 else (1.0+relative.normalized().dot(flat(facing).normalized()))*0.5
	var edge := smoothstep(0.60, MAX_REACH_INTENDED, contact_gap)
	var pressure := 1.0-smoothstep(PRESSURE_NEAR,PRESSURE_FAR,pressure_gap)
	# Clean, aligned contact cushions; difficult touch keeps some incoming
	# momentum. No arbitrary random turnover or synthetic possession transfer.
	return clampf(CLEAN_CONTROL - 0.055*pace - 0.035*edge - 0.03*behind*pace - 0.04*pressure, MIN_CONTROL, CLEAN_CONTROL)

static func touch_velocity(incoming: Vector3, player_velocity: Vector3, facing: Vector3, escape: Vector3, quality: float) -> Vector3:
	var player_plan := flat(player_velocity)
	var heading := player_plan.normalized() if player_plan.length()>1.2 else flat(facing).normalized()
	var away := flat(escape).normalized()
	if away.length_squared()>0.01:
		heading = (heading + away * 0.24).normalized()
	var desired := player_plan + heading * lerpf(1.45,0.75,quality)
	# This contact leaves a larger relative velocity under poor positioning.
	# The caller uses a central impulse once; no position correction or extra reach.
	return flat(incoming).lerp(desired,quality)


static func contested_residual(relative: Vector3, escape: Vector3, pressure_gap: float) -> Vector3:
	var speed:=flat(relative).length()
	if pressure_gap>=1.4 or speed<=14.0:
		return Vector3.ZERO
	var weight:float=(1.0-smoothstep(0.70,1.4,pressure_gap))*smoothstep(14.0,22.0,speed)
	# A measured excess momentum of at most half a metre/sec; no larger reach.
	return ((flat(relative).normalized()*0.50+flat(escape).normalized()*0.16)*weight).limit_length(0.55)
