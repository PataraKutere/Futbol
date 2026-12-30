extends SceneTree
# Real 1080p Godot/Vulkan captures from production match and real rigs.
# No phone performance claim; the CI software adapter is visual only.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const OUT:="user://visual_037_athlete/"
var failed:=false
func _initialize() -> void: call_deferred("run")
func capture(name:String) -> void:
	for i in range(5): await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty() or img.get_width()<1920 or img.get_height()<1080:
		push_error("VULKAN_ATHLETE actual 1080p missing")
		failed=true
		return
	if img.save_png(OUT+name+".png")!=OK:
		push_error("VULKAN_ATHLETE write failed")
		failed=true
		return
	print("VULKAN_ATHLETE ",name," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," triangles=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func run() -> void:
	if RenderingServer.get_rendering_device()==null:
		push_error("VULKAN_ATHLETE renderer unavailable")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Career.session={}
	Profile.current=Profile.defaults()
	Profile.current.hair=1
	Profile.current.hair_color=0
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.controls.hide()
	m.restart=""
	m.ball.freeze=true
	m.user.position=Vector3(0,0.02,-3)
	m.user.rig.rotation.y=0.0
	m.camera.position=m.user.position+Vector3(0.25,1.55,-2.15)
	m.camera.look_at(m.user.position+Vector3(0,1.23,0))
	await capture("01_user_face_and_kit")
	# Opt-in 2x mode tested on the same camera, then restore the fast default.
	root.msaa_3d=Viewport.MSAA_2X
	await capture("04_user_face_msaa2x")
	root.msaa_3d=Viewport.MSAA_DISABLED
	m.camera.position=m.user.position+Vector3(0,1.65,2.65)
	m.camera.look_at(m.user.position+Vector3(0,1.17,0))
	await capture("02_user_jersey_and_scalp")
	var variants:Dictionary={}
	for p in m.players:
		if p==m.user: continue
		var hair=p.rig.find_children("FittedHair","MeshInstance3D",true,false)
		var key:String="Shaved" if hair.is_empty() else hair[0].mesh.resource_name
		if not variants.has(key): variants[key]=p
	var offset:=0
	for key in variants.keys():
		var p=variants[key]
		p.position=Vector3((offset-1.5)*0.76,0.02,-14)
		p.rig.rotation.y=0.0
		offset+=1
	m.camera.position=Vector3(0,1.65,-17.3)
	m.camera.look_at(Vector3(0,1.23,-14))
	await capture("03_actual_AI_hair_and_face_variants")
	m.queue_free()
	await process_frame
	quit(1 if failed else 0)
