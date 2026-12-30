extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Motion=preload("res://scripts/cmu_motion.gd")
const Extra=preload("res://scripts/cmu_motion_extra_data.gd")
const Player=preload("res://scripts/player.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CMU_0149 ",label)
	else:
		failures+=1
		push_error("CMU_0149 "+label)

func arm_pose(p:CharacterBody3D)->Quaternion:
	return p.athlete_skeleton.get_bone_pose_rotation(p.athlete_skeleton.find_bone("upper_R"))

func reset_pose(p:CharacterBody3D)->void:
	p.clear_tackle()
	p.facing=Vector3.FORWARD
	p.rig.rotation.y=0.0
	p.velocity=Vector3.ZERO
	p.dribble_weight=0.0
	p.shield_weight=0.0
	p.signal_time=0.0
	p.prepare_time=0.0
	p.charge_pose=0.0
	p.block_time=0.0
	p.wall_time=0.0
	p.locomotion.direction=Vector2(1,0)
	p.locomotion.turn=0.0
	p.locomotion.brake=0.0
	p.locomotion.last_speed=0.0
	p.mocap_previous_pace=0.0
	p.mocap_brake_elapsed=1.0
	p.mocap_brake_latched=false

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	var p:CharacterBody3D=m.user
	var provenance:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/cmu_motion_extra_source.json"))
	check(Extra.CLIPS.size()==6 and Extra.JOINT_COUNT==11 and provenance.clips.size()==6 and provenance.generated_sha256==FileAccess.get_sha256("res://scripts/cmu_motion_extra_data.gd"),"six additional real retarget windows and exact generated-file provenance")
	check(provenance.license_sha256=="1d5ea28c0f12fcf910cec44889ddb450f5c1c7713f26ad4f707aef99168f98c3" and provenance.mirror_revision=="6fb1a0e673f023f44684fd53aeb695e492aa36d5","pinned source and original license digest")
	var valid:=true
	for clip in Extra.CLIPS:
		var item:Dictionary=provenance.clips[clip]
		valid=valid and item.source_sha256.length()==64 and item.window_start>=0 and item.window_end<item.source_frames and item.window_end>item.window_start
		for segment in Extra.CLIPS[clip]:
			for row in Extra.CLIPS[clip][segment]:
				valid=valid and row.size()==44
				for j in range(0,row.size(),4):
					var q:=Quaternion(row[j],row[j+1],row[j+2],row[j+3])
					valid=valid and q.is_finite() and absf(q.length()-1.0)<0.002
	check(valid,"all sampled rotations finite, normalized and bounded by recorded frames")
	for clip in ["turn_run","careful_run"]:
		var q0:=Motion.sample(clip,"cycle",0,9)
		var q1:=Motion.sample(clip,"cycle",0.5,9)
		var q2:=Motion.sample(clip,"cycle",1,9)
		check(q0.angle_to(q1)>0.10 and q0.angle_to(q2)<0.001,clip+" actual movement retains continuous loop seam")
	var left:=Motion.sample("turn_run","cycle",0.33,4)
	var right:=Motion.sample("turn_run","cycle",0.33,9,true)
	check(right.is_equal_approx(Quaternion(left.x,-left.y,-left.z,left.w)),"real curved-run sample mirrors sides")

	reset_pose(p)
	var initial:Vector3=p.position
	var count:int=p.anim_bridge.contacts
	var before:=arm_pose(p)
	for i in range(15):
		p.animate(DT,4.3,Vector3(2.6,0,-3.4))
	check(p.mocap_clip_id=="turn_run" and p.mocap_extra_frames>0 and p.mocap_weight>0.12 and before.angle_to(arm_pose(p))>0.1,"actual right-turn motion reaches weighted skeleton")
	check(p.position==initial and p.anim_bridge.contacts==count,"turn reference has no physical root or false contact")
	reset_pose(p)
	for i in range(15):
		p.animate(DT,4.3,Vector3(-2.6,0,-3.4))
	check(p.mocap_clip_id=="turn_run" and p.locomotion.turn<0,"actual left turn selects same capture without mirror")
	reset_pose(p)
	p.dribble_weight=1.0
	for i in range(18): p.animate(DT,2.7,Vector3.FORWARD*2.7)
	check(p.mocap_clip_id=="careful_run" and p.mocap_weight>0.25,"controlled movement selects actual careful-running balance")
	check(p.position==initial and p.anim_bridge.contacts==count,"controlled-run reference does not create ball contacts")
	reset_pose(p)
	for i in range(18): p.animate(DT,5.5,Vector3.FORWARD*5.5)
	var braking_frames:=0
	for i in range(16):
		var pace:=5.5-(i+1)*0.29
		p.animate(DT,pace,Vector3.FORWARD*pace)
		if p.mocap_clip_id=="jog_stop": braking_frames+=1
	check(braking_frames>=6 and p.mocap_brake_elapsed<1.0,"actual measured deceleration activates recorded jog-stop motion")
	p.animate(DT,0.0,Vector3.ZERO)
	check(p.mocap_clip_id=="" and p.mocap_weight==0.0 and p.position==initial,"idle ends brake capture without root motion")
	reset_pose(p)
	p.header_lock=0.0
	p.stamina=1.0
	check(p.begin_header(Vector3.FORWARD,p.position+Vector3(0,2.2,-0.5),Vector3.ZERO),"actual header action accepted")
	p.header_time=p.HEADER_DURATION*0.55
	p.jump_height=0.38
	var head_height:float=p.header_height()
	count=p.anim_bridge.contacts
	p.animate(DT,0.0,Vector3.ZERO)
	check(p.mocap_clip_id=="run_leap" and p.mocap_weight>0.25,"actual airborne header uses real running-leap arm reference")
	check(is_equal_approx(p.header_height(),head_height) and p.position==initial and p.anim_bridge.contacts==count and not p.header_resolved,"leap reference preserves physical header height and no premature contact")
	p.clear_tackle()

	# Actual production cross request and physical kick event, retarget layer
	# limited to torso/arms; existing impact IK and ball impulse remain.
	reset_pose(p)
	m.restart=""
	m.reset_ball(Vector3(22,0.12,-32.55))
	m.ball.freeze=false
	p.position=Vector3(22,0.02,-32)
	p.facing=Vector3.FORWARD
	m.carrier=p
	m.cooldown=0.0
	m.touch_delay=0.0
	m.controls.clear_actions()
	m.controls.style="KAVİS"
	m.queue_user_kick("ORTA",Vector3(-1,0,-0.25).normalized(),0.75)
	check(not m.pending_kick.is_empty() and p.anim_bridge.cross,"production cross request uses real pending windup")
	count=p.anim_bridge.contacts
	var frames:int=p.mocap_extra_frames
	var early_phase:=false
	while not m.pending_kick.is_empty():
		if p.anim_bridge.windup_ticks>1:
			p.animate(DT,0.0,Vector3.ZERO)
			early_phase=early_phase or p.mocap_clip_id=="10_05"
		m.advance_kick_windup()
	await physics_frame
	check(m.carrier==null and p.anim_bridge.contacts==count+1 and m.ball.linear_velocity.length()>5.0,"cross retains single real impact and physical velocity")
	for i in range(8): p.animate(DT,0.0,Vector3.ZERO)
	check(p.mocap_extra_frames>frames and (early_phase or p.mocap_clip_id=="10_05"),"fourth real soccer trial now drives cross upper-body reference")
	check(p.position.distance_to(Vector3(22,0.02,-32))<0.04,"cross capture no root translation")
	p.clear_tackle()
	# A low-power real shot reaches the fourth recorded kick as well.
	m.reset_ball(Vector3(0,0.12,-12.55))
	m.ball.freeze=false
	p.position=Vector3(0,0.02,-12)
	m.carrier=p
	m.cooldown=0.0
	m.touch_delay=0.0
	m.controls.style=""
	m.queue_user_kick("ŞUT",Vector3.FORWARD,0.20)
	check(not m.pending_kick.is_empty(),"production low-power shot queues")
	count=p.anim_bridge.contacts
	var fourth:=false
	while not m.pending_kick.is_empty():
		p.animate(DT,0.0,Vector3.ZERO)
		fourth=fourth or p.mocap_clip_id=="10_05"
		m.advance_kick_windup()
	await physics_frame
	for i in range(6):
		p.animate(DT,0.0,Vector3.ZERO)
		fourth=fourth or p.mocap_clip_id=="10_05"
	check(fourth and p.anim_bridge.contacts==count+1 and m.carrier==null,"fourth actual soccer trial drives a real normal shot with single contact")
	p.clear_tackle()

	# High punch: begin_save is the authoritative bridge/contact entry point.
	var k:CharacterBody3D=m.players[10]
	k.clear_tackle()
	k.save_height=1.75
	var k_start:=k.position
	count=k.anim_bridge.contacts
	k.begin_save(0.2,24.0,0.8,false,true,"punch")
	check(k.anim_bridge.contacts==count+1 and k.save_form=="punch" and k.mocap_clip_id=="","capture never overrides instantaneous glove contact")
	before=arm_pose(k)
	var reach_frames:=0
	for i in range(14):
		k.animate(DT,0.0,Vector3.ZERO)
		if k.mocap_clip_id=="high_reach": reach_frames+=1
	check(reach_frames>=4 and before.angle_to(arm_pose(k))>0.12,"post-punch recovery really uses captured overhead reach")
	check(k.anim_bridge.contacts==count+1 and k.position==k_start and not k.keeper_hands,"keeper reference never creates new contact or catch")
	k.clear_tackle()
	k.save_height=0.4
	k.begin_save(0,12.0,0.1,true,true)
	k.animate(DT,0.0,Vector3.ZERO)
	check(k.mocap_clip_id=="" and k.keeper_hands,"secured catch retains authored hand hold")
	k.clear_tackle()
	m.queue_free()
	await process_frame
	print("CMU_MOTION_0149 ",checks-failures,"/",checks," braking_frames=",braking_frames," reach_frames=",reach_frames)
	quit(failures)
