extends RefCounted
## Delivery geometry and physical flight step; no player transforms or ownership.
## Direction + charge target scoring adapts AI_GetPass in Google Research Football
## and the original GameplayFootball (see docs/third_party_delivery.md).
## The air/ground split and curl follow the existing Godot tuning profile.
const Tuning=preload("res://scripts/match_tuning.gd")

static func charge_range(charge:float,through:bool=false,lob:bool=false)->float:
	var p:=pow(clampf(charge,0.0,1.0),0.7)
	return lerpf(7.0,38.0,p) if lob else lerpf(4.0,35.0 if through else 30.0,p)

static func target_cost(origin:Vector3,point:Vector3,heading:Vector3,charge:float,through:bool=false,lob:bool=false)->float:
	var offset:=Vector3(point.x-origin.x,0,point.z-origin.z)
	if offset.length_squared()<0.01: return 1.0
	var manual_target:=heading.normalized()*charge_range(charge,through,lob)
	var distance_cost:=pow(clampf(offset.distance_to(manual_target)/40.0,0.0,1.0),0.8)
	var angle_cost:=acos(clampf(offset.normalized().dot(heading.normalized()),-1.0,1.0))/PI
	return distance_cost*0.8+angle_cost

static func charge_scale(charge:float)->float:
	# Neutral is the pre-existing calibrated pass; a short tap cushions
	# and a firm press increases pace without exceeding the physical cap.
	return lerpf(0.86,1.0,clampf(charge*2.0,0.0,1.0)) if charge<=0.5 else lerpf(1.0,1.12,clampf((charge-0.5)*2.0,0.0,1.0))

static func planar_step(planar:Vector3,grounded:bool,spin:float,dt:float)->Vector3:
	if grounded:
		var slowed:=planar.move_toward(Vector3.ZERO,Tuning.BALL_GROUND_DRAG*dt)
		return Vector3.ZERO if slowed.length()<0.09 else slowed
	var slowed:=planar*maxf(0.0,1.0-Tuning.BALL_AIR_DRAG*planar.length()*dt)
	return slowed+Vector3.UP.cross(slowed)*spin*(0.052 if absf(spin)>3.0 else 0.028)*dt

static func ray_distance_to_goal(origin:Vector3,heading:Vector3,side:float)->float:
	var depth:=52.5*side-origin.z
	if absf(heading.z)>0.01 and depth/heading.z>0.0:
		return clampf(depth/heading.z,1.0,60.0)
	return clampf(Vector3(origin.x,0,depth).length(),1.0,45.0)

# Solve the same quadratic air resistance plus Godot's linear world damping
# used by the real ball. This is a continuous approximation of the 60 Hz step.
static func air_seconds(distance:float,speed:float,damping:float=0.1)->float:
	if speed<=0.01: return INF
	var drag:=Tuning.BALL_AIR_DRAG
	var distance_factor:=exp(drag*maxf(0.0,distance))-1.0
	if damping<=0.0001: return distance_factor/(drag*speed)
	var remaining:=1.0-damping*distance_factor/(drag*speed)
	return -log(remaining)/damping if remaining>0.0 else INF

static func loft_for_height(height_delta:float,time:float,damping:float=0.1)->float:
	var t:=maxf(0.01,time)
	if damping<=0.0001: return height_delta/t+4.9*t
	var scale:float=(1.0-exp(-damping*t))/damping
	return (height_delta+9.8*(t-scale)/damping)/scale

static func launch_for_distance(distance:float,time:float,damping:float=0.1)->float:
	var t:=maxf(0.01,time)
	var scale:=t if damping<=0.0001 else (1.0-exp(-damping*t))/damping
	return (exp(Tuning.BALL_AIR_DRAG*maxf(0.0,distance))-1.0)/(Tuning.BALL_AIR_DRAG*scale)
