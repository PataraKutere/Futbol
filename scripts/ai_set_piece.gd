extends RefCounted
# Uses the same rigid-body forecast as the manual set-piece aim guide.
# This planner picks an actual impulse; it does not move the ball or mark goals.
const Target=preload("res://scripts/set_piece_target.gd")
const Ball=preload("res://scripts/football.gd")
const DT:=1.0/60.0

static func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0,v.z)

static func horizontal_time(distance:float,speed:float)->float:
	var damping:=float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1))
	var traveled:=0.0
	for tick in range(1,181):
		speed*=maxf(0.0,1.0-Ball.AIR_DRAG*speed*DT)*maxf(0.0,1.0-damping*DT)
		var step:=speed*DT
		if traveled+step>=distance:
			return (tick-1)*DT+(distance-traveled)/maxf(0.01,speed)
		traveled+=step
	return 3.0

static func goal_crossing(points:PackedVector3Array,plane:float)->Vector3:
	for i in range(1,points.size()):
		var a:=points[i-1]
		var b:=points[i]
		if (a.z-plane)*(b.z-plane)<=0.0 and absf(b.z-a.z)>0.0001:
			return a.lerp(b,clampf((plane-a.z)/(b.z-a.z),0.0,1.0))
	return Vector3.INF

static func clears_bodies(points:PackedVector3Array,opponents:Array[CharacterBody3D],origin:Vector3)->bool:
	# A direct path through a nearby wall at body height is not viable.
	# Far players and keeper react normally after the actual kick.
	for opponent in opponents:
		if opponent.is_keeper or flat(opponent.position-origin).length()>13.0: continue
		for i in range(1,points.size()):
			var a:=points[i-1]
			var b:=points[i]
			var segment:=flat(b-a)
			var ratio:=clampf(flat(opponent.position-a).dot(segment)/maxf(0.000001,segment.length_squared()),0.0,1.0)
			var crossing:=a.lerp(b,ratio)
			if flat(crossing-opponent.position).length()<0.85 and crossing.y<2.25:
				return false
	return true

static func direct(spot:Vector3,team:int,keeper_x:float,opponents:Array[CharacterBody3D],quality:float=1.0)->Dictionary:
	var side:float=-1.0 if team==0 else 1.0
	var plane:=52.5*side
	var goal:=Vector3(0,0,plane)
	var distance:=flat(goal-spot).length()
	if distance<9.0 or distance>33.0 or absf(spot.x)>18.0: return {}
	# The far corner is preferred but not forced through a defensive wall.
	var far:float=-1.0 if keeper_x>=0.0 else 1.0
	var best:Dictionary={}
	var best_score:float=-INF
	for x in [2.45*far,1.7*far,2.45*-far,1.7*-far]:
		var aim:=Vector3(x,0,plane)
		var direction:=flat(aim-spot).normalized()
		var travel:=flat(aim-spot).length()
		for strength in [clampf(28.0*quality,23.0,28.8),clampf(25.5*quality,22.5,28.0)]:
			var t:=horizontal_time(travel,float(strength))
			if t>2.0: continue
			# Damping and discrete flight are evaluated by the actual forecast;
			# small lift refinements search a legal under-crossbar crossing.
			for goal_height in [1.25,1.85]:
				var lift:float=(float(goal_height)-spot.y+4.9*t*t)/maxf(0.1,t)
				if lift<1.2 or lift>10.5: continue
				var forecast:=Target.forecast(spot,direction*float(strength)+Vector3.UP*lift,0.0)
				var cross:=goal_crossing(forecast.points,plane)
				if not cross.is_finite() or cross.y<0.32 or cross.y>2.18 or absf(cross.x)>3.25 or not clears_bodies(forecast.points,opponents,spot): continue
				var score:=absf(cross.x-keeper_x)*0.95-absf(cross.y-1.35)*0.25-t*0.18
				if score<=best_score: continue
				best_score=score
				best={"aim":aim,"power":float(strength),"lift":lift,"spin":0.0,"kind":"shot","mode":"direct_shot","ground":false,"goal_crossing":cross}
	return best

static func cross(spot:Vector3,target:Vector3)->Dictionary:
	var delta:=flat(target-spot)
	var distance:=delta.length()
	if distance<9.0 or distance>38.0: return {}
	var direction:=delta.normalized()
	var duration:=clampf(distance/15.0,1.05,2.20)
	var lift:=clampf(duration*4.95,4.5,10.5)
	var speed:=clampf((exp(Ball.AIR_DRAG*distance)-1.0)/(Ball.AIR_DRAG*duration),9.0,27.0)
	for i in range(3):
		var forecast:=Target.forecast(spot,direction*speed+Vector3.UP*lift,0.0)
		var actual:=flat(Vector3(forecast.endpoint)-spot)
		if actual.length()<0.25: return {}
		speed=clampf(speed*distance/actual.length(),9.0,27.0)
	var final:=Target.forecast(spot,direction*speed+Vector3.UP*lift,0.0)
	if flat(final.endpoint-target).length()>3.0: return {}
	return {"aim":target,"power":speed,"lift":lift,"spin":0.0,"kind":"pass","mode":"cross","ground":false,"landing":final.endpoint}
