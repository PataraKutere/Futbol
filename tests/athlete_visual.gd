extends SceneTree
const Player=preload("res://scripts/player.gd")
const Visual=preload("res://scripts/athlete_visuals.gd")
var checks:=0
var fails:=0
func check(ok:bool,label:String) -> void:
	checks+=1
	if ok: print("PASS ATHLETE_VISUAL ",label)
	else:
		fails+=1
		push_error("FAIL ATHLETE_VISUAL "+label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	scene.set_physics_process(false)
	var counts:Dictionary={}
	var total:=0
	var style_meshes:Dictionary={}
	var face_scales:Dictionary={}
	var old_meshes:=0
	var old_verts:=0
	for p in scene.players:
		var hair=p.rig.find_children("FittedHair","MeshInstance3D",true,false)
		old_meshes+=p.rig.find_children("*","MeshInstance3D",true,false).size()
		check(hair.size()<=1,"at most one hair draw for #"+str(p.jersey_number))
		check(p.athlete_skeleton.get_bone_count()==14 and p.athlete_mesh.skin.get_bind_count()==14,"unchanged 14 bone skinned rig")
		if hair.size()==1:
			var mesh:Mesh=hair[0].mesh
			var arrays:=mesh.surface_get_arrays(0)
			var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			style_meshes[mesh.resource_name]=mesh
			var box:=mesh.get_aabb()
			print("SCALP ",mesh.resource_name," triangles=",indices.size()/3," bbox=",box)
			check(pos.size()>20 and not indices.is_empty() and indices.size()/3<420,"bounded scalp triangles")
			check(box.size.x<0.19 and box.end.y<0.30 and box.size.z<0.24,"scalp remains inside real head envelope")
			check(hair[0].get_parent() is BoneAttachment3D and hair[0].get_parent().bone_name=="head","hair follows same animated head")
			total+=indices.size()/3
		var skin:Material=p.athlete_mesh.get_surface_override_material(0)
		check(skin is ShaderMaterial and skin.get_shader_parameter("skin_tint") is Color,"actual skin surface material")
		face_scales[p.athlete_skeleton.get_bone_pose_scale(p.athlete_skeleton.find_bone("head"))]=true
		var kit_count:=0
		for i in p.athlete_mesh.mesh.get_surface_count():
			var mt:Material=p.athlete_mesh.get_surface_override_material(i)
			if mt is ShaderMaterial and mt.get_shader_parameter("shirt_no")==p.jersey_number:
				kit_count+=1
		check(kit_count==1,"number preserved on shirt")
	check(style_meshes.size()==3 and Visual.hair_cache.size()==3,"three shared distinct scalp variants")
	check(face_scales.size()>=3,"three head shapes in actual match")
	check(old_meshes<=44,"one body and max one scalp per athlete")
	check(total<22*420,"hair geometry budget "+str(total))
	# Physical collider remains linked only to saved profile height/weight, not
	# new cosmetic AI selections. Test all four selectable styles.
	for style in range(4):
		var p=Player.new()
		p.setup(0,Vector3.ZERO,false,9,{"hair":style,"face":1,"skin":2,"hair_color":1,"height":192,"weight":86})
		var c:CapsuleShape3D=p.get_child(0).shape
		check(is_equal_approx(c.height,1.92),"saved stature preserved for hair "+str(style))
		check(p.rig.find_children("FittedHair","MeshInstance3D",true,false).size()==(0 if style==3 else 1),"saved hairstyle "+str(style))
		p.free()
	check(scene.player_marker is Sprite3D and scene.player_marker.fixed_size and scene.player_marker.texture!=null,"vector fixed-size overhead star")
	print("ATHLETE_VISUAL geometry hair_triangles=",total," body_mesh_nodes=",old_meshes," scalp_variants=",style_meshes.size())
	scene.queue_free()
	await process_frame
	print("ATHLETE_VISUAL %d/%d passed"%[checks-fails,checks])
	quit(fails)
