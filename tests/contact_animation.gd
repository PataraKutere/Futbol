extends SceneTree
const Player=preload("res://scripts/player.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CONTACT_ANIMATION ",label)
	else:
		failures+=1
		push_error("FAIL CONTACT_ANIMATION "+label)
func bone_toe(p,index:int)->Vector3:
	var sk:Skeleton3D=p.athlete_skeleton
	sk.force_update_all_bone_transforms()
	return sk.to_global(sk.get_bone_global_pose(p.joint_bones[index*6+2])*Vector3(0,-0.025,-0.14))
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var p=m.user
	p.position=Vector3(0,0.02,0)
	p.velocity=Vector3.ZERO
	p.rig.rotation.y=0.0
	p.facing=Vector3.FORWARD
	p.clear_tackle()
	var samples:=0
	var max_error:=0.0
	var sum_error:=0.0
	for i in range(100):
		await physics_frame
		p.drive(Vector3.FORWARD,false,1.0/60)
		p.athlete_skeleton.force_update_all_bone_transforms()
		for j in range(2):
			if p.planted[j]:
				var error:float=p.ankle_world(j).distance_to(p.plant_anchor[j])
				max_error=maxf(max_error,error)
				sum_error+=error
				samples+=1
	print("STANCE samples=",samples," mean=",sum_error/maxi(1,samples)," max=",max_error)
	check(samples>35 and max_error<0.065,"real moving athlete world-locked stance within 6.5cm")
	var before:Vector3=p.position
	p.clear_tackle()
	p.prepare_kick_pose(p.position+p.facing*0.55+Vector3.UP*0.11)
	p.animate(0.05,0.0)
	check(p.prepare_kind==1 and p.knees[p.kick_leg].rotation.x< -0.2,"pre-contact anticipation bends striking knee")
	check(p.position==before and p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION,"preparation changes no physics or action state")
	var ball_center:Vector3=p.position+p.facing*0.55+Vector3.UP*0.11
	var contacts:int=p.anim_bridge.contacts
	p.begin_kick(0.8,0.55,"pass","",false,ball_center)
	var toe:=bone_toe(p,p.kick_leg)
	var gap:=absf(toe.distance_to(ball_center)-0.11)
	print("KICK toe=",toe," ball=",ball_center," surface gap=",gap," estimated=",p.impact_foot)
	check(gap<0.10,"actual weighted striking boot contacts near ball surface")
	check(p.anim_bridge.contacts==contacts+1 and p.anim_bridge.impact_frame==0 and p.prepare_time==0.0,"single actual impact and preparation clears")
	p.animate(0.08,0.0)
	check(p.kick_time>0 and p.pose_blend_time>0,"follow-through remains active while secondary pose blends")
	p.clear_tackle()
	var side:Vector3=p.facing.cross(Vector3.UP)
	ball_center=p.position+side*0.25+p.facing*0.35+Vector3.UP*0.11
	p.prepare_receive_pose(ball_center)
	p.animate(1.0/60.0,0.0)
	check(p.receive_prepare_blend>0.0 and p.receive_prepare_blend<0.15,"receiving pose starts with a bounded transition")
	p.prepare_receive_pose(ball_center)
	p.animate(1.0/60.0,0.0)
	check(p.receive_prepare_blend>0.10 and p.receive_prepare_blend<=0.20,"repeated approach updates blend rather than snapping")
	p.begin_receive(-p.facing*14,0.8,"instep_cushion",ball_center)
	var leg:int=p.receive_leg_override
	toe=bone_toe(p,leg)
	gap=absf(toe.distance_to(ball_center)-0.11)
	print("RECEIVE leg=",leg," surface gap=",gap)
	check(leg>=0 and gap<0.12,"side-specific receiving boot meets physical ball surface")
	p.lost_control()
	check(p.prepare_time==0 and p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION,"turnover clears receive and preview")
	p.prepare_kick_pose(ball_center)
	p.clear_tackle()
	check(p.prepare_time==0 and not p.planted[0] and not p.planted[1] and p.pose_blend_time==0,"whistle cancels all visual anchors and previews")
	m.queue_free()
	await process_frame
	print("CONTACT_ANIMATION: %d/%d" % [checks-failures,checks])
	quit(1 if failures else 0)
