extends SceneTree
## Actual Mobile Vulkan production match; visual proof only, not phone FPS.
const Crest=preload("res://scripts/crest_surface.gd")
const OUT="user://visual_200/"
var failures:=0
func _initialize()->void: run.call_deferred()
func capture(name:String)->void:
	for i in range(8): await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty() or image.save_png(OUT+name+".png")!=OK:
		failures+=1
		push_error("VISUAL_200_VULKAN capture failed "+name)
		return
	var lo:=1.0
	var hi:=0.0
	for y in range(0,image.get_height(),12):
		for x in range(0,image.get_width(),12):
			var luma:=image.get_pixel(x,y).get_luminance()
			lo=minf(lo,luma)
			hi=maxf(hi,luma)
	if hi-lo<0.12:
		failures+=1
		push_error("VISUAL_200_VULKAN flat capture "+name)
	print("VISUAL_200_VULKAN ",name," resolution=",image.get_size()," luma_span=",hi-lo," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func run()->void:
	if RenderingServer.get_rendering_device()==null:
		push_error("VISUAL_200_VULKAN renderer unavailable")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	m.controls.hide()
	m.ball.freeze=true
	var p=m.user
	p.position=Vector3(0,0.02,-3)
	p.rig.rotation.y=0.0
	p.facing=Vector3.FORWARD
	p.clear_tackle()
	# Synthetic test mark with an opaque white source background. No private
	# club art is copied or leaked. It verifies the actual jersey decal.
	var src:=Image.create_empty(96,80,false,Image.FORMAT_RGBA8)
	src.fill(Color.WHITE)
	for y in 80:
		for x in 96:
			if Vector2(x-48,y-40).length()<29.0:
				src.set_pixel(x,y,Color("#c23f42") if absf(float(x-48))>7.0 else Color("#f4e5b7"))
	p.club_badge=ImageTexture.create_from_image(Crest.prepared(src))
	for j in p.athlete_mesh.mesh.get_surface_count():
		if p.athlete_mesh.mesh.surface_get_material(j).resource_name=="shirt":
			p.athlete_mesh.set_surface_override_material(j,p.kit(p.shirt))
	var cam:Camera3D=m.camera
	cam.fov=42
	m.apply_atmosphere("day")
	cam.position=p.position+Vector3(0.22,1.45,-1.25)
	cam.look_at(p.position+Vector3(0,1.35,0))
	await capture("01_chest_decal_face")
	p.begin_kick(0.7,0.6,"shot","RÖVEŞATA",false,p.position+Vector3(0.11,1.18,0.42),Vector3.BACK)
	cam.position=p.position+Vector3(2.0,1.3,-1.2)
	cam.look_at(p.position+Vector3(0,0.88,0))
	await capture("02_overhead_impact")
	p.clear_tackle()
	cam.position=Vector3(5.0,1.10,-44.5)
	cam.look_at(Vector3(0,0.8,-52.0))
	await capture("03_day_turf_net")
	m.apply_atmosphere("night")
	await capture("04_night_turf_net")
	m.queue_free()
	await process_frame
	quit(failures)
