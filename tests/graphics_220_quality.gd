extends SceneTree
const Turf=preload("res://turf.gdshader")
const Visual=preload("res://scripts/athlete_visuals.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("GRAPHICS_220 "+label)
func run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	scene.set_physics_process(false)
	var detail=scene.stadium_atmosphere.detail
	var turf_texture:=Turf.get_default_texture_parameter("turf_noise") as Texture2D
	var img:=turf_texture.get_image()
	var lo:=1.0
	var hi:=0.0
	var sums:=Vector2.ZERO
	for y in range(1,255,7):
		for x in range(1,255,7):
			var c:=img.get_pixel(x,y)
			lo=minf(lo,c.a)
			hi=maxf(hi,c.a)
			sums+=Vector2(c.r,c.a)
	check(img.get_width()==256 and img.get_height()==256 and img.has_mipmaps(),"unchanged actual 256² mipmapped field data")
	check(hi-lo>0.6 and lo>0.0 and hi<1.0,"authored continuous moisture channel survives Godot import")
	check(Turf.code.count("textureGrad(")==3 and Turf.code.contains("macro_tap.a"),"existing three tap sites, no added terrain sampler")
	var side:=detail.get_node("SideSpectators") as MultiMeshInstance3D
	var ends:=detail.get_node("EndSpectators") as MultiMeshInstance3D
	var architecture:=detail.get_node("StadiumArchitecture") as MultiMeshInstance3D
	for batch in [side,ends,architecture]:
		check(batch.material_override.vertex_color_is_srgb and batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"authored color-space conversion, no shadow pass")
	check(detail.architecture_count==524 and detail.get_child_count()==3,"same neutral architecture count and 3 batches")
	var fields:=0
	for child in scene.get_children():
		if child is MultiMeshInstance3D and child.material_override is ShaderMaterial and child.material_override.shader==Turf: fields+=1
	var continuous:=scene.get_node_or_null("PitchRunoff") as MeshInstance3D
	check(fields==0 and continuous!=null and continuous.material_override.shader==Turf and continuous.material_override.get_shader_parameter("unified_pitch"),"one continuous pitch uses shared terrain resource without overlapping geometry")
	check(scene.players.size()==22,"actual 22 athletes retained")
	for player in scene.players:
		check(player.athlete_mesh.mesh.get_surface_count()==5,"five original weighted body surfaces")
		check(player.athlete_mesh.get_surface_override_material(2).shader==Visual.apparel_shader,"real shorts material uses revised cloth without extra surface")
	var key=scene.stadium_atmosphere.key_light
	var fill=scene.stadium_atmosphere.fill_light
	for mode in ["day","sunset","night"]:
		scene.apply_atmosphere(mode)
		check(key.shadow_enabled and not fill.shadow_enabled,"one shadowed key retained "+mode)
	var verts:int=side.multimesh.instance_count*18+ends.multimesh.instance_count*18+architecture.multimesh.instance_count*12
	check(verts==30948,"exact neutral stadium triangle budget")
	print("GRAPHICS_220_QUALITY ",checks-failures,"/",checks," moisture=",lo,"..",hi," stadium_triangles=",verts)
	scene.queue_free()
	await process_frame
	quit(failures)
