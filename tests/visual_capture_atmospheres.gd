extends SceneTree
## Real Vulkan same-camera capture. Run with Xvfb or a physical display:
## godot --rendering-method mobile --rendering-driver vulkan --resolution 1920x1080 --script res://tests/visual_capture_atmospheres.gd
## Software Vulkan timings are visual/debug comparisons, NOT phone FPS.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const OUT:="user://visual_atmosphere/"
var failed:=false

func _initialize() -> void:
	run.call_deferred()

func capture(mode:String) -> void:
	# Let incremental sky/radiance and the renderer settle before measuring.
	for i in range(20):
		await process_frame
	var render_ms:Array[float]=[]
	var process_ms:Array[float]=[]
	var physics_ms:Array[float]=[]
	for i in range(16):
		var start:=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		render_ms.append((Time.get_ticks_usec()-start)/1000.0)
		process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.0)
		physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty() or img.get_width()!=1920 or img.get_height()!=1080:
		push_error("ATMOSPHERE_CAPTURE missing actual 1920x1080 framebuffer")
		failed=true
		return
	var path:=OUT+mode+".png"
	if img.save_png(path)!=OK:
		push_error("ATMOSPHERE_CAPTURE save failed "+path)
		failed=true
		return
	print("ATMOSPHERE_CAPTURE ",mode," ",img.get_width(),"x",img.get_height(),
		" draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" rendered_frame_wait_ms_mean=",render_ms.reduce(func(a,b):return a+b,0.0)/render_ms.size(),
		" CPU_process_ms_mean=",process_ms.reduce(func(a,b):return a+b,0.0)/process_ms.size(),
		" CPU_physics_ms_mean=",physics_ms.reduce(func(a,b):return a+b,0.0)/physics_ms.size())

func run() -> void:
	if RenderingServer.get_rendering_device()==null:
		push_error("ATMOSPHERE_CAPTURE no Vulkan rendering device")
		quit(1)
		return
	print("ATMOSPHERE_CAPTURE adapter=",RenderingServer.get_video_adapter_name()," driver=",RenderingServer.get_current_rendering_driver_name()," software/device visual check; not phone FPS")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3):
		await physics_frame
	m.set_physics_process(false)
	m.restart=""
	# Match baseline visual_capture_017 01_hud camera and layout exactly.
	m.user.position=Vector3(0,0.02,-3)
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0.0
	m.ball.freeze=true
	m.ball.position=Vector3(0,0.12,-3.65)
	m.ball.linear_velocity=Vector3.ZERO
	m.carrier=m.user
	m.controls.axis=Vector2(0.4,-0.5)
	m.camera.position=Vector3(6,7,7)
	m.camera.look_at(Vector3(0,0.8,-7))
	for mode in ["day","sunset","night"]:
		if not m.apply_atmosphere(mode):
			push_error("ATMOSPHERE_CAPTURE failed applying "+mode)
			failed=true
			continue
		await capture(mode)
	m.queue_free()
	await process_frame
	quit(1 if failed else 0)
