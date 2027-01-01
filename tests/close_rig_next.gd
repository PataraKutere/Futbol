extends SceneTree
const Player=preload("res://scripts/player.gd")
var count:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	count+=1
	if ok: print("PASS CLOSE_RIG ",label)
	else:
		failed+=1
		push_error("FAIL CLOSE_RIG "+label)
func run()->void:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false,9,{"foot":"Sağ","face":3})
	var pos:Vector3=p.position
	var contacts:int=p.anim_bridge.contacts
	check(p.set_close_detail(true),"detailed skin instantiated")
	if not is_instance_valid(p.detail_rig):
		quit(1)
		return
	var d:Node3D=p.detail_rig
	var sk:Skeleton3D=d.skeleton
	check(sk.get_bone_count()==61 and p.athlete_skeleton.get_bone_count()==14,"61 joint presentation and 14 joint authoritative rig")
	var used:Dictionary={}
	var triangles:=0
	for i in d.mesh_node.mesh.get_surface_count():
		var a:Array=d.mesh_node.mesh.surface_get_arrays(i)
		triangles+=a[Mesh.ARRAY_INDEX].size()/3
		for k in a[Mesh.ARRAY_BONES].size():
			if a[Mesh.ARRAY_WEIGHTS][k]>0.0001: used[a[Mesh.ARRAY_BONES][k]]=true
	check(used.size()>=55 and triangles>=19000,"actual weighted geometry: %d joints, %d triangles"%[used.size(),triangles])
	check(d.fingers.size()==30 and d.metacarpals.size()==8,"complete articulated hand chains")
	p.begin_celebration("fist_pump",p.position,p.facing)
	p.celebration_step(0.42)
	for i in 30: p.sync_close_detail(1.0/60.0)
	var mapped:=true
	for i in d.source_bones.size():
		mapped=mapped and sk.get_bone_pose_rotation(d.target_bones[i]).is_equal_approx(p.athlete_skeleton.get_bone_pose_rotation(d.source_bones[i]))
	check(mapped,"all source pose rotations mirrored")
	check(d.grip[1]>0.8 and not sk.get_bone_pose_rotation(sk.find_bone("finger2-2.R")).is_equal_approx(Quaternion.IDENTITY),"actual weighted finger joint curls during celebration")
	check(p.position==pos and p.anim_bridge.contacts==contacts,"visual rig does not affect physics/contact counters")
	p.set_close_detail(false)
	check(p.athlete_mesh.visible and not is_instance_valid(p.detail_rig),"exact fallback restored")
	p.free()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.set_process(false)
	m.camera.position=m.user.position+Vector3(0,2.4,4.4)
	m.camera.look_at(m.user.position+Vector3.UP)
	m.update_close_detail(0.2,60.0)
	check(m.close_detail_actors.has(m.user) and m.close_detail_actors.size()<=2,"live camera enables bounded close-detail budget")
	m.update_close_detail(0.2,30.0)
	check(m.close_detail_actors.is_empty() and m.user.athlete_mesh.visible,"low frame-rate restores ordinary skin")
	if "--render-proof" in OS.get_cmdline_user_args():
		check(RenderingServer.get_rendering_device()!=null,"actual Vulkan renderer")
		m.controls.hide()
		m.camera.position=m.user.position+Vector3(1.05,1.25,-2.6)
		m.camera.look_at(m.user.position+Vector3.UP*0.95)
		m.camera.fov=41.0
		m.update_close_detail(0.2,60.0)
		check(m.close_detail_actors.has(m.user),"high detail visible in render fixture")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://close_rig_260"))
		for pose in ["neutral","fist_pump"]:
			if pose=="fist_pump":
				m.user.begin_celebration(pose,m.user.position,m.user.facing)
				m.user.celebration_step(0.42)
				m.user.sync_close_detail(0.3)
			for i in 5: await process_frame
			await RenderingServer.frame_post_draw
			var frame:=root.get_texture().get_image()
			check(frame!=null and not frame.is_empty() and frame.get_width()>=1280 and frame.save_png("user://close_rig_260/"+pose+".png")==OK,"real framebuffer "+pose)
	m.free()
	print("CLOSE_RIG %d/%d passed"%[count-failed,count])
	quit(1 if failed else 0)
