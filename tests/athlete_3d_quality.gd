extends SceneTree
const Visual=preload("res://scripts/athlete_visuals.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("ATHLETE_3D "+label)
func run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	scene.set_physics_process(false)
	var metadata:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/athlete-source.json"))
	check(FileAccess.get_sha256("res://assets/athlete.glb")==metadata.glb_sha256,"actual imported athlete matches sculpt provenance")
	check(metadata.relief_surfaces.shirt.moved>500 and metadata.relief_surfaces.shirt.max_displacement_m>0.015,"shirt actual spatial relief")
	check(metadata.relief_surfaces.shorts.max_displacement_m>0.010 and metadata.relief_surfaces.skin.max_displacement_m>0.002 and metadata.relief_surfaces.boots.moved==0,"actual clothing and face geometry with physical foot unchanged")
	var triangle_count:=0
	var mesh_nodes:=0
	for actor in scene.players:
		var body:Mesh=actor.athlete_mesh.mesh
		check(body.get_surface_count()==5 and actor.athlete_skeleton.get_bone_count()==14,"original draw surfaces and weighted deform rig")
		var triangles:=0
		for i in body.get_surface_count():
			var a:=body.surface_get_arrays(i)
			var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			triangles+=roundi(float(indices.size())/3.0)
			var valid:=weights.size()==p.size()*4
			for v in p.size():
				valid=valid and p[v].is_finite() and n[v].is_finite() and absf(n[v].length()-1.0)<0.01
				if valid:
					var j:=v*4
					valid=absf(weights[j]+weights[j+1]+weights[j+2]+weights[j+3]-1.0)<0.015
			check(valid,"finite relief positions normals and preserved normalized skin weights")
			if body.surface_get_material(i).resource_name=="boots":
				var material:ShaderMaterial=actor.athlete_mesh.get_surface_override_material(i)
				check(material.shader.code.contains("ROUGHNESS") and material.shader.code.contains("sole") and material.shader.code.contains("lace"),"shoe PBR sole/upper material on existing surface")
		triangle_count+=triangles
		mesh_nodes+=actor.rig.find_children("*","MeshInstance3D",true,false).size()
		check(triangles==9546,"same triangle count per player")
		actor.animate(1.0/60.0,4.0,actor.facing*4.0)
		var sk:Skeleton3D=actor.athlete_skeleton
		sk.force_update_all_bone_transforms()
		var animated_finite:=true
		for i in sk.get_bone_count(): animated_finite=animated_finite and sk.get_bone_global_pose(i).is_finite()
		check(animated_finite,"weighted physical gait with refined geometry")
	check(triangle_count==scene.players.size()*9546 and mesh_nodes<=scene.players.size()*2,"no added body triangles or athlete draw nodes")
	print("ATHLETE_3D players=",scene.players.size()," body_triangles=",triangle_count," mesh_nodes=",mesh_nodes," ",
		checks-failures,"/",checks)
	scene.queue_free()
	await process_frame
	quit(failures)
