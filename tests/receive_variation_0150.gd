extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Pose=preload("res://scripts/receive_pose_profile.gd")
const FirstTouch=preload("res://scripts/first_touch_balance.gd")
const DT:=1.0/60.0
var m
var p
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS RECEIVE_VARIATION ",label)
	else:
		failures+=1
		push_error("RECEIVE_VARIATION "+label)
func snapshot()->Array[Quaternion]:
	var result:Array[Quaternion]=[]
	for j in p.athlete_skeleton.get_bone_count():
		result.append(p.athlete_skeleton.get_bone_pose_rotation(j))
	return result
func difference(a:Array[Quaternion],b:Array[Quaternion])->float:
	var sum:=0.0
	for j in a.size(): sum+=a[j].angle_to(b[j])
	return sum
func toe(index:int)->Vector3:
	var sk:Skeleton3D=p.athlete_skeleton
	sk.force_update_all_bone_transforms()
	return sk.to_global(sk.get_bone_global_pose(p.joint_bones[index*6+2])*Vector3(0,-0.025,-0.14))
func setup(ball_center:Vector3,incoming:Vector3,press:bool=false,ground:bool=true)->void:
	m.cancel_kick_windup()
	m.controls.clear_input()
	m.restart=""
	m.finished=false
	m.on_field=true
	for i in m.players.size():
		var q=m.players[i]
		q.position=Vector3(-29.0+float(i%11)*5.2,0.02,38.0 if i<11 else 47.0)
		q.velocity=Vector3.ZERO
		q.clear_tackle()
	p.position=Vector3.ZERO
	p.facing=Vector3.FORWARD
	p.rig.rotation.y=0.0
	p.stamina=1.0
	p.kick_leg=1
	p.clear_tackle()
	if press: m.players[11].position=Vector3(-0.90,0.02,0.17)
	m.reset_ball(ball_center)
	m.ball.freeze=false
	m.ball.linear_velocity=incoming
	m.intended_receiver=p
	m.release_player=m.players[2] if m.players[2]!=p else m.players[3]
	m.last_pass_side=p.team
	m.pass_awaited=true
	m.ground_pass_active=ground
	m.receive_window=1.0
	m.touch_delay=0.0
	m.cooldown=0.0
	m.claim_lock=0.0
	m.flagged.clear()
	m.last_pass_distance=15.0
func ground_case(center:Vector3,incoming:Vector3,pressure:bool,expected:String)->Array[Quaternion]:
	setup(center,incoming,pressure)
	var start:Vector3=p.position
	var count:int=p.anim_bridge.contacts
	var prior:int=m.match_pass_completed[p.team]
	var gap:float=m.flat(center-p.position).length()
	var pressure_gap:float=m.clearance(p.position,p.team)
	var q:=FirstTouch.contact_quality(incoming,p.velocity,p.facing,gap,pressure_gap,p.skill("dribble"))
	var physical_target:=FirstTouch.touch_velocity(incoming,p.velocity,p.facing,Vector3.ZERO,q)
	m.update_carrier(DT)
	var contact_pose:=snapshot()
	check(m.carrier==p and m.match_pass_completed[p.team]==prior+1 and p.anim_bridge.technique==expected,expected+" selected on real ground contact")
	check(p.anim_bridge.contacts==count+1 and p.anim_bridge.impact_frame==0 and m.ball.position.is_equal_approx(center) and p.position==start,expected+" one synchronized contact, no relocation")
	var surface_gap:=absf(toe(p.receive_leg_override).distance_to(center)-0.11)
	print("GROUND_VISUAL ",expected," surface_gap=",surface_gap," pressure=",pressure_gap)
	check(surface_gap<0.12,expected+" actual skinned boot surface close to ball")
	await physics_frame
	var actual:Vector3=m.flat(m.ball.linear_velocity)
	check(actual.distance_to(physical_target)<0.8,expected+" same physical cushion response, no extra impulse")
	for i in 9: p.animate(DT,0.0,Vector3.ZERO)
	check(difference(contact_pose,snapshot())>0.25 and p.position==start,expected+" distinct absorption/recovery, no physics root motion")
	p.lost_control()
	check(p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION and p.receive_body_bone==-1,expected+" possession loss clears contact state")
	return contact_pose
func body_case(center:Vector3,incoming:Vector3,pressure:bool,expected:String)->Array[Quaternion]:
	setup(center,incoming,pressure,false)
	var start:Vector3=p.position
	var count:int=p.anim_bridge.contacts
	var prior:int=m.match_pass_completed[p.team]
	var old_ball:Vector3=m.ball.position
	check(m.try_aerial_cushion() and p.anim_bridge.technique==expected,expected+" selected from actual descending ball height")
	var impact_pose:=snapshot()
	var point:Vector3=p.receive_surface_world()
	var surface_gap:=absf(point.distance_to(old_ball)-0.11)
	print("BODY_VISUAL ",expected," ball=",old_ball," surface=",point," surface_gap=",surface_gap," pressure=",p.receive_pressure)
	check(point.is_finite() and surface_gap<0.10,expected+" fitted weighted anatomical surface at real contact")
	check(m.carrier==null and m.match_pass_completed[p.team]==prior and p.anim_bridge.contacts==count+1 and p.anim_bridge.impact_frame==0 and m.ball.position==old_ball and p.position==start,expected+" ball remains physically free, one presentation contact")
	check(not m.try_aerial_cushion() and p.anim_bridge.contacts==count+1,expected+" same aerial delivery cannot contact twice")
	await physics_frame
	check(m.ball.linear_velocity.y<0.0 and m.flat(m.ball.linear_velocity).length()<m.flat(incoming).length()*0.4,expected+" existing absorption impulse moves actual rigid ball")
	for i in 12: p.animate(DT,0.0,Vector3.ZERO)
	check(difference(impact_pose,snapshot())>0.4 and p.position==start,expected+" visible timed absorption and settling")
	p.clear_tackle()
	check(p.receive_body_bone==-1 and not p.receive_surface_world().is_finite(),expected+" restart clears anatomical contact")
	return impact_pose
func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	p=m.user
	var poses:Dictionary={}
	poses.instep=await ground_case(Vector3(0,0.12,-0.42),Vector3(0,0,10),false,"instep_cushion")
	poses.inside=await ground_case(Vector3(0.25,0.12,-0.38),Vector3(-6,0,11),false,"inside_cushion")
	poses.outside=await ground_case(Vector3(0.25,0.12,-0.38),Vector3(6,0,11),false,"outside_cushion")
	poses.pressure=await ground_case(Vector3(0.10,0.12,-0.40),Vector3(0,0,19),true,"pressure_cushion")
	poses.turn=await ground_case(Vector3(0.06,0.12,0.22),Vector3(0,0,-8),false,"turn_cushion")
	check(difference(poses.instep,poses.pressure)>0.25 and difference(poses.inside,poses.outside)>0.15 and difference(poses.turn,poses.instep)>0.25,"pressure, lateral and reverse contact change actual 14-bone poses")
	check(Pose.ground_style(Vector3(0,0,-6),Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,0.25),8.0)=="turn_cushion","arrival from behind selects body-opening turn reaction")
	# A genuine descending delivery drives preparation before any contact.
	setup(Vector3(0,1.70,-1.12),Vector3(0,-2,7),false,false)
	var count:int=p.anim_bridge.contacts
	m._physics_process(DT)
	check(p.prepare_kind==3 and p.anim_bridge.contacts==count and m.carrier==null,"live AI/user receiver path prepares chest before actual contact")
	setup(Vector3(0.20,1.18,-0.96),Vector3(0,-2.1,7),false,false)
	p.prepare_receive_pose(m.ball.position,0.70,m.ball.linear_velocity,4.0)
	p.animate(DT,0.0,Vector3.ZERO)
	check(p.prepare_kind==4 and p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION and p.anim_bridge.contacts==count,"descending trajectory previews thigh without invented touch")
	poses.chest=await body_case(Vector3(0,1.30,-0.35),Vector3(0,-2,7),false,"chest_trap")
	poses.thigh=await body_case(Vector3(0.08,0.85,-0.35),Vector3(0,-2,7),false,"thigh_control")
	var pressured_chest:=await body_case(Vector3(0,1.30,-0.35),Vector3(0,-2,7),true,"chest_trap")
	check(difference(poses.chest,poses.thigh)>0.8 and difference(poses.chest,pressured_chest)>0.1,"chest/thigh and pressure bracing produce distinct skeletal poses")
	setup(Vector3(0,1.3,-0.95),Vector3(0,-2,7),false,false)
	count=p.anim_bridge.contacts
	check(not m.try_aerial_cushion() and m.carrier==null and p.anim_bridge.contacts==count,"unreached aerial delivery is never pulled toward a body")
	# Actual queued one-touch pass with a right-side ball and left preferred foot.
	setup(Vector3(0.23,0.12,-0.37),Vector3(0,0,9),false,true)
	p.kick_leg=0
	m.players[3].position=Vector3(0,0.02,-12)
	m.queued_action="PAS"
	m.queued_time=0.25
	m.queued_direction=Vector3.FORWARD
	m.queued_style=""
	count=p.anim_bridge.contacts
	var completed:int=m.match_pass_completed[p.team]
	m.update_carrier(DT)
	check(m.redirect_ready and m.match_pass_completed[p.team]==completed+1 and p.anim_bridge.contacts==count,"queued one-touch credits arrival but does not fake a trap")
	m.try_queued_kick(DT)
	check(m.carrier==null and p.anim_bridge.technique=="one_touch_redirect" and p.anim_bridge.contacts==count+1 and p.redirect_pose_leg==1 and p.kick_leg==0,"real redirect uses nearest right foot without changing dominant foot or duplicating impulse")
	var redirect_pose:=snapshot()
	var redirect_gap:=absf(toe(p.redirect_pose_leg).distance_to(m.ball.position)-0.11)
	print("REDIRECT_VISUAL gap=",redirect_gap)
	check(redirect_gap<0.12,"one-touch actual boot surface aligns at contact")
	await physics_frame
	check(m.ball.linear_velocity.length()>5.0,"single redirected pass produces real ball velocity")
	p.lost_control()
	for i in 5: p.animate(DT,0.0,Vector3.ZERO)
	check(p.redirect_pose_leg==1 and difference(redirect_pose,snapshot())>0.20,"redirect follow-through survives loss of possession")
	p.clear_tackle()
	check(p.redirect_pose_leg==-1 and p.prepare_kind==0,"restart clears redirect and previews")
	m.queue_free()
	await process_frame
	print("RECEIVE_VARIATION_0150 ",checks-failures,"/",checks)
	quit(failures)
