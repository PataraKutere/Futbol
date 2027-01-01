extends SceneTree
## Actual retained stadium instance geometry and HUD rectangles, using
## the real 3D camera at every corner, both aspect ratios and all modes.
const Clearance=preload("res://scripts/stadium_camera_clearance.gd")
const Composition=preload("res://scripts/field_camera_composition.gd")
const OUT="user://camera_clearance_0201/"
var checks:=0
var fails:=0
var proof:=false
var m
var detail
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CAMERA_CLEARANCE ",label)
	else:
		fails+=1
		push_error("FAIL CAMERA_CLEARANCE "+label)
func screen_pitch(camera:Camera3D,all_roofs:bool=false)->Vector2i:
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
				if detail.camera_roof_blocks(origin,ground,all_roofs): hidden+=1
				else: visible+=1
	return Vector2i(visible,hidden)
func capture(name:String)->void:
	if not proof: return
	for i in 7: await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var good:=img!=null and not img.is_empty() and img.save_png(OUT+name+".png")==OK
	check(good,"actual Mobile Vulkan screenshot "+name)
func retained_prefix()->bool:
	var hidden_count:=0
	var visible_count:=0
	for binding in detail.occluder_bindings:
		var mm:MultiMesh=binding.batch.multimesh
		var expected:=0
		for i in binding.categories.size():
			if detail.hidden_roof_sides.has(binding.categories[i]):
				hidden_count+=1
				continue
			if proof and not mm.get_instance_transform(expected).is_equal_approx(binding.transforms[i]): return false
			expected+=1
			if not str(binding.categories[i]).is_empty(): visible_count+=1
		if mm.visible_instance_count!=expected or mm.instance_count!=binding.transforms.size(): return false
	return hidden_count>0 and visible_count>0
func visible_hud()->bool:
	var body:=Composition.footprint(m.camera,m.user,m.ball,m.controls)
	if body.size==Vector2.ZERO: return false
	var h=m.controls
	var safe:=Rect2(Vector2(h.inset,h.safe_top),h.size-Vector2(2*h.inset,h.safe_top+h.safe_bottom))
	if not safe.encloses(body): return false
	for r in Composition.obstacles(h):
		if body.intersects(r): return false
	return true
func original_pose(mode:int)->Transform3D:
	# Independent baseline camera formulas, with player owning nearby ball.
	var lead:Vector3=m.camera_tracking_lead(m.ball.position,m.user.position,m.ball.linear_velocity,m.user.velocity,false)
	var center:Vector3=m.user.position+lead.limit_length(16)*0.38
	var zoom_near:=clampf(lead.length()*0.20,0,6)
	var offset:=Vector3(0,10.6+zoom_near*0.84,14.7+zoom_near)
	var aim:=center+Vector3(0,0.45,-2.2)
	match mode:
		1:
			var zoom:=clampf(lead.length()*0.22,0,9)
			center=m.user.position+lead.limit_length(30)*0.5
			offset=Vector3(22+zoom,19+zoom,0)
			aim=center
		2:
			center=m.user.position
			offset=Vector3(0.65,2.8,5.1)
			aim=center+Vector3(0,1,-4)+lead.limit_length(4)*0.26
		3:
			var zoom:=clampf(lead.length()*0.19,0,7)
			center=m.user.position+lead.limit_length(32)*0.40
			offset=Vector3(0,27+zoom,23+zoom*0.7)
			aim=center+Vector3(0,0,-2.8)
	if m.carrier==m.user: offset*=1.0-0.065*smoothstep(30.0,42.0,-m.user.position.z)
	aim.y+=clampf(m.ball.position.y-0.15,0,6)*0.48
	return Transform3D(Basis.looking_at((aim-center-offset).normalized()),center+offset)
func star_shape()->bool:
	var image:Image=m.player_marker.texture.get_image()
	if image==null or image.get_size()!=Vector2i(128,128): return false
	for pt in [Vector2i(64,40),Vector2i(90,56),Vector2i(80,85),Vector2i(48,85),Vector2i(38,56)]:
		var c:=image.get_pixelv(pt)
		if c.r<0.75 or c.g<0.55 or c.b>0.45 or c.a<0.8: return false
	for pt in [Vector2i(85,28),Vector2i(106,81),Vector2i(64,109),Vector2i(22,81),Vector2i(43,28)]:
		if image.get_pixelv(pt).a>0.05: return false
	return m.player_marker.fixed_size and m.player_marker.pixel_size>=0.000245 and m.player_marker.pixel_size<=0.000263
func run()->void:
	proof="--render-proof" in OS.get_cmdline_user_args()
	if proof and RenderingServer.get_rendering_device()==null:
		push_error("CAMERA_CLEARANCE Vulkan renderer unavailable")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.controls.show()
	m.ball.freeze=true
	m.restart=""
	m.on_field=true
	m.carrier=m.user
	detail=m.stadium_atmosphere.detail
	var architecture_count:int=detail.architecture_count
	root.size=Vector2i(1280,576)
	await process_frame
	m.controls.layout()
	m.user.position=Vector3(33.8,0.02,0)
	m.ball.position=Vector3(33.2,0.12,-0.6)
	m.camera.global_transform=original_pose(1)
	m.camera.fov=49.0
	var prior:=screen_pitch(m.camera,true)
	check(prior.y>10 and detail.camera_roof_blocks(m.camera.position,m.user.position,true),"reproduced original near-side roof occlusion with real source instances")
	print("CAMERA_CLEARANCE_WITNESS before_pitch_visible=",prior.x," roof_hidden=",prior.y)
	check(star_shape(),"actual overhead texture has five gold points and five transparent valleys at existing reduced size")
	for extent in [Vector2i(1280,576),Vector2i(1280,720)]:
		root.size=extent
		await process_frame
		m.controls.update_safe_padding(Vector3(28,10,16) if extent.y==576 else Vector3.ZERO)
		for point in [Vector3(-33.8,0.02,0),Vector3(33.8,0.02,0),Vector3(0,0.02,-52.1),Vector3(0,0.02,52.1),Vector3(-33.8,0.02,-52.1),Vector3(33.8,0.02,52.1)]:
			m.user.position=point
			m.ball.position=Vector3(clampf(point.x-0.6,-33.9,33.9),0.12,clampf(point.z-0.6,-52.4,52.4))
			for mode in 4:
				m.controls.mode=mode
				m.previous_mode=-1
				m.camera_step(0.0)
				var p:Vector2i=screen_pitch(m.camera)
				var label:="%sx%s mode%d %s"%[extent.x,extent.y,mode,str(point)]
				var expected:=original_pose(mode)
				check(m.camera.global_basis.z.dot(expected.basis.z)>0.99999 and absf((m.camera.global_position-expected.origin).dot(expected.basis.z))<0.002,"original pitch/yaw and view distance preserved "+label)
				check(not detail.camera_roof_blocks(m.camera.position,m.user.position+Vector3.UP) and not detail.camera_roof_blocks(m.camera.position,m.ball.position),"actual visible roofs clear user and ball sight "+label)
				check(p.y==0 and p.x>=20 and m.camera.is_position_in_frustum(m.user.position+Vector3.UP),"screen field rays and tracked athlete visible "+label+" pitch="+str(p))
				check(visible_hud(),"actual athlete and near ball outside HUD "+label)
				check(retained_prefix(),"only facing roof geometry omitted; far roof and instance counts retained "+label)
				if extent.x==1280 and extent.y==576 and mode==1 and point.x>33 and point.z==0:
					m.apply_atmosphere("day")
					print("CAMERA_CLEARANCE_WITNESS new_visible=",p.x," hidden=",p.y," forward=",m.camera.global_basis.z)
					await capture("01_day_broadcast_east")
	# When a pass travels away, the selected athlete must still be clear
	# of the actual HUD; a distant ball uses the existing indicator.
	m.carrier=null
	m.user.position=Vector3(33.5,0.02,-35.0)
	m.ball.position=Vector3(-8,0.12,5)
	m.ball.linear_velocity=Vector3(-10,0,8)
	for mode in 4:
		m.controls.mode=mode
		m.previous_mode=-1
		m.camera_step(0.0)
		check(visible_hud() and m.camera.is_position_in_frustum(m.user.position+Vector3.UP),"selected athlete remains unobstructed with distant ball mode"+str(mode))
	m.carrier=m.user
	m.ball.linear_velocity=Vector3.ZERO
	# Near-edge movement: no camera pop as HUD offset evolves.
	m.controls.mode=2
	m.previous_mode=-1
	m.user.position=Vector3(33.5,0.02,-40.0)
	m.ball.position=m.user.position+Vector3(-0.5,0.10,-0.35)
	m.camera_step(0.0)
	var camera_before:Vector3=m.camera.position
	var max_step:=0.0
	for i in 35:
		m.user.position.z-=0.08
		m.ball.position=m.user.position+Vector3(-0.5,0.10,-0.35)
		m.camera_step(1.0/60.0)
		max_step=maxf(max_step,m.camera.position.distance_to(camera_before))
		camera_before=m.camera.position
		check(visible_hud(),"moving shoulder athlete remains unobstructed")
	check(max_step<1.2,"camera composition follows smoothly without a jump")
	# Stale old/recovery position can leave the bowl; visible roof side
	# switches, not the baseline angle or lens.
	m.camera.position=Vector3(62,22,0)
	m.camera_recovery_from=m.camera.global_transform
	m.camera_recovery_fov=m.camera.fov
	m.camera_recovery_mode=1
	m.camera_recovery_remaining=0.35
	m.previous_mode=1
	m.controls.mode=1
	m.camera_step(1.0/60.0)
	check(screen_pitch(m.camera).y==0 and retained_prefix(),"legacy/recovery interception has no visible roof occlusion")
	for where in [Vector3(-34,0,0),Vector3(34,0,0),Vector3(-34,0,-52.5),Vector3(34,0,52.5)]:
		var kind:="Taç" if where.z==0 else "Korner"
		m.stop_play(kind,0,where)
		m.wait_time=8.0
		for yaw in [-1.4,0.0,1.4]:
			m.piece_yaw=yaw
			m.piece_pitch=-0.4
			m.resume_play(0.0)
			check(not detail.camera_roof_blocks(m.camera.position,m.spot) and screen_pitch(m.camera).y==0,"actual restart view clears facing roof "+kind+" "+str(where)+" yaw="+str(yaw))
			if is_zero_approx(yaw):
				check((m.camera.position-m.taker.position).dot(m.restart_dir)< -6.0 and m.camera.is_position_in_frustum(m.spot) and m.camera.position.y<7.0,"original low behind-taker angle/distance "+kind+" "+str(where))
				if where.x<0 and where.z==0:
					m.apply_atmosphere("sunset")
					await capture("02_sunset_west_restart")
				if where.x>0 and where.z>0:
					m.apply_atmosphere("night")
					await capture("03_night_corner")
	check(detail.get_child_count()==3 and detail.architecture_count==architecture_count and m.camera.cull_mask==1048575,"unchanged stadium batches and render layers")
	m.queue_free()
	await process_frame
	print("CAMERA_CLEARANCE_0201 %d/%d passed"%[checks-fails,checks])
	quit(fails)
