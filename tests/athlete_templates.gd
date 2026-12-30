extends SceneTree
const Player=preload("res://scripts/player.gd")
const Visual=preload("res://scripts/athlete_visuals.gd")
var checks:=0
var failed:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error("FAIL ATHLETE_TEMPLATES "+label)
	else: print("PASS ATHLETE_TEMPLATES ",label)

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var legacy=Player.new()
	root.add_child(legacy)
	legacy.setup(0,Vector3.ZERO,false,9,{"face":1,"hair":1,"skin":0,"hair_color":0})
	var base:Mesh=legacy.athlete_mesh.mesh
	var base_skin:Array=base.surface_get_arrays(0)
	var base_pos:PackedVector3Array=base_skin[Mesh.ARRAY_VERTEX]
	var presets:=[
		[3,4,0,0,3,176,76],
		[4,5,3,3,1,185,78],
		[5,6,1,0,1,178,73],
		[6,7,2,1,3,170,72],
		[7,1,0,0,1,187,83],
	]
	var hashes:Dictionary={}
	var body_meshes:Dictionary={}
	var hair_meshes:Dictionary={}
	for i in presets.size():
		var a:Array=presets[i]
		var p=Player.new()
		root.add_child(p)
		p.setup(0,Vector3(i*2.0,0,0),false,10+i,{"face":a[0],"hair":a[1],"skin":a[2],"hair_color":a[3],"beard":a[4],"height":a[5],"weight":a[6]})
		var mesh:Mesh=p.athlete_mesh.mesh
		var arr:Array=mesh.surface_get_arrays(0)
		var pos:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var changed:=0
		var lower:=0
		var max_delta:=0.0
		for v in pos.size():
			var d:=pos[v].distance_to(base_pos[v])
			if d>0.00001:
				changed+=1
				if base_pos[v].y<1.525 or base_pos[v].y>1.694: lower+=1
				max_delta=maxf(max_delta,d)
		print("TEMPLATE ",a[0]," moved=",changed," max_m=",max_delta)
		check(changed>=12 and lower==0 and max_delta<0.035,"bounded actual head vertices "+str(i))
		check(arr[Mesh.ARRAY_BONES]==base_skin[Mesh.ARRAY_BONES] and arr[Mesh.ARRAY_WEIGHTS]==base_skin[Mesh.ARRAY_WEIGHTS],"exact existing skin weights "+str(i))
		check(arr[Mesh.ARRAY_INDEX]==base_skin[Mesh.ARRAY_INDEX] and arr[Mesh.ARRAY_TEX_UV]==base_skin[Mesh.ARRAY_TEX_UV],"index and UV preserved "+str(i))
		check(mesh.get_surface_count()==base.get_surface_count() and p.athlete_skeleton.get_bone_count()==14 and p.athlete_mesh.skin.get_bind_count()==14,"no new body surfaces or bones")
		var identical_kit:=true
		for j in range(1,mesh.get_surface_count()):
			var b:=base.surface_get_arrays(j)
			var c:=mesh.surface_get_arrays(j)
			for z in b.size():
				if z==Mesh.ARRAY_NORMAL:
					for k in b[z].size():
						identical_kit=identical_kit and b[z][k].distance_to(c[z][k])<0.0002
				elif z==Mesh.ARRAY_TANGENT:
					for k in b[z].size():
						identical_kit=identical_kit and absf(b[z][k]-c[z][k])<0.0002
				else:
					identical_kit=identical_kit and b[z]==c[z]
		check(identical_kit,"unchanged clothes geometry, weights, UV and packing precision")
		hashes[hash(pos)]=true
		body_meshes[mesh]=true
		var hair:Array=p.rig.find_children("FittedHair","MeshInstance3D",true,false)
		check(hair.size()==1 and hair[0].get_parent().bone_name=="head","one bone-attached hair draw")
		hair_meshes[hair[0].mesh]=true
		var ha:Array=hair[0].mesh.surface_get_arrays(0)
		check(ha[Mesh.ARRAY_INDEX].size()/3<420 and hair[0].mesh.get_aabb().end.y<0.31,"bounded new hair geometry")
		var skin:ShaderMaterial=p.athlete_mesh.get_surface_override_material(0)
		check(skin.get_shader_parameter("beard_style")==a[4] and skin.get_shader_parameter("face_style")==a[0],"actual facial shader")
		var capsule:CapsuleShape3D=p.get_child(0).shape
		check(is_equal_approx(capsule.height,float(a[5])/100.0),"height collider")
		var old_pose:Quaternion=p.athlete_skeleton.get_bone_pose_rotation(p.head_bone)
		p.upper_balance=Vector3(0.15,-0.12,0.10)
		p.sync_skin()
		check(not p.athlete_skeleton.get_bone_pose_rotation(p.head_bone).is_equal_approx(old_pose),"actual animated head remains functional")
		check(Visual.face_mesh(base,a[0])==mesh,"shared cached template")
		p.queue_free()
	check(hashes.size()==5 and body_meshes.size()==5 and hair_meshes.size()==5,"five distinctive actual faces and hair meshes")
	check(legacy.athlete_mesh.mesh==base and Visual.face_mesh(base,0)==base and Visual.face_mesh(base,1)==base and Visual.face_mesh(base,2)==base,"legacy geometry unchanged")
	check(legacy.athlete_mesh.get_surface_override_material(0).get_shader_parameter("beard_style")==0,"legacy beard remains automatic")
	legacy.queue_free()
	await process_frame
	print("ATHLETE_TEMPLATES %d/%d passed"%[checks-failed,checks])
	quit(failed)
