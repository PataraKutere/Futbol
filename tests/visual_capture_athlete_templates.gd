extends SceneTree
# Optional actual Mobile Vulkan close-up proof, not a generated portrait.
const Player=preload("res://scripts/player.gd")
const Templates=preload("res://scripts/player_templates.gd")
const OUT="user://visual_athlete_templates/"
var failures:=0
func capture(name:String)->void:
	for i in range(5): await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty() or img.save_png(OUT+name+".png")!=OK:
		push_error("ATHLETE_TEMPLATE_VULKAN capture failed "+name)
		failures+=1
		return
	var min_luma:=1.0
	var max_luma:=0.0
	for y in range(0,img.get_height(),12):
		for x in range(0,img.get_width(),12):
			var lum:=img.get_pixel(x,y).get_luminance()
			min_luma=minf(min_luma,lum)
			max_luma=maxf(max_luma,lum)
	if max_luma-min_luma<0.12:
		push_error("ATHLETE_TEMPLATE_VULKAN blank/flat capture "+name)
		failures+=1
	print("ATHLETE_TEMPLATE_VULKAN ",name," ",img.get_size()," luma_span=",max_luma-min_luma," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func _initialize()->void: call_deferred("run")
func run()->void:
	if RenderingServer.get_rendering_device()==null:
		push_error("ATHLETE_TEMPLATE_VULKAN no rendering device")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var scene:=Node3D.new()
	root.add_child(scene)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#132337")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#c8dfef")
	env.environment.ambient_light_energy=0.75
	scene.add_child(env)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-28,-24,0)
	key.light_energy=1.35
	scene.add_child(key)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-20,154,0)
	fill.light_energy=0.55
	scene.add_child(fill)
	var ids:Array=["arda","osimhen","mbappe","messi","ronaldo"]
	var players:Array=[]
	for i in ids.size():
		var template:=Templates.make(ids[i])
		var p=Player.new()
		scene.add_child(p)
		p.setup(0,Vector3((i-2)*0.53,0,0),false,int(template.number),template)
		p.set_physics_process(false)
		players.append(p)
	var cam:=Camera3D.new()
	scene.add_child(cam)
	cam.fov=42.0
	cam.position=Vector3(0,1.59,-2.2)
	cam.look_at(Vector3(0,1.50,0))
	cam.current=true
	await capture("01_templates_close")
	# Rotate all five real weighted bodies to expose sideburn, hairline,
	# forehead and garment seams. Same light/camera, no extra geometry.
	for p in players: p.rig.rotation.y=-0.62
	await capture("02_templates_threequarter")
	for p in players: p.rig.rotation.y=PI
	cam.position=Vector3(0,1.2,-3.0)
	cam.look_at(Vector3(0,1.06,0))
	await capture("03_templates_back_kit")
	scene.queue_free()
	await process_frame
	quit(failures)
