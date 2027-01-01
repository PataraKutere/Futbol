extends SceneTree
## Production camera poses and screen rays against the actual stadium roof,
## upper press-box, fascia and end-stand boxes defined by pitch()/populate().
const Clearance=preload("res://scripts/stadium_camera_clearance.gd")
const OUT="user://camera_clearance_0201/"
var checks:=0
var fails:=0
var proof:=false
var roofs:Array[AABB]=[]
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CAMERA_CLEARANCE ",label)
	else:
		fails+=1
		push_error("FAIL CAMERA_CLEARANCE "+label)
func box(center:Vector3,size:Vector3)->void:
	roofs.append(AABB(center-size*0.5,size))
func actual_roofs()->void:
	for side in [-1,1]:
		box(Vector3(side*44.0,6.65,0),Vector3(10,0.22,112))
		box(Vector3(side*39.1,6.46,0),Vector3(0.22,0.52,112))
		box(Vector3(side*49.4,9.67,0),Vector3(5.45,0.24,112.5))
		box(Vector3(side*46.8,9.48,0),Vector3(0.18,0.42,112.5))
		box(Vector3(side*48.7,4.44,0),Vector3(0.22,4.22,112))
		box(Vector3(side*51.5,8.26,0),Vector3(0.20,2.35,112))
		box(Vector3(0,6.65,side*61),Vector3(78,0.22,10))
		box(Vector3(0,6.46,side*56.15),Vector3(78,0.52,0.22))
		box(Vector3(0,9.67,side*66.3),Vector3(78.4,0.24,5.4))
		box(Vector3(0,9.48,side*63.6),Vector3(78.4,0.42,0.18))
		box(Vector3(0,4.4,side*66),Vector3(78,4.3,0.25))
		box(Vector3(0,8.26,side*68.2),Vector3(78,2.34,0.2))
func blocked(a:Vector3,b:Vector3)->bool:
	for roof in roofs:
		if roof.intersects_segment(a,b)!=null: return true
	return false
func screen_pitch(camera:Camera3D)->Vector2i:
	var extent:=root.get_visible_rect().size
	var visible:=0
	var hidden:=0
	for y in range(1,10):
		for x in range(1,18):
			var pixel:=extent*Vector2(float(x)/18.0,float(y)/10.0)
			var origin:=camera.project_ray_origin(pixel)
			var ray:=camera.project_ray_normal(pixel)
			if ray.y>= -0.001: continue
			var ground:=origin+ray*(-origin.y/ray.y)
			if absf(ground.x)<=34.0 and absf(ground.z)<=52.5:
				if blocked(origin,ground): hidden+=1
				else: visible+=1
	return Vector2i(visible,hidden)
func capture(name:String)->void:
	if not proof: return
	for i in 7: await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var good:=img!=null and not img.is_empty() and img.save_png(OUT+name+".png")==OK
	check(good,"actual Mobile Vulkan screenshot "+name)
func run()->void:
	proof="--render-proof" in OS.get_cmdline_user_args()
	if proof and RenderingServer.get_rendering_device()==null:
		push_error("CAMERA_CLEARANCE Vulkan renderer unavailable")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	actual_roofs()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.controls.hide()
	m.ball.freeze=true
	m.restart=""
	m.on_field=true
	m.carrier=m.user
	var architecture_count:int=m.stadium_atmosphere.detail.architecture_count
	root.size=Vector2i(1280,576)
	await process_frame
	# Reconstruct old production broadcast geometry at the reported near
	# sideline: 22m + zoom side offset and 19m + zoom height, same lens.
	m.user.position=Vector3(33.8,0.02,0)
	m.ball.position=Vector3(33.2,0.12,-0.6)
	var old_lead:Vector3=m.camera_tracking_lead(m.ball.position,m.user.position,Vector3.ZERO,Vector3.ZERO,false)
	var old_center:Vector3=m.user.position+old_lead.limit_length(30)*0.5
	var old_zoom:=clampf(old_lead.length()*0.22,0,9)
	m.camera.position=old_center+Vector3(22+old_zoom,19+old_zoom,0)
	m.camera.fov=lerpf(51.0,53.0,smoothstep(8.0,24.0,old_lead.length()))-2.0
	m.camera.look_at(old_center)
	var prior:=screen_pitch(m.camera)
	check(prior.y>10 and blocked(m.camera.position,m.user.position),"reproduced foreground roof crossing before camera constraint")
	print("CAMERA_CLEARANCE_WITNESS before_pitch_visible=",prior.x," roof_hidden=",prior.y)
	await capture("01_old_broadcast_roof")
	for extent in [Vector2i(1280,576),Vector2i(1280,720)]:
		root.size=extent
		await process_frame
		for point in [Vector3(-33.8,0.02,0),Vector3(33.8,0.02,0),Vector3(0,0.02,-52.1),Vector3(0,0.02,52.1),Vector3(-33.8,0.02,-52.1),Vector3(33.8,0.02,52.1)]:
			m.user.position=point
			m.ball.position=Vector3(clampf(point.x-0.6,-33.9,33.9),0.12,clampf(point.z-0.6,-52.4,52.4))
			for mode in 4:
				m.controls.mode=mode
				m.previous_mode=-1
				m.camera_step(0.0)
				var p:Vector2i=screen_pitch(m.camera)
				var label:="%sx%s mode%d %s"%[extent.x,extent.y,mode,str(point)]
				check(m.camera.position.is_equal_approx(Clearance.position_inside(m.camera.position)) and not blocked(m.camera.position,m.user.position+Vector3.UP) and not blocked(m.camera.position,m.ball.position),"clear user/ball sight "+label)
				check(p.y==0 and p.x>=20 and m.camera.is_position_in_frustum(m.user.position+Vector3.UP),"screen field rays and tracked athlete visible "+label+" pitch="+str(p))
				if mode==1 and point.x>33 and point.z==0:
					print("CAMERA_CLEARANCE_WITNESS new_pitch_visible=",p.x," roof_hidden=",p.y," viewport=",root.get_visible_rect().size)
					await capture("02_new_broadcast_%dx%d"%[extent.x,extent.y])
	# Smooth camera tracking cannot leave safe bounds even from a stale old pose.
	m.camera.position=Vector3(62,22,0)
	m.camera_recovery_from=m.camera.global_transform
	m.camera_recovery_fov=m.camera.fov
	m.camera_recovery_mode=1
	m.camera_recovery_remaining=0.35
	m.previous_mode=1
	m.controls.mode=1
	m.camera_step(1.0/60.0)
	check(m.camera.position==Clearance.position_inside(m.camera.position) and screen_pitch(m.camera).y==0,"legacy/recovery interpolation cannot return through roof")
	# Production restart camera (both sides, both ends and manual yaw).
	for where in [Vector3(-34,0,0),Vector3(34,0,0),Vector3(-34,0,-52.5),Vector3(34,0,52.5)]:
		var kind:="Taç" if where.z==0 else "Korner"
		m.stop_play(kind,0,where)
		m.wait_time=8.0
		for yaw in [-1.4,0.0,1.4]:
			m.piece_yaw=yaw
			m.piece_pitch=-0.4
			m.resume_play(0.0)
			check(Clearance.restart_clear(m.camera.position) and not blocked(m.camera.position,m.spot) and screen_pitch(m.camera).y==0,"actual restart view clear "+kind+" "+str(where)+" yaw="+str(yaw))
			if is_zero_approx(yaw):
				check((m.camera.position-m.taker.position).dot(m.restart_dir)< -6.0 and m.camera.is_position_in_frustum(m.spot),"original behind-taker distance and spot view "+kind+" "+str(where))
	# Existing multi-batches, opposite stands, all geometry and render layers remain.
	check(m.stadium_atmosphere.detail.get_child_count()==3 and m.stadium_atmosphere.detail.architecture_count==architecture_count and m.camera.cull_mask==1048575,"stadium and camera render layers not removed")
	m.queue_free()
	await process_frame
	print("CAMERA_CLEARANCE_0201 %d/%d passed"%[checks-fails,checks])
	quit(fails)
