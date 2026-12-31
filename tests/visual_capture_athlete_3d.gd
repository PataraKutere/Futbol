extends SceneTree
# Run on real Mobile Vulkan; intentionally fail if headless dummy renderer.
# These are production match players, not a new showcase rig or mock-up.
const OUT:="user://athlete_3d_capture/"
var failures:=0
func _initialize()->void: run.call_deferred()
func capture(name:String)->void:
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	if frame==null or frame.is_empty() or frame.get_width()<1280:
		failures+=1
		push_error("ATHLETE_3D_VULKAN no actual framebuffer "+name)
		return
	var minimum:=1.0
	var maximum:=0.0
	for y in range(0,frame.get_height(),8):
		for x in range(0,frame.get_width(),8):
			var luma:=frame.get_pixel(x,y).get_luminance()
			minimum=minf(minimum,luma)
			maximum=maxf(maximum,luma)
	if maximum-minimum<0.12 or frame.save_png(OUT+name+".png")!=OK:
		failures+=1
		push_error("ATHLETE_3D_VULKAN blank or unsaved "+name)
	print("ATHLETE_3D_VULKAN ",name," resolution=",frame.get_size()," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func run()->void:
	if RenderingServer.get_rendering_device()==null:
		push_error("ATHLETE_3D_VULKAN missing renderer")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	m.controls.hide()
	var p=m.user
	p.position=Vector3(0,0.02,-3)
	p.rig.rotation.y=0.0
	p.facing=Vector3.FORWARD
	p.clear_tackle()
	for i in 10: p.animate(1.0/60.0,0.0,Vector3.ZERO)
	var center:Vector3=p.position
	var cam:Camera3D=m.camera
	cam.fov=41.0
	cam.position=center+Vector3(1.35,1.34,-2.65)
	cam.look_at(center+Vector3(0,0.94,0))
	await capture("01_front_three_quarter")
	cam.position=center+Vector3(-1.52,1.40,2.60)
	cam.look_at(center+Vector3(0,0.94,0))
	await capture("02_back_three_quarter")
	cam.position=center+Vector3(0.75,0.37,-1.22)
	cam.look_at(center+Vector3(0,0.25,0))
	await capture("03_boots_and_cuff")
	p.begin_kick(0.70,0.54,"shot","NORMAL",false,center+Vector3(0.18,0.11,-0.48))
	for i in 5: p.animate(1.0/60,0.0,Vector3.ZERO)
	cam.position=center+Vector3(1.45,1.20,-2.62)
	cam.look_at(center+Vector3(0,0.88,0))
	await capture("04_weighted_strike")
	# Real weighted locomotion poses at two parts of the swing, using the
	# same production rig. Controlled animation fixture, not a live goal.
	p.clear_tackle()
	p.velocity=Vector3.FORWARD*4.8
	p.facing=Vector3.FORWARD
	p.rig.rotation.y=0.0
	for i in 120: p.animate(1.0/60.0,4.8,Vector3.FORWARD*4.8)
	cam.fov=38.0
	cam.position=center+Vector3(1.45,0.62,-1.56)
	cam.look_at(center+Vector3(0,0.43,0))
	var early:=false
	var late:=false
	for i in 120:
		p.animate(1.0/60.0,4.8,Vector3.FORWARD*4.8)
		var pitch:float=p.locomotion.swing_roll(0)
		if pitch< -0.13 and not early:
			early=true
			await capture("08_foot_recovery")
		elif pitch>0.13 and not late:
			late=true
			await capture("09_foot_landing")
		if early and late: break
	if not early or not late: failures+=1
	p.clear_tackle()
	# The controlled actor owned the kickoff ball before the frozen
	# screenshot sequence. Normally team_step fades dribble_weight when
	# possession is lost. Reproduce that off-ball state explicitly because
	# this fixture has intentionally stopped the live physics loop.
	m.carrier=null
	p.dribble_weight=0.0
	p.velocity=Vector3.ZERO
	p.facing=Vector3.FORWARD
	p.rig.rotation.y=0.0
	for i in 30: p.animate(1.0/60.0,0.0,Vector3.ZERO)
	cam.fov=34.0
	cam.position=center+Vector3(0.20,1.56,-1.17)
	cam.look_at(center+Vector3(0,1.45,0))
	await capture("10_head_neutral")
	m.ball.freeze=true
	m.ball.position=center+Vector3(7.0,0.12,-5.0)
	p.visual_attention_target=m.ball.position
	for i in 60: p.animate(1.0/60.0,0.0,Vector3.ZERO)
	p.athlete_skeleton.force_update_all_bone_transforms()
	var gaze_yaw:float=p.athlete_skeleton.get_bone_pose_rotation(p.head_bone).get_euler().y
	if absf(p.visual_attention.x)<0.35 or gaze_yaw> -0.35:
		failures+=1
		push_error("ATHLETE_3D_VULKAN off-ball gaze failed: attention=%s weighted_yaw=%s"%[p.visual_attention,gaze_yaw])
	print("ATHLETE_3D_VULKAN off_ball_head_yaw=",gaze_yaw," carrier=",m.carrier)
	await capture("11_head_ball_tracking")
	# Capture actual new movement states of the same weighted production
	# player. Frozen ball/actor positions make repeatable pose evidence,
	# not a claim that the screenshots depict a real played match.
	cam.fov=41.0
	cam.position=center+Vector3(1.85,1.25,-2.50)
	cam.look_at(center+Vector3(0,0.86,0))
	m.ball.position=center+Vector3(0.22,0.12,-0.52)
	p.clear_tackle()
	p.dribble_weight=0.85
	p.velocity=Vector3.FORWARD*6.0
	for i in 45: p.animate(1.0/60.0,6.0,p.velocity)
	var contacts:int=p.anim_bridge.contacts
	p.begin_feint(Vector3.RIGHT)
	for i in 7: p.animate(1.0/60.0,6.0,p.velocity)
	if p.anim_bridge.technique!="step_over" or p.anim_bridge.contacts!=contacts:
		failures+=1
		push_error("ATHLETE_3D_VULKAN stepover pose or contact failed")
	await capture("12_step_over")
	p.clear_tackle()
	p.velocity=Vector3.FORWARD
	for i in 45: p.animate(1.0/60.0,1.0,p.velocity)
	p.begin_feint(Vector3.RIGHT)
	for i in 7: p.animate(1.0/60.0,1.0,p.velocity)
	if p.anim_bridge.technique!="sole_roll" or p.anim_bridge.contacts!=contacts:
		failures+=1
		push_error("ATHLETE_3D_VULKAN sole roll pose or contact failed")
	await capture("13_sole_roll")
	p.clear_tackle()
	p.kick_leg=1
	p.begin_kick(0.72,0.55,"shot","PLASE",false,m.ball.position)
	for i in 8: p.animate(1.0/60.0,1.0,p.velocity)
	if p.anim_bridge.technique!="PLASE" or p.ankles[1].rotation.y<0.25 or p.anim_bridge.contacts!=contacts+1:
		failures+=1
		push_error("ATHLETE_3D_VULKAN curved finish pose or contact failed")
	await capture("14_curved_finish")
	m.queue_free()
	await process_frame
	quit(failures)
