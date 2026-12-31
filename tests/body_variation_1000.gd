extends SceneTree
const Player=preload("res://scripts/player.gd")
const Visual=preload("res://scripts/athlete_visuals.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("BODY_VARIATION_1000 "+label)
func run()->void:
	var base_actor=Player.new()
	root.add_child(base_actor)
	base_actor.setup(0,Vector3.ZERO,false,3)
	var lean_actor=Player.new()
	root.add_child(lean_actor)
	lean_actor.setup(0,Vector3.ZERO,false,1)
	var broad_actor=Player.new()
	root.add_child(broad_actor)
	broad_actor.setup(0,Vector3.ZERO,false,2)
	var actors:Array=[base_actor,lean_actor,broad_actor]
	check(Visual.npc_build(3,0)==0 and Visual.npc_build(1,0)==1 and Visual.npc_build(2,0)==2,"stable build assignment")
	var body:Mesh=base_actor.athlete_mesh.mesh
	for build in [1,2]:
		var shaped:Mesh=actors[build].athlete_mesh.mesh
		check(shaped!=body and shaped.get_surface_count()==body.get_surface_count(),"shared original weighted surface count "+str(build))
		var moved:=0
		var torso_delta:=0.0
		var all_weights:=true
		var unchanged_contact:=true
		var finite:=true
		for i in body.get_surface_count():
			var a:=body.surface_get_arrays(i)
			var b:=shaped.surface_get_arrays(i)
			var pa:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var pb:PackedVector3Array=b[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=b[Mesh.ARRAY_NORMAL]
			all_weights=all_weights and a[Mesh.ARRAY_INDEX]==b[Mesh.ARRAY_INDEX] and a[Mesh.ARRAY_BONES]==b[Mesh.ARRAY_BONES] and a[Mesh.ARRAY_WEIGHTS]==b[Mesh.ARRAY_WEIGHTS]
			for j in pa.size():
				if pa[j]!=pb[j]:
					moved+=1
					torso_delta=maxf(torso_delta,absf(pa[j].x-pb[j].x))
					finite=finite and pb[j].is_finite() and normals[j].is_finite() and absf(normals[j].length()-1.0)<0.01
				if pa[j].y<=0.86 or pa[j].y>=1.52 or body.surface_get_material(i).resource_name in ["boots","socks"]:
					unchanged_contact=unchanged_contact and pa[j]==pb[j]
				unchanged_contact=unchanged_contact and is_equal_approx(pa[j].z,pb[j].z) and is_equal_approx(pa[j].y,pb[j].y)
		print("BODY_VARIATION build=",build," changed_vertices=",moved," max_width_delta_m=",torso_delta)
		check(moved>300 and torso_delta>0.010 and torso_delta<0.04,"distinct visible trunk silhouette "+str(build))
		check(all_weights and unchanged_contact and finite,"same actual skinning, indices, contact surfaces and dimensions "+str(build))
		var shape:CapsuleShape3D=actors[build].find_children("*","CollisionShape3D",false,false)[0].shape
		var neutral:CapsuleShape3D=base_actor.find_children("*","CollisionShape3D",false,false)[0].shape
		check(shape.radius==neutral.radius and shape.height==neutral.height and actors[build].rig.scale==base_actor.rig.scale,"physics capsule and actual skeleton scale unchanged")
	for p in actors:
		p.velocity=Vector3.FORWARD*4.0
		for i in 30: p.animate(1.0/60.0,4.0,p.velocity)
		p.athlete_skeleton.force_update_all_bone_transforms()
	for p in [lean_actor,broad_actor]:
		check(p.ankle_world(0).distance_to(base_actor.ankle_world(0))<0.0001 and p.ankle_world(1).distance_to(base_actor.ankle_world(1))<0.0001,"build leaves weighted visual boot contacts exact")
	var repeated=Player.new()
	root.add_child(repeated)
	repeated.setup(0,Vector3.ZERO,false,4)
	check(repeated.athlete_mesh.mesh==lean_actor.athlete_mesh.mesh and Visual.body_mesh_cache.size()==2,"two reusable cosmetic alternatives; no mesh per player")
	var custom=Player.new()
	root.add_child(custom)
	custom.setup(0,Vector3.ZERO,false,2,{"height":178,"weight":70,"face":0})
	check(custom.athlete_mesh.mesh==body,"career custom height/weight and facial selection remain authoritative")
	for p in actors+[repeated,custom]: p.free()
	print("BODY_VARIATION_1000 ",checks-failures,"/",checks)
	quit(failures)
