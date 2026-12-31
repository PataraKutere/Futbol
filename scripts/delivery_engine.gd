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

# One free-flight velocity step for previews and airborne receiving. The
# ball rigid body remains authoritative for contacts, collision and bounce.
static func flight_step(velocity:Vector3,spin:float,dt:float,damping:float,airborne:bool)->Vector3:
	var planar:=planar_step(Vector3(velocity.x,0,velocity.z),not airborne,spin,dt)
	var stepped:=Vector3(planar.x,velocity.y-9.8*dt if airborne else 0.0,planar.z)
	if airborne: stepped=stepped.limit_length(Tuning.BALL_MAX_SPEED)
	return stepped*maxf(0.0,1.0-damping*dt)

# The first interception of the pitch plane, not the first sampled dot.
static func ground_fraction(before:Vector3,after:Vector3)->float:
	return clampf((before.y-Tuning.BALL_RADIUS)/maxf(0.00001,before.y-after.y),0.0,1.0)

# Keep the original screen direction when a requested pass reaches a line.
static func bounded_ray(origin:Vector3,heading:Vector3,distance:float,x_limit:float,z_limit:float)->Vector3:
	var ray:=Vector3(heading.x,0,heading.z).normalized()
	var extent:=maxf(0.0,distance)
	if absf(ray.x)>0.000001:
		extent=minf(extent,maxf(0.0,(signf(ray.x)*x_limit-origin.x)/ray.x))
	if absf(ray.z)>0.000001:
		extent=minf(extent,maxf(0.0,(signf(ray.z)*z_limit-origin.z)/ray.z))
	return Vector3(origin.x,0,origin.z)+ray*extent

# Find the actual crossing of an airborne curved trajectory through a
# goal/keeper plane, without predicting through a ground bounce or a wall.
static func airborne_plane(origin:Vector3,velocity:Vector3,spin:float,plane:float,damping:float,horizon:float=1.5)->Vector3:
	if absf(velocity.z)<0.001 or (plane-origin.z)*velocity.z<=0.0: return Vector3.INF
	var p:=origin
	var v:=velocity
	var dt:=1.0/60.0
	for i in range(ceili(horizon/dt)):
		var before:=p
		v=flight_step(v,spin,dt,damping,true)
		spin=move_toward(spin,0.0,dt*1.8)
		p+=v*dt
		if (before.z-plane)*(p.z-plane)<=0.0 and absf(p.z-before.z)>0.000001:
			var t:=clampf((plane-before.z)/(p.z-before.z),0.0,1.0)
			var crossing:=before.lerp(p,t)
			return crossing if crossing.y>=Tuning.BALL_RADIUS else Vector3.INF
		if p.y<Tuning.BALL_RADIUS or absf(p.x)>34.2: break
	return Vector3.INF
