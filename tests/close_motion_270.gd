extends SceneTree
const Player=preload("res://scripts/player.gd")
var checks:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CLOSE_MOTION_270 ",label)
	else:
		failed+=1
		push_error("FAIL CLOSE_MOTION_270 "+label)
func hand_gap(p:CharacterBody3D,target:Vector3)->float:
	var sk:Skeleton3D=p.athlete_skeleton
	sk.force_update_all_bone_transforms()
	var worst:=0.0
	for j in 2:
		var wrist:=sk.to_global(sk.get_bone_global_pose(p.joint_bones[j*6+5]).origin)
		worst=maxf(worst,wrist.distance_to(target))
	return worst
func run()->void:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false,9,{"foot":"Sağ","face":3})
	check(p.set_close_detail(true),"actual detailed weighted rig")
	var d=p.detail_rig
	# Converged pose should not dirty the render skeleton at 120Hz.
	for i in 120: p.sync_close_detail(1.0/120.0)
	var writes:int=d.native_pose_writes
	var copies:int=d.source_pose_copies
	for i in 120: p.sync_close_detail(1.0/120.0)
	check(d.native_pose_writes==writes and d.source_pose_copies==copies,"120 redundant render frames require zero native pose writes")
	p.velocity=Vector3.FORWARD*4
	p.animate(1.0/60.0,4.0,p.velocity)
	p.sync_close_detail(1.0/120.0)
	check(d.source_pose_copies==copies+1 and d.native_pose_writes>writes,"actual new simulation pose publishes")
	var mapped:=true
	for i in d.source_bones.size():
		mapped=mapped and d.skeleton.get_bone_pose_rotation(d.target_bones[i]).is_equal_approx(p.athlete_skeleton.get_bone_pose_rotation(d.source_bones[i]))
	check(mapped,"full authoritative pose remains exact")
	var body:Vector3=p.position
	var contacts:int=p.anim_bridge.contacts
	p.begin_tackle(Vector3.FORWARD,true)
	for i in 24: p.sync_close_detail(1.0/60.0)
	check(d.spread[0]>0.7 and d.grip[0]<0.15,"slide brace opens individual fingers")
	check(p.position==body and p.anim_bridge.contacts==contacts,"secondary pose never changes contact or position")
	p.free()
	var keeper=Player.new()
	root.add_child(keeper)
	keeper.setup(0,Vector3.ZERO,true,1,{})
	check(keeper.set_close_detail(true),"keeper uses real detailed mesh")
	var kd=keeper.detail_rig
	keeper.save_height=1.5
	keeper.begin_save(1.0,20.0,1.0,false,true,"corner")
	for i in 18: keeper.sync_close_detail(1.0/60.0)
	var open_angle:Quaternion=kd.skeleton.get_bone_pose_rotation(kd.skeleton.find_bone("finger5-1.R"))
	check(kd.spread[0]>0.8 and kd.grip[0]<0.12,"parry presents open fingers")
	keeper.begin_save(1.0,25.0,1.0,false,true,"punch")
	for i in 18: keeper.sync_close_detail(1.0/60.0)
	check(kd.grip[0]>0.85 and kd.spread[0]<0.10,"punch closes fist")
	check(not kd.skeleton.get_bone_pose_rotation(kd.skeleton.find_bone("finger5-1.R")).is_equal_approx(open_angle),"weighted digit actually rotates differently")
	keeper.begin_save(0.0,8.0,0.0,true,true,"catch")
	keeper.save_time=0.24
	for i in 18: keeper.sync_close_detail(1.0/60.0)
	check(kd.grip[0]>0.50 and kd.grip[0]<0.7 and keeper.keeper_hands,"secured ball gets cupped grip")
	keeper.save_time=0
	keeper.keeper_hands=false
	for i in 18: keeper.sync_close_detail(1.0/60.0)
	check(kd.grip[0]<0.15 and kd.spread[0]>0.45,"recovery relaxes grip")
	keeper.clear_tackle()
	keeper.keeper_hands=true
	keeper.save_time=0
	keeper.keeper_hold_target=Vector3.INF
	var target:=Vector3(0,0.77,-0.48)
	for i in 60: keeper.animate(1.0/60.0,0.0,Vector3.ZERO)
	var old_gap:=hand_gap(keeper,target)
	var serial:int=keeper.anim_bridge.contacts
	keeper.keeper_hold_target=target
	for i in 60: keeper.animate(1.0/60.0,0.0,Vector3.ZERO)
	var new_gap:=hand_gap(keeper,target)
	check(old_gap>0.4 and new_gap<0.24 and new_gap<old_gap*0.55,"actual weighted wrists approach the held ball: %.3f -> %.3f m"%[old_gap,new_gap])
	check(keeper.anim_bridge.contacts==serial and keeper.position==Vector3.ZERO,"hold IK leaves gameplay transform and contacts unchanged")
	keeper.keeper_hands=false
	for i in 30: keeper.animate(1.0/120.0,0.0,Vector3.ZERO)
	check(keeper.keeper_hold_blend<0.01,"released hold fades at 120Hz")
	keeper.free()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.set_process(false)
	m.camera.position=m.user.position+Vector3(0,2.4,4.4)
	m.camera.look_at(m.user.position+Vector3.UP)
	m.update_close_detail(0.2,60.0)
	check(m.close_detail_budget==2 and m.close_detail_actors.has(m.user),"first close camera has two slot cap")
	for fps in [54.0,56.0,53.0,55.0]: m.update_close_detail(0.2,fps)
	check(m.close_detail_budget==2,"stable budget around previous 55 FPS boundary")
	m.update_close_detail(0.2,49.0)
	check(m.close_detail_budget==1 and m.close_detail_actors.size()<=1,"sustained lower rate reduces detail")
	m.update_close_detail(0.2,56.0)
	check(m.close_detail_budget==1,"promotion hysteresis prevents reallocation")
	m.update_close_detail(0.2,59.0)
	check(m.close_detail_budget==2,"higher rate restores detail")
	m.update_close_detail(0.2,30.0)
	check(m.close_detail_budget==0 and m.close_detail_actors.is_empty(),"emergency low rate clears detail")
	var match_keeper:CharacterBody3D
	for actor in m.active_roster:
		if actor.is_keeper and actor.team==0:
			match_keeper=actor
			break
	check(is_instance_valid(match_keeper),"actual roster keeper")
	match_keeper.position=Vector3(0,0,49.0)
	match_keeper.facing=Vector3.FORWARD
	m.reset_ball(match_keeper.position+Vector3(0,0.77,-0.48))
	m.ball.freeze=false
	m.carrier=match_keeper
	match_keeper.keeper_hands=true
	var ball_position:Vector3=m.ball.position
	m.update_carrier(1.0/60.0)
	check(match_keeper.keeper_hold_target.is_equal_approx(ball_position) and m.ball.position.is_equal_approx(ball_position) and m.carrier==match_keeper,"live physical carrier publishes ball target without teleport")
	if "--render-proof" in OS.get_cmdline_user_args():
		check(RenderingServer.get_rendering_device()!=null,"real Vulkan renderer")
		m.controls.hide()
		m.ball.freeze=true
		m.ball.position=ball_position
		m.camera.position=match_keeper.position+Vector3(1.1,1.25,-2.8)
		m.camera.look_at(match_keeper.position+Vector3.UP*0.90)
		m.camera.fov=41.0
		m.update_close_detail(0.2,60.0)
		check(m.close_detail_actors.has(match_keeper),"close keeper in actual scene")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://close_motion_270"))
		for pose in ["held_ball","parry"]:
			match_keeper.keeper_hands=pose=="held_ball"
			match_keeper.save_time=0.0
			match_keeper.keeper_hold_target=m.ball.position
			if pose=="parry":
				match_keeper.save_height=1.4
				match_keeper.begin_save(1.0,18.0,1.9,false,true,"corner")
			for i in (18 if pose=="held_ball" else 6):
				match_keeper.animate(1.0/60.0,0.0,Vector3.ZERO)
				match_keeper.sync_close_detail(1.0/60.0)
			for i in 5: await process_frame
			await RenderingServer.frame_post_draw
			var frame:=root.get_texture().get_image()
			check(frame!=null and not frame.is_empty() and frame.get_width()>=1280 and frame.save_png("user://close_motion_270/"+pose+".png")==OK,"actual framebuffer "+pose)
	m.free()
	print("CLOSE_MOTION_270 %d/%d passed"%[checks-failed,checks])
	quit(1 if failed else 0)
