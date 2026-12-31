extends SceneTree
const OUT:="user://net_3d_capture/"
func _initialize()->void:
	run.call_deferred()
func frame_image()->Image:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run()->void:
	if RenderingServer.get_rendering_device()==null:
		push_error("NET_VULKAN requires actual renderer")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.controls.hide()
	m.ball.freeze=true
	var net=m.presentation_goal_nets[0]
	var cam:Camera3D=m.camera
	cam.fov=47
	cam.position=Vector3(6,3.6,-59.4)
	cam.look_at(Vector3(0,1.2,-54))
	var before:=await frame_image()
	if before==null or before.is_empty() or before.save_png(OUT+"05_net_rest.png")!=OK:
		quit(1)
		return
	if not net.goal_crossing(Vector3(0,1.2,-52.8),Vector3(0,0,-26)):
		quit(1)
		return
	net.set_process(false)
	net._process(net.delay+0.12)
	var after:=await frame_image()
	if after==null or after.is_empty() or after.save_png(OUT+"06_net_impact.png")!=OK:
		quit(1)
		return
	var changed:=0
	for y in range(0,before.get_height(),3):
		for x in range(0,before.get_width(),3):
			var a:=before.get_pixel(x,y)
			var b:=after.get_pixel(x,y)
			if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>0.08: changed+=1
	print("NET_VULKAN displaced_pixels=",changed," resolution=",after.get_size())
	net.clear_impact()
	m.ball.global_position=Vector3(0,0.11,-40)
	cam.position=Vector3(0.39,0.34,-39.44)
	cam.look_at(m.ball.global_position)
	cam.fov=42.0
	var ball_image:=await frame_image()
	var valid:=ball_image!=null and not ball_image.is_empty() and ball_image.save_png(OUT+"07_ball_material.png")==OK
	m.queue_free()
	await process_frame
	quit(0 if changed>20 and valid else 1)
