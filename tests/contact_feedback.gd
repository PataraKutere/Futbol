extends SceneTree
const SFX=preload("res://scripts/sfx.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CONTACT_FEEDBACK ",label)
	else:
		failures+=1
		push_error("CONTACT_FEEDBACK "+label)
func _initialize()->void: run.call_deferred()
func run()->void:
	check(SFX.phase_contact(0.49,0.51) and SFX.phase_contact(0.99,0.01),"two planted contact boundaries per gait cycle")
	check(not SFX.phase_contact(0.1,0.12) and not SFX.phase_contact(0.1,0.6) and not SFX.phase_contact(0.5,0.5),"no false step from idle, mid-stride or phase jump")
	var s:=SFX.new()
	root.add_child(s)
	var pos:=Vector3.ZERO
	s.footsteps(pos,true,1.0/60,0.0)
	var prior:=0.0
	var contacts:=0
	for i in range(1,121):
		pos.x+=0.06
		var ph:=fposmod(i/60.0*2.0,1.0)
		var played:=s.footsteps(pos,true,1.0/60,ph)
		if played:
			contacts+=1
			check(SFX.phase_contact(prior,ph),"actual audio cue at stance boundary "+str(contacts))
		prior=ph
	check(contacts>=7 and contacts<=8 and s.stride_contact_count==contacts,"physical travel and phase agree on bounded two-cycle cadence")
	var before:=s.step_count
	for i in 60: s.footsteps(pos,true,1.0/60,fposmod(float(i)*0.03,1.0))
	check(before==s.step_count and not s.step_active,"phase alone cannot emit without actual displacement")
	check(not s.footsteps(pos+Vector3(8,0,0),true,1.0/60,0.5),"teleport rejected even at contact phase")
	s.ball_contact("shot",Vector3.ZERO,0,12.0)
	var soft_gain:float=s.voices.shot.volume_db
	var soft_pitch:float=s.voices.shot.pitch_scale
	s._process(0.10)
	s.ball_contact("shot",Vector3.ZERO,0,29.0)
	check(s.voices.shot.volume_db>soft_gain and s.voices.shot.pitch_scale<soft_pitch and s.voices.shot.volume_db<=-8.0,"actual harder ball contact gets bounded louder deeper thump")
	check(s.voices.shot.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED and s.voices.pass.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"ball contact clips are non-loop")
	s.queue_free()
	await process_frame
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	var turf=m.turf_feedback
	check(not turf.visible and turf.multimesh.instance_count==4 and turf.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"one hidden bounded visual-only ground batch")
	for i in 9: turf.strike(Vector3(float(i),0,0),Vector3.FORWARD,1.0)
	check(turf.visible and turf.contacts==9 and turf.multimesh.instance_count==4 and turf.get_child_count()==0,"old scuffs recycled, no new nodes")
	turf._process(0.33)
	check(not turf.visible,"scuffs disappear after short lifetime")
	var count:int=turf.contacts
	turf.strike(Vector3(40,0,0),Vector3.FORWARD,1.0)
	turf.strike(Vector3.ZERO,Vector3.FORWARD,0.1)
	check(turf.contacts==count and not turf.visible,"no marks out of pitch or low load")
	m.controls.mode=0
	m.previous_mode=-1
	m.user.velocity=Vector3.ZERO
	m.impact=0.0
	m.camera_step(1.0/60)
	m.user.velocity=Vector3(0,0,-7.4)
	m.camera_step(1.0/60)
	check(m.camera_breath>0.0 and m.camera_breath<1.15,"sprint FOV response starts damped")
	for i in 60: m.camera_step(1.0/60)
	check(m.camera_breath<=1.15 and m.camera_breath>1.0,"camera breath bounded to 1.15 degrees")
	m.ball.position.y=5.0
	var height_before:float=m.camera_ball_height
	m.camera_step(1.0/60)
	check(m.camera_ball_height>height_before and m.camera_ball_height<2.4,"high-ball track changes gradually")
	m.live_camera_changed()
	check(m.camera_breath==0.0,"explicit camera mode switch clears transient zoom")
	if "--render-proof" in OS.get_cmdline_user_args():
		check(RenderingServer.get_rendering_device()!=null and RenderingServer.get_current_rendering_driver_name()=="vulkan","actual Mobile Vulkan render")
		# Same static scene and view before/after the real bounded batch.
		m.camera.position=Vector3(8,6,8)
		m.camera.look_at(Vector3(8,0,4))
		m.controls.visible=false
		turf.set_process(false)
		turf.clear_feedback()
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var old_image:=root.get_texture().get_image()
		var old_draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var contact_position:=Vector3(8,0,4)
		turf.strike(contact_position,Vector3.FORWARD,1.0)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var new_image:=root.get_texture().get_image()
		var new_draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var pixel:=Vector2i(m.camera.unproject_position(contact_position))
		var changed:=0
		for dy in range(-12,13):
			for dx in range(-12,13):
				var x:=pixel.x+dx
				var y:=pixel.y+dy
				if x<0 or x>=old_image.get_width() or y<0 or y>=old_image.get_height(): continue
				var a:=old_image.get_pixel(x,y)
				var b:=new_image.get_pixel(x,y)
				if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>0.04: changed+=1
		check(changed>0 and old_draws>0 and new_draws<=old_draws+1,"actual turf scuff visible without exceeding one draw call")
		print("CONTACT_FEEDBACK_VULKAN changed_pixels=",changed," draw_calls=",old_draws,"->",new_draws)
	m.queue_free()
	await process_frame
	print("CONTACT_FEEDBACK ",checks-failures,"/",checks)
	quit(1 if failures else 0)
