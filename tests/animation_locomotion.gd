extends SceneTree
const Player=preload("res://scripts/player.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
const Locomotion=preload("res://scripts/player_locomotion.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0

func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS LOCOMOTION ",label)
	else:
		failures+=1
		push_error("FAIL LOCOMOTION "+label)

func finite_bones(p)->bool:
	var skeleton:Skeleton3D=p.athlete_skeleton
	skeleton.force_update_all_bone_transforms()
	for i in range(skeleton.get_bone_count()):
		var transform:=skeleton.get_bone_global_pose(i)
		if not transform.is_finite(): return false
	return true

func gait_measure(p,pace:float)->Dictionary:
	p.velocity=Vector3.FORWARD*pace
	p.facing=Vector3.FORWARD
	p.turn_lean=0.0
	# Settle the visual response, then measure one second of actual bone motion.
	for i in range(30): p.animate(1.0/60.0,pace)
	var cycles:=0.0
	var velocity_error:=0.0
	var samples:=0
	var finite:=true
	var skin:Skeleton3D=p.athlete_skeleton
	var foot:int=skin.find_bone("foot_L")
	var last:Vector3=skin.get_bone_global_pose(foot).origin
	var prior_phase:float=p.locomotion.phase
	for i in range(60):
		p.animate(1.0/60.0,pace)
		finite=finite and finite_bones(p)
		var after:Vector3=skin.get_bone_global_pose(foot).origin
		var next_phase:float=p.locomotion.phase
		cycles+=fposmod(next_phase-prior_phase,1.0)
		if prior_phase>0.035 and next_phase>=prior_phase and next_phase<float(p.locomotion.stance)-0.035:
			# Model moves forward -Z; its ground-contact ankle moves +Z
			# relative to the player. This is from the actual weighted skeleton.
			velocity_error+=absf((after.z-last.z)*60.0*p.rig.scale.z-pace)
			samples+=1
		last=after
		prior_phase=next_phase
	return {"cycles":cycles,"stance_error":velocity_error/maxi(samples,1),"samples":samples,"finite":finite}

func run()->void:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	p.animate(0.1,0)
	check(p.locomotion.cadence==0.0 and p.gait==0.0,"idle stops visual and gameplay gait")
	var skin:Skeleton3D=p.athlete_skeleton
	var foot_l:int=skin.find_bone("foot_L")
	var foot_r:int=skin.find_bone("foot_R")
	var torso:int=skin.find_bone("torso")
	var thigh:=skin.find_bone("thigh_R")
	var arm:=skin.find_bone("upper_R")
	var before_meshes:int=p.rig.find_children("*","MeshInstance3D",true,false).size()
	var slow:=gait_measure(p,1.6)
	var fast:=gait_measure(p,7.4)
	print("GAIT actual_slow=",slow," actual_fast=",fast)
	check(float(slow.cycles)>1.0 and float(slow.cycles)<1.5,"natural walk cadence")
	check(float(fast.cycles)>2.3 and float(fast.cycles)<2.9 and float(fast.cycles)>float(slow.cycles),"natural sprint cadence")
	check(int(slow.samples)>10 and float(slow.stance_error)<0.45,"walk stance ankle speed tracks root")
	check(int(fast.samples)>5 and float(fast.stance_error)<1.8,"run stance ankle speed tracks root")
	check(bool(slow.finite) and bool(fast.finite) and finite_bones(p),"all 14 weighted transforms finite")
	check(skin.get_bone_pose_rotation(foot_l)!=skin.get_bone_pose_rotation(foot_r),"real opposing foot phases")
	check(skin.get_bone_pose_rotation(torso).get_euler().length()>0.04,"actual torso balance bone moves")
	check(p.athlete_mesh.skin.get_bind_count()==14 and p.rig.find_children("*","MeshInstance3D",true,false).size()==before_meshes,"no replacement or extra skin render meshes")
	var phase_before:float=p.phase
	var gait_before:float=p.gait
	var dt:=1.0/60.0
	var test_pace:=2.4
	var expected_gait:=move_toward(gait_before,clampf(test_pace/3.0,0,1),dt*5.0)
	var original_phase:=fposmod(phase_before+dt*lerpf(0.90,2.65,clampf(test_pace/7.4,0,1))*expected_gait,1.0)
	p.animate(dt,test_pace)
	check(is_equal_approx(p.phase,original_phase),"original gameplay contact clock unchanged")
	# Abrupt directional turn and physical speed reduction: 9 frames ~150ms.
	for i in range(20):
		p.velocity=Vector3.FORWARD*6.0
		p.animate(dt,6.0)
	var running_pitch:float=p.upper_balance.x
	var running_arm:Quaternion=skin.get_bone_pose_rotation(arm)
	for i in range(9):
		var decel:=6.0-float(i+1)*0.28
		p.velocity=Vector3.RIGHT*decel
		p.animate(dt,decel)
	check(p.locomotion.brake>0.55 and p.upper_balance.x>running_pitch+0.08,"actual deceleration visibly braces torso")
	check(p.locomotion.turn>0.37 and p.locomotion.direction.y>0.85,"lateral gait responds over 150ms")
	check(not skin.get_bone_pose_rotation(arm).is_equal_approx(running_arm) and p.legs[0].rotation.z!=0.0,"counterbalance arms and lateral boot placement")
	check(finite_bones(p),"abrupt direction/brake remain finite")
	for i in range(24):
		p.velocity=Vector3.ZERO
		p.animate(dt,0.0)
	check(p.locomotion.cadence==0.0 and p.locomotion.brake<0.1,"stopped athlete settles")
	p.clear_tackle()
	p.begin_receive(Vector3.RIGHT*14,0.8)
	check(p.anim_bridge.active==Bridge.Action.RECEIVE and skin.get_bone_pose_rotation(thigh).get_euler().x>0.16,"actual same-frame right foot cushioning pose")
	p.begin_tackle(Vector3.FORWARD,true)
	var locked:Quaternion=skin.get_bone_pose_rotation(thigh)
	p.begin_kick(0.8,0.7,"shot","GÜÇ")
	check(p.anim_bridge.active==Bridge.Action.TACKLE and skin.get_bone_pose_rotation(thigh).is_equal_approx(locked),"lower priority kick does not override tackle pose")
	p.queue_free()
	await process_frame
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var shooter=m.user
	shooter.clear_tackle()
	shooter.position=Vector3(0,0.02,-35.0)
	m.reset_ball(Vector3(0,0.14,-35.65))
	m.restart=""
	m.ball.freeze=false
	# Let the physics server consume the unfrozen rigid-body transform and mass.
	for i in range(3): await physics_frame
	m.carrier=shooter
	m.cooldown=0.0
	m.touch_delay=0.0
	var striking_bone:int=shooter.athlete_skeleton.find_bone("thigh_R" if shooter.kick_leg==1 else "thigh_L")
	var kick_before:Quaternion=shooter.athlete_skeleton.get_bone_pose_rotation(striking_bone)
	var shots:int=m.match_shots[0]
	var initial_speed:float=m.ball.linear_velocity.length()
	check(m.kick(shooter,Vector3(0,0,-52.5),24.0,2.0,0.0,"shot"),"real match shot accepted")
	check(shooter.anim_bridge.active==Bridge.Action.SHOOT and m.match_shots[0]==shots+1 and not shooter.athlete_skeleton.get_bone_pose_rotation(striking_bone).is_equal_approx(kick_before),"same actual event registers shot and weighted contact pose")
	for i in range(3): await physics_frame
	print("KICK velocity=",m.ball.linear_velocity," prior_speed=",initial_speed)
	check(m.ball.linear_velocity.length()>initial_speed+15.0,"existing real kick impulse remains")
	check(shooter.anim_bridge.impact_frame==0,"shot impact aligned to impulse")
	m.publish_shot_result("blocked")
	check(shooter.anim_bridge.active==Bridge.Action.LOCOMOTION and shooter.kick_time==0,"block ends shooter follow-through")
	var goalkeeper=m.players[21]
	goalkeeper.save_height=2.0
	goalkeeper.save_side=1.0
	var goal_skin:Skeleton3D=goalkeeper.athlete_skeleton
	var reach_arm:int=goal_skin.find_bone("upper_L")
	var reach_before:Quaternion=goal_skin.get_bone_pose_rotation(reach_arm)
	goalkeeper.begin_save(1.0)
	check(goalkeeper.anim_bridge.active==Bridge.Action.SAVE and not goal_skin.get_bone_pose_rotation(reach_arm).is_equal_approx(reach_before),"same-frame high glove reach on keeper skeleton")
	check(finite_bones(shooter) and finite_bones(goalkeeper),"kick and goalkeeper transforms finite")
	m.queue_free()
	await process_frame
	print("ANIMATION_LOCOMOTION %d/%d passed"%[checks-failures,checks])
	quit(failures)
