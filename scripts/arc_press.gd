extends RefCounted
## Position-only pressure. Never chooses ownership, tackles or referee calls.
static func flat(v:Vector3)->Vector3: return Vector3(v.x,0,v.z)

static func route(defender:Vector3,attacker:Vector3,velocity:Vector3,facing:Vector3,ball:Vector3,own_goal:Vector3,lane:Vector3,prior_flank:float=0.0)->Dictionary:
	var relative:=flat(defender-attacker)
	var distance:=relative.length()
	if distance<1.45 or distance>9.0 or ball.y>0.48 or flat(ball-attacker).length()>1.25: return {}
	var pace:=flat(velocity).length()
	var forward:=flat(velocity).normalized() if pace>1.35 else flat(facing).normalized()
	if forward.length_squared()<0.5: return {}
	var goalward:=flat(own_goal-attacker).normalized()
	var lateral:=forward.cross(Vector3.UP).normalized()
	var longitudinal:=relative.dot(forward)
	var offset:=relative.dot(lateral)
	# Approach the attacker's flank rather than running directly through his
	# back. As the defender clears the shoulder, curve progressively forward.
	if longitudinal< -0.45 and absf(offset)<3.0:
		var flank:=prior_flank if absf(prior_flank)>0.5 else signf(offset)
		var lane_side:=signf(flat(lane-ball).dot(lateral)) if lane.is_finite() else 0.0
		if absf(offset)<0.55 and absf(prior_flank)<0.5 and absf(lane_side)>0.5: flank=lane_side
		if absf(flank)<0.5: flank=1.0
		var stage:=smoothstep(0.70,2.05,offset*flank)
		var point:=flat(attacker)+flat(velocity)*0.13+forward*lerpf(-0.55,1.15,stage)+lateral*flank*lerpf(2.20,1.25,stage)
		# The waypoint itself stays outside the body; keep its segment from
		# threading through the opponent while the defender is still behind.
		var nearest:=Geometry3D.get_closest_point_to_segment(flat(attacker),flat(defender),point)
		if nearest.distance_to(flat(attacker))<0.96:
			point=flat(attacker)+forward*minf(-0.25,longitudinal*0.35)+lateral*flank*2.45
		point.x=clampf(point.x,-32.8,32.8)
		point.z=clampf(point.z,-50.5,50.5)
		# No arc around an impossible touchline/goal-line side.
		if (point-flat(attacker)).dot(lateral)*flank<1.0: return {}
		return {"point":point,"flank":flank,"kind":"arc_press"}
	# At a slower build-up, screen the actual plausible forward receiver
	# while approaching. In a goalward sprint protect the direct goal lane.
	if lane.is_finite() and pace<4.2 and longitudinal>=-0.45:
		var lane_direction:=flat(lane-ball).normalized()
		var point:=flat(ball)+lane_direction*1.95
		var point_relative:=point-flat(attacker)
		if point_relative.dot(goalward)>=-0.35 and point_relative.length()>1.35 and point.distance_to(flat(defender))<4.4:
			point.x=clampf(point.x,-32.8,32.8)
			point.z=clampf(point.z,-50.5,50.5)
			return {"point":point,"flank":signf(point_relative.dot(lateral)),"kind":"lane_screen"}
	return {}
