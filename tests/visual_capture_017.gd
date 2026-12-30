extends SceneTree
# Requires a real Vulkan rendering device and a display (Xvfb/lavapipe is valid
# visual smoke only, never a POCO performance benchmark).
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const OUT:="user://visual_017/"
var failed:=false

func _initialize() -> void:
	call_deferred("run")

func capture(name:String) -> void:
	for i in range(5): await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty() or img.get_width()<1920 or img.get_height()<1080:
		push_error("VULKAN_CAPTURE missing 1080p framebuffer")
		failed=true
		return
	var path:=OUT+name+".png"
	var err:=img.save_png(path)
	if err!=OK:
		push_error("VULKAN_CAPTURE save failed "+str(err))
		failed=true
	else:
		print("VULKAN_CAPTURE ",name," ",img.get_width(),"x",img.get_height()," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

func run() -> void:
	if RenderingServer.get_rendering_device()==null:
		push_error("VULKAN_CAPTURE no rendering device")
		quit(1)
		return
	print("VULKAN_CAPTURE adapter=",RenderingServer.get_video_adapter_name()," software/device visual check; not phone FPS")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.restart=""
	m.ball.freeze=false
	m.user.position=Vector3(0,0.02,-3)
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0.0
	m.ball.position=Vector3(0,0.12,-3.65)
	m.ball.linear_velocity=Vector3.ZERO
	m.carrier=m.user
	m.controls.axis=Vector2(0.4,-0.5)
	m.camera.position=Vector3(6,7,7)
	m.camera.look_at(Vector3(0,0.8,-7))
	await capture("01_hud")
	m.controls.visible=false
	m.camera.position=m.user.position+Vector3(0,1.65,2.65)
	m.camera.look_at(m.user.position+Vector3(0,1.17,0))
	await capture("02_jersey_close")
	m.camera.position=m.user.position+Vector3(0,2.2,6.8)
	m.camera.look_at(m.user.position+Vector3(0,1.0,0))
	await capture("03_jersey_medium")
	m.controls.visible=true
	m.stop_play("Korner",0,Vector3(33.4,0,-51.5))
	m.set_piece_style("ORTA")
	m.set_piece_contact(Vector2(0.7,0.35))
	m.set_piece_power(0.66)
	m.set_piece_aim(Vector2(30,-20))
	m.piece_preview(0.016)
	m.resume_play(0.01)
	await capture("04_set_piece")
	# Controlled late-match physical shot, not a fabricated broadcast card.
	m.clock=232.0
	m.score.assign([0,0])
	m.restart=""
	m.reset_ball(Vector3(0,0.14,-47.0))
	m.ball.freeze=false
	m.user.position=Vector3(0,0.02,-46.55)
	m.user.facing=Vector3.FORWARD
	m.user.velocity=Vector3.ZERO
	m.carrier=m.user
	m.cooldown=0.0
	m.touch_delay=0.0
	m.queued_action="ŞUT"
	m.queued_style="GÜÇ"
	if not m.kick(m.user,Vector3(0,0,-52.5),24.0,0.55,0.0,"shot"):
		push_error("VULKAN_CAPTURE shot was not accepted")
		failed=true
	for i in range(40):
		await physics_frame
		m.boundary()
		if m.score[0]>0: break
	if m.shot_summary.get("result","")!="goal":
		push_error("VULKAN_CAPTURE physical shot result missing")
		failed=true
	m.update_match_atmosphere()
	m.controls.update_presentation(0.2)
	m.camera.position=Vector3(6,7,7)
	m.camera.look_at(Vector3(0,0.8,-7))
	await capture("05_late_goal_summary")
	m.queue_free()
	await process_frame
	var menu=load("res://entry.tscn").instantiate()
	root.add_child(menu)
	await capture("06_main_menu_version")
	menu.queue_free()
	await process_frame
	quit(1 if failed else 0)
