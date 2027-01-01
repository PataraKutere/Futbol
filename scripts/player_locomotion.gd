extends RefCounted
## Visual locomotion clock only. The separate Player.phase still controls
## gameplay ball touches and feint timing and is deliberately unchanged.
var phase:=0.0
var cadence:=0.0 # complete left/right gait cycles per second
var stance:=0.60
var directional_stride_scale:=1.0
var half_stride:=0.0 # model-local metres of sagittal/lateral travel
var activity:=0.0
var run_blend:=0.0
var brake:=0.0
var turn:=0.0
var last_speed:=0.0
# Achieved pace and acceleration drive take-off body language; neither
# changes the physical sprint maximum or the legacy contact clock.
var departure_load:=0.0
enum Pace {IDLE,WALK,JOG,STRIDE,BURST}
var pace_mode:int=Pace.IDLE
var direction:=Vector2(1,0) # forward, right
# Directional gait overlays follow achieved motion rather than input.
# Backpedalling and lateral jockeying are visually distinct from forward runs.
var backpedal:=0.0
var side_shuffle:=0.0
# Inertial load in local forward/lateral axes. Derived from actual measured
# displacement, never from joystick intent; collision/stopping is visible.
var load_transfer:=Vector2.ZERO
var previous_local_velocity:=Vector2.ZERO
# Visual pivot loading follows measured world travel, not camera/joystick
# input. A body can turn its facing without actually changing trajectory;
# that is not a planted change of direction.
var previous_world_heading:=Vector3.ZERO
var pivot_load:=0.0
var pivot_side:=0.0
const PIVOT_RESPONSE:=0.15
const RESPONSE_TIME:=0.15
const MAX_HALF_STRIDE:=0.39

static func response(dt:float,seconds:float=RESPONSE_TIME)->float:
	return 1.0-exp(-maxf(dt,0.0)*3.0/maxf(seconds,0.001))

func update(dt:float,speed:float,local_direction:Vector2,turn_signal:float,body_depth_scale:float,world_heading:Vector3=Vector3.ZERO)->void:
	var pace:=clampf(speed,0.0,15.0)
	var scale:=maxf(0.1,body_depth_scale)
	var travel:=local_direction.normalized() if local_direction.length_squared()>0.02 else Vector2.ZERO
	run_blend=smoothstep(2.0,7.4,pace)
	activity=smoothstep(0.08,0.75,pace)
	# Each cycle contains two ground contacts. Accelerating adds both step
	# length and cadence instead of speeding up a fixed, sliding animation.
	var step_length:=lerpf(0.18,0.64,smoothstep(0.10,1.60,pace))
	step_length=lerpf(step_length,1.40,smoothstep(1.9,7.4,pace))
	# Defensive shuffles and backward runs use shorter, quicker steps.
	# Preserve distance matching through cadence, not artificial foot speed.
	var lateral_weight:=smoothstep(0.25,0.95,absf(travel.y))
	var reverse_weight:=smoothstep(0.15,0.90,-travel.x)
	# Keep the exact distance/stance relationship, but do not replace the
	# stride length instantaneously when momentum crosses the side axis.
	var desired_scale:=lerpf(1.0,0.74,maxf(lateral_weight,reverse_weight))
	directional_stride_scale=lerpf(directional_stride_scale,desired_scale,response(dt,0.13))
	step_length*=directional_stride_scale
	cadence=pace/(2.0*step_length) if pace>0.05 else 0.0
	# Preserve speed matching by shortening stance, not by truncating feet
	# at full extension. Small avatars scale their reach naturally.
	stance=minf(lerpf(0.62,0.32,run_blend),MAX_HALF_STRIDE*scale/step_length)
	half_stride=pace*stance/(2.0*cadence*scale) if cadence>0 else 0.0
	phase=fposmod(phase+maxf(0.0,dt)*cadence,1.0)
	var a:=response(dt)
	var local_velocity:=travel*pace
	# A zero-time visual refresh is not a physical acceleration sample.
	var acceleration:=(local_velocity-previous_local_velocity)/dt if dt>0.0001 else Vector2.ZERO
	if dt>0.0001: previous_local_velocity=local_velocity
	var load_target:=Vector2(clampf(acceleration.x/18.0,-1.0,1.0),clampf(acceleration.y/18.0,-1.0,1.0))
	load_transfer=load_transfer.lerp(load_target,a)
	var pivot_target:=0.0
	if pace>0.55 and last_speed>0.55 and world_heading.length_squared()>0.5 and previous_world_heading.length_squared()>0.5 and dt>0.0:
		var heading:=world_heading.normalized()
		var angle:=previous_world_heading.angle_to(heading)
		# Angular velocity is time-normalized so 60/120 FPS visual updates
		# do not double the amount of body loading.
		pivot_target=smoothstep(1.05,6.0,angle/dt)*smoothstep(0.55,2.7,minf(pace,last_speed))
		if pivot_target>0.01:
			var lateral:float=-previous_world_heading.cross(heading).y
			if absf(lateral)<0.01: lateral=turn_signal if absf(turn_signal)>0.01 else pivot_side
			pivot_side=lerpf(pivot_side,1.0 if lateral>=0.0 else -1.0,response(dt,0.09))
	pivot_load=lerpf(pivot_load,pivot_target,response(dt,PIVOT_RESPONSE))
	if pivot_load<0.006: pivot_side=0.0
	if dt>0.0001:
		previous_world_heading=world_heading.normalized() if pace>0.55 and world_heading.length_squared()>0.5 else Vector3.ZERO
	var pace_accel:=(pace-last_speed)/maxf(dt,0.0001) if dt>0.0 else 0.0
	var slowing:=clampf(-pace_accel/18.0,0,1)
	brake=lerpf(brake,slowing,a)
	var departure_target:=smoothstep(1.1,12.0,pace_accel)*smoothstep(0.20,2.5,pace)
	departure_load=lerpf(departure_load,departure_target,response(dt,0.12))
	pace_mode=Pace.IDLE if pace<0.10 else (Pace.WALK if pace<1.9 else (Pace.JOG if pace<3.8 else (Pace.BURST if pace>=5.6 or departure_load>0.48 else Pace.STRIDE)))
	if dt>0.0001: last_speed=pace
	if local_direction.length_squared()>0.02 and pace>0.08:
		# Interpolate the angle, not the vector length. A forward-to-back
		# transition used to shrink the stride through zero even at pace.
		# World anchored support feet still release on excessive rotation.
		var desired_angle:=travel.angle()
		var current_angle:=direction.angle()
		var arc:=angle_difference(current_angle,desired_angle)
		if absf(absf(arc)-PI)<0.001 and absf(turn_signal)>0.05:
			arc=signf(turn_signal)*PI
		direction=Vector2.from_angle(current_angle+arc*a)
	var desired_turn:=clampf(0.62*local_direction.y*activity+0.48*turn_signal,-1,1)
	turn=lerpf(turn,desired_turn,a)
	backpedal=lerpf(backpedal,smoothstep(0.15,0.80,-travel.x)*activity,a)
	side_shuffle=lerpf(side_shuffle,travel.y*smoothstep(0.25,0.80,absf(travel.y))*activity,a)

func clear_pivot()->void:
	previous_world_heading=Vector3.ZERO
	pivot_load=0.0
	pivot_side=0.0
	departure_load=0.0

func foot(index:int)->Vector2:
	# X = signed stance/swing position in [-1,1], Y = foot swing fraction.
	var f:=fposmod(phase+float(index)*0.5,1.0)
	if f<stance:
		return Vector2(1.0-2.0*f/maxf(stance,0.001),0.0)
	var swing:float=(f-stance)/maxf(1.0-stance,0.001)
	return Vector2(lerpf(-1.0,1.0,smoothstep(0,1,swing)),pow(sin(swing*PI),1.15))

# A planted ankle keeps its existing world anchor. Only the airborne
# recovery boot rolls: toe-down at push-off, toe-up before landing. Both
# ends taper to zero so it cannot pull the ground contact into the air.
func swing_roll(index:int)->float:
	var f:=fposmod(phase+float(index)*0.5,1.0)
	if f<=stance or activity<=0.01: return 0.0
	var swing:float=(f-stance)/maxf(1.0-stance,0.001)
	var clearance:=sin(PI*swing)
	var roll:=-sin(TAU*swing)*lerpf(0.24,0.40,run_blend)*clearance
	# Avoid toe-down in a backward or lateral shuffle where the sole must
	# stay more level. The visual only gait follows achieved direction.
	return roll*activity*lerpf(0.30,1.0,smoothstep(0.1,0.8,direction.x))

# Phase-aware balance over the actual supporting side. During the brief
# flight phase of a sprint neither side bears weight; during double support
# both smoothly cancel. No changes to cadence or physical locomotion.
func support_bias()->float:
	var left:=fposmod(phase,1.0)
	var right:=fposmod(phase+0.5,1.0)
	var left_load:=sin(PI*left/maxf(stance,0.001)) if left<stance else 0.0
	var right_load:=sin(PI*right/maxf(stance,0.001)) if right<stance else 0.0
	return (right_load-left_load)*activity
