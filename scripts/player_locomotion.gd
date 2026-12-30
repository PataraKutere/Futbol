extends RefCounted
## Visual locomotion clock only. The separate Player.phase still controls
## gameplay ball touches and feint timing and is deliberately unchanged.
var phase:=0.0
var cadence:=0.0 # complete left/right gait cycles per second
var stance:=0.60
var half_stride:=0.0 # model-local metres of sagittal/lateral travel
var activity:=0.0
var run_blend:=0.0
var brake:=0.0
var turn:=0.0
var last_speed:=0.0
var direction:=Vector2(1,0) # forward, right
# Inertial load in local forward/lateral axes. Derived from actual measured
# displacement, never from joystick intent; collision/stopping is visible.
var load_transfer:=Vector2.ZERO
var previous_local_velocity:=Vector2.ZERO
const RESPONSE_TIME:=0.15
const MAX_HALF_STRIDE:=0.39

static func response(dt:float,seconds:float=RESPONSE_TIME)->float:
	return 1.0-exp(-maxf(dt,0.0)*3.0/maxf(seconds,0.001))

func update(dt:float,speed:float,local_direction:Vector2,turn_signal:float,body_depth_scale:float)->void:
	var pace:=clampf(speed,0.0,15.0)
	var scale:=maxf(0.1,body_depth_scale)
	run_blend=smoothstep(2.0,7.4,pace)
	activity=smoothstep(0.08,0.75,pace)
	# Each cycle contains two ground contacts. Accelerating adds both step
	# length and cadence instead of speeding up a fixed, sliding animation.
	var step_length:=lerpf(0.18,0.64,smoothstep(0.10,1.60,pace))
	step_length=lerpf(step_length,1.40,smoothstep(1.9,7.4,pace))
	cadence=pace/(2.0*step_length) if pace>0.05 else 0.0
	# Preserve speed matching by shortening stance, not by truncating feet
	# at full extension. Small avatars scale their reach naturally.
	stance=minf(lerpf(0.62,0.32,run_blend),MAX_HALF_STRIDE*scale/step_length)
	half_stride=pace*stance/(2.0*cadence*scale) if cadence>0 else 0.0
	phase=fposmod(phase+maxf(0.0,dt)*cadence,1.0)
	var a:=response(dt)
	var local_velocity:=local_direction.normalized()*pace if local_direction.length_squared()>0.02 else Vector2.ZERO
	var acceleration:=(local_velocity-previous_local_velocity)/maxf(dt,0.001)
	previous_local_velocity=local_velocity
	var load_target:=Vector2(clampf(acceleration.x/18.0,-1.0,1.0),clampf(acceleration.y/18.0,-1.0,1.0))
	load_transfer=load_transfer.lerp(load_target,a)
	var slowing:=clampf((last_speed-pace)/maxf(dt,0.0001)/18.0,0,1) if dt>0 else 0.0
	brake=lerpf(brake,slowing,a)
	last_speed=pace
	if local_direction.length_squared()>0.02:
		direction=direction.lerp(local_direction.normalized(),a)
	var desired_turn:=clampf(0.62*local_direction.y*activity+0.48*turn_signal,-1,1)
	turn=lerpf(turn,desired_turn,a)

func foot(index:int)->Vector2:
	# X = signed stance/swing position in [-1,1], Y = foot swing fraction.
	var f:=fposmod(phase+float(index)*0.5,1.0)
	if f<stance:
		return Vector2(1.0-2.0*f/maxf(stance,0.001),0.0)
	var swing:float=(f-stance)/maxf(1.0-stance,0.001)
	return Vector2(lerpf(-1.0,1.0,smoothstep(0,1,swing)),sin(swing*PI))
