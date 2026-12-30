extends RefCounted
## Predict the meeting point, using the same physical rolling profile as the
## receiving/defending systems. No ball or athlete transform is changed here.
const GroundPass=preload("res://scripts/ground_pass_profile.gd")
const HORIZON:=4.0
const MIN_TIME:=0.025

static func point_at(start:Vector3,velocity:Vector3,seconds:float,route:Vector3=Vector3.INF)->Vector3:
	var offset:=velocity*maxf(0.0,seconds)
	# A known tactical waypoint can stop a run, but never turn a velocity
	# vector toward a different corridor. Re-plan at the real kick contact.
	if route.is_finite() and velocity.length_squared()>0.01:
		var remaining:float=(route-start).dot(velocity.normalized())
		if remaining>=0.0: offset=offset.limit_length(remaining)
	var point:=start+offset
	return Vector3(clampf(point.x,-33.0,33.0),0.0,clampf(point.z,-51.0,51.0))

static func solve(origin:Vector3,start:Vector3,velocity:Vector3,speed_at:Callable,route:Vector3=Vector3.INF)->Dictionary:
	# Solve distance(receiver(t),origin) = rolling_distance(speed(t),t).
	# In the usual run envelope the earliest root is bracketed. If a runner
	# is physically too fast/far, return the best reachable point explicitly.
	if velocity.length_squared()<0.0025:
		var point:=point_at(start,Vector3.ZERO,0.0)
		var speed:float=speed_at.call(point)
		var time:=GroundPass.time_for(origin.distance_to(point),speed)
		return {"point":point,"speed":speed,"time":time,"feasible":time<HORIZON}
	var lo:=MIN_TIME
	var hi:=HORIZON
	var best_time:=lo
	var best_gap:=INF
	var feasible:=false
	# A coarse bracket also handles a receiver running towards the passer
	# and a route ending at the boundary. Never claim a root beyond stopping.
	for i in range(1,17):
		var t:=float(i)*HORIZON/16.0
		var point:=point_at(start,velocity,t,route)
		var speed:float=speed_at.call(point)
		var gap:=origin.distance_to(point)-GroundPass.travel(speed,t)
		if absf(gap)<best_gap:
			best_gap=absf(gap)
			best_time=t
		if gap<=0.0:
			hi=t
			lo=maxf(MIN_TIME,t-HORIZON/16.0)
			feasible=true
			break
	if feasible:
		for i in range(14):
			var mid:float=(lo+hi)*0.5
			var point:=point_at(start,velocity,mid,route)
			var speed:float=speed_at.call(point)
			if GroundPass.travel(speed,mid)<origin.distance_to(point): lo=mid
			else: hi=mid
		best_time=(lo+hi)*0.5
	var target:=point_at(start,velocity,best_time,route)
	return {"point":target,"speed":float(speed_at.call(target)),"time":best_time,"feasible":feasible}
