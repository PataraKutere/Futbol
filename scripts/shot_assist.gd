extends RefCounted
## Optional open-play guidance only. Aim at the nearest edge-safe pocket
## of the goal already selected by the player's camera-plane stick ray.
## Never search for a goalkeeper's weak side or a different target/action.
const MAX_DISTANCE:=30.0
const STRONG_INTENT:=0.80
const SAFE_POST_X:=3.05
const POST_X:=3.66

static func plan(origin:Vector3,input:Vector3,facing:Vector3,side:float,level:int,clear_lane:Callable)->Dictionary:
	var stick:=Vector3(input.x,0,input.z)
	var raw:=stick.normalized() if stick.length()>0.12 else Vector3(facing.x,0,facing.z).normalized()
	var result:Dictionary={"direction":raw,"manual":raw,"reason":"manual","adjust_degrees":0.0,"goal_x":INF}
	if level>=3:
		var goal_z_auto:=side*52.5
		var center:=Vector3(-origin.x,0,goal_z_auto-origin.z)
		if center.length()<=42.0 and center.z*side>0.5:
			# A diagonal stick aimed at the centre from a wing must not
			# drift to the far post simply because world X is nonzero.
			var across:=Vector3(center.z*side,0,-center.x*side).normalized()
			var lateral:=stick.normalized().dot(across) if stick.length()>0.12 else 0.0
			var pocket:=clampf(lateral*3.0,-2.65,2.65)
			# When the joystick already points at the mouth, preserve its
			# projected world-space target instead of compressing a valid
			# far-corner attempt toward the centre. The post-safe margin
			# and the actual keeper physics still apply.
			if stick.length()>0.12 and raw.z*side>0.01 and raw.dot(center.normalized())>cos(deg_to_rad(25.0)):
				var projected_x:=origin.x+raw.x*center.z/raw.z
				if absf(projected_x)<=POST_X+1.25:
					pocket=clampf(projected_x,-2.65,2.65)
			var guided:=Vector3(pocket-origin.x,0,center.z).normalized()
			result.direction=guided
			result.goal_x=pocket
			result.reason="goal_guidance"
			result.adjust_degrees=rad_to_deg(absf(raw.signed_angle_to(guided,Vector3.UP))) if raw.length_squared()>0.5 else 0.0
			return result
	if level<1 or raw.length_squared()<0.5: return result
	if stick.length()>=STRONG_INTENT:
		result.reason="strong_manual"
		return result
	if origin.y>0.55:
		result.reason="airborne_manual"
		return result
	var goal_z:=side*52.5
	var depth:float=(goal_z-origin.z)*side
	if depth<1.0 or depth>MAX_DISTANCE or raw.z*side<0.01:
		result.reason="outside_goal_range"
		return result
	var center:=Vector3(-origin.x,0,goal_z-origin.z)
	# Same forward target cone as the manual controls but the assist must
	# also intersect the immediate mouth/post vicinity on the goal plane.
	if center.length()>MAX_DISTANCE or raw.dot(center.normalized())<cos(deg_to_rad(25.0)):
		result.reason="outside_goal_cone"
		return result
	var x:=origin.x+raw.x*(goal_z-origin.z)/raw.z
	result.goal_x=x
	var margin:=0.55 if level==1 else 1.25
	if absf(x)>POST_X+margin:
		result.reason="intent_misses_goal_area"
		return result
	if absf(x)<=SAFE_POST_X:
		result.reason="already_in_goal_area"
		return result
	var manual_point:=Vector3(x,0,goal_z)
	var safe_point:=Vector3(clampf(x,-SAFE_POST_X,SAFE_POST_X),0,goal_z)
	var needed:=Vector3(safe_point.x-origin.x,0,goal_z-origin.z).normalized()
	var delta:=raw.signed_angle_to(needed,Vector3.UP)
	var max_degrees:=2.2 if level==1 else 4.8
	var fraction:=0.50 if level==1 else 0.85
	var adjusted:=raw.rotated(Vector3.UP,clampf(delta*fraction,-deg_to_rad(max_degrees),deg_to_rad(max_degrees))).normalized()
	if adjusted.z*side<=0.01: return result
	var adjusted_x:=origin.x+adjusted.x*(goal_z-origin.z)/adjusted.z
	if absf(adjusted_x)>=absf(x)-0.001: return result
	# Both the player-selected corridor and corrected corridor must be
	# clear of actual outfield defenders. The keeper is NOT a target
	# selector; ordinary shot flight/save rules stay authoritative.
	if not clear_lane.call(manual_point) or not clear_lane.call(Vector3(adjusted_x,0,goal_z)):
		result.reason="blocked_manual"
		return result
	result.direction=adjusted
	result.reason="near_post"
	result.adjust_degrees=rad_to_deg(absf(raw.signed_angle_to(adjusted,Vector3.UP)))
	result.goal_x=adjusted_x
	return result
