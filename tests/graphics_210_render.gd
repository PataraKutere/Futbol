extends SceneTree
## Actual Mobile Vulkan comparison on the same production scene and poses.
## The software adapter's timing is NOT a phone FPS benchmark.
const OUT="user://graphics_210/"
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
var failures:=0
func _initialize()->void: run.call_deferred()
func capture(label:String)->void:
	for i in 8: await process_frame
	var samples:Array[float]=[]
	for i in 10:
		var start:=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		samples.append(float(Time.get_ticks_usec()-start)/1000.0)
		await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty() or img.save_png(OUT+label+".png")!=OK:
		push_error("GRAPHICS_210 missing framebuffer "+label)
		failures+=1
		return
	samples.sort()
	var row={
		"label":label,"adapter":RenderingServer.get_video_adapter_name(),
		"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"triangles":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"objects":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		"median_frame_wait_ms":samples[5],
		"resolution":str(img.get_size())
	}
	print("GRAPHICS_210_RENDER ",JSON.stringify(row))
	var lo:=1.0
	var hi:=0.0
	for y in range(0,img.get_height(),10):
		for x in range(0,img.get_width(),10):
			var v:=img.get_pixel(x,y).get_luminance()
			lo=minf(lo,v)
			hi=maxf(hi,v)
	if hi-lo<0.14:
		push_error("GRAPHICS_210 flat capture "+label)
		failures+=1
func run()->void:
	if RenderingServer.get_rendering_device()==null:
		push_error("GRAPHICS_210 Vulkan required")
		quit(1)
		return
	Engine.max_fps=0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Career.session={}
	Profile.current=Profile.defaults()
	Profile.current.face=6
	Profile.current.hair=7
	Profile.current.beard=3
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.controls.hide()
	m.ball.freeze=true
	m.user.position=Vector3(0,0.02,-3)
	m.user.rig.rotation.y=0.0
	m.user.facing=Vector3.FORWARD
	m.camera.fov=42.0
	m.camera.position=Vector3(0.25,1.50,-4.4)
	m.camera.look_at(Vector3(0,1.34,-3.0))
	m.apply_atmosphere("day")
	await capture("01_face_cloth")
	m.camera.fov=48.0
	m.camera.position=Vector3(1.7,0.88,-7.5)
	m.camera.look_at(Vector3(0,0.3,-3.0))
	await capture("02_grass_close")
	m.camera.fov=54.0
	m.camera.position=Vector3(26,19,0)
	m.camera.look_at(Vector3(0,0,-7.0))
	await capture("03_broadcast_day")
	m.apply_atmosphere("night")
	await capture("04_broadcast_night")
	m.queue_free()
	await process_frame
	quit(failures)
