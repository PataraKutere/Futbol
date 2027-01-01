extends RefCounted
## Camera-facing roof panels are selectively hidden by StadiumDetail.
## The lens and world-space eye-to-focus direction are never distorted to
## squeeze into the inner bowl: that made the near sideline nearly vertical.
const FIELD_X:=34.0
const FIELD_Z:=52.5

static func category(center:Vector3,extent:Vector3)->String:
	# Only upper stand structure and near-side technical shelters. Keep
	# seating, adverts, pitch, goals, floodlight fixtures and collision intact.
	var upper:=center.y>=4.0 and center.y<13.0 and extent.y<10.0
	var support:=center.y>=3.0 and extent.y>=5.0 and extent.y<10.0
	var shelter:=absf(center.x)>=36.5 and absf(center.z)<15.0 and center.y>0.42 and center.y<2.2
	if not (upper or support or shelter): return ""
	if absf(center.x)>=38.65 or shelter: return "east" if center.x>0.0 else "west"
	if absf(center.z)>=55.8: return "south" if center.z>0.0 else "north"
	return ""

static func hidden_sides(eye:Vector3,back:Vector3,previous:Array[String]=[])->Array[String]:
	var hidden:Array[String]=[]
	var ax:=absf(back.x)
	var az:=absf(back.z)
	var side_x:="east" if eye.x>0.0 else "west"
	var side_z:="south" if eye.z>0.0 else "north"
	if absf(eye.x)>36.2 or (previous.has(side_x) and absf(eye.x)>34.9):
		hidden.append(side_x)
	elif ax>0.32 and ax>=az*0.65:
		hidden.append("east" if back.x>0.0 else "west")
	if absf(eye.z)>54.5 or (previous.has(side_z) and absf(eye.z)>53.0):
		hidden.append(side_z)
	elif az>0.32 and az>=ax*0.65:
		hidden.append("south" if back.z>0.0 else "north")
	return hidden

static func update_occlusion(camera:Camera3D)->void:
	var ancestor:Node=camera.get_parent()
	while is_instance_valid(ancestor):
		if "stadium_atmosphere" in ancestor and is_instance_valid(ancestor.stadium_atmosphere):
			var detail:Node3D=ancestor.stadium_atmosphere.detail
			if is_instance_valid(detail): detail.update_camera_occlusion(camera)
			return
		ancestor=ancestor.get_parent()

static func place(camera:Camera3D,wanted:Vector3,aim:Vector3)->void:
	camera.global_position=wanted
	if wanted.distance_squared_to(aim)>0.001: camera.look_at(aim)
	update_occlusion(camera)

static func place_restart(camera:Camera3D,wanted:Vector3,aim:Vector3)->void:
	# Keep the exact original behind-taker distance and selected yaw/pitch.
	place(camera,wanted,aim)

static func constrain_blended(camera:Camera3D)->void:
	# The old function changed the physical view angle during transitions;
	# now it refreshes only visibility of the camera-facing stand.
	update_occlusion(camera)
