extends SceneTree

const Player=preload("res://scripts/player.gd")
const Locomotion=preload("res://scripts/player_locomotion.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
var p
var m

func _initialize()->void: run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MOTION_POLISH_0180 ",label)
	else:
		failures+=1
		push_error("MOTION_POLISH_0180 "+label)

func finite_skin()->bool:
	var skin:Skeleton3D=p.athlete_skeleton
	skin.force_update_all_bone_transforms()
	for j in skin.get_bone_count():
		if not skin.get_bone_global_pose(j).is_finite(): return false
	return true

func toe(index:int)->Vector3:
	var sk:Skeleton3D=p.athlete_skeleton
	sk.force_update_all_bone_transforms()
	return sk.to_global(sk.get_bone_global_pose(p.joint_bones[index*6+2])*Vector3(0,-0.025,-0.14))

func reset()->void:
	p.clear_tackle()
	p.position=Vector3(0,0.02,0)
	p.velocity=Vector3.ZERO
	p.rig.rotation.y=0.0
	p.facing=Vector3.FORWARD
	p.kick_leg=1
	p.dribble_weight=0
	for j in 24: p.animate(DT,0.0,Vector3.ZERO)

func pivot_case(side:float)->Dictionary:
	reset()
	var peak:=0.0
	var load_side:=0.0
	var max_support_error:=0.0
	var anchors:=0
	var pre_position:Vector3=p.position
	for i in 36:
		await physics_frame
		p.drive(Vector3.FORWARD,true,DT)
	check(p.position.distance_to(pre_position)>1.0 and p.locomotion.pivot_load<0.025,"straight physical running does not invent pivot")
	var forward_pose:Quaternion=p.athlete_skeleton.get_bone_pose_rotation(p.torso_bone)
	for i in 24:
		await physics_frame
		p.drive(Vector3.RIGHT*side,true,DT)
		if p.locomotion.pivot_load>peak:
			peak=p.locomotion.pivot_load
			load_side=p.locomotion.pivot_side
		p.athlete_skeleton.force_update_all_bone_transforms()
		for j in 2:
			if p.planted[j]:
				anchors+=1
				max_support_error=maxf(max_support_error,p.ankle_world(j).distance_to(p.plant_anchor[j]))
	print("PIVOT actual_side=",side," peak=",peak," direction=",load_side," samples=",anchors," max_stance_error=",max_support_error)
	check(peak>0.12 and peak<=1.0 and load_side*side>0.35,"measured physical turning loads correct lateral side")
	check(finite_skin() and p.athlete_skeleton.get_bone_pose_rotation(p.torso_bone).angle_to(forward_pose)>0.05,"weighted torso changes naturally during physical pivot")
	check(anchors>3 and max_support_error<0.085,"turning retains world-anchored ground contact")
	check(p.position.x*side>0.35,"original physical acceleration traverses selected corridor")
	for i in 30: p.animate(DT,0.0,Vector3.ZERO)
	check(p.locomotion.pivot_load<0.025 and p.locomotion.cadence==0.0,"pivot releases while stationary, no moonwalk")
	return {"peak":peak,"side":load_side}

func timed_visual_turn(hz:int)->float:
	var gait:=Locomotion.new()
	var dt:=1.0/float(hz)
	for i in hz: gait.update(dt,5.0,Vector2(1,0),0.0,1.0,Vector3.FORWARD)
	for i in roundi(hz*0.20):
		var heading:=Vector3.FORWARD.rotated(Vector3.UP,-PI*0.5*float(i+1)/roundi(hz*0.20))
		gait.update(dt,5.0,Vector2(1,0),0.0,1.0,heading)
	return gait.pivot_load

func support_case(receive:bool)->void:
	reset()
	var center:Vector3=p.position+Vector3(0.18,0.11,-0.48)
	var serial:int=p.anim_bridge.contacts
	var body:Vector3=p.position
	if receive: p.begin_receive(Vector3(0,0,16),0.8,"pressure_cushion",center,0.65)
	else: p.begin_kick(0.65,0.54,"shot","PLASE",false,center)
	var foot:int=p.receive_leg_override if receive else p.kick_leg
	var label:="receive" if receive else "kick"
	var impact_gap:=absf(toe(foot).distance_to(center)-0.11)
	check(impact_gap<0.12 and p.anim_bridge.impact_frame==0 and p.anim_bridge.contacts==serial+1,label+" weighted contact reaches real ball surface without duplicate event")
	check(p.contact_support_leg==1-foot and p.contact_support_world.is_finite(),label+" captures opposing grounded support boot")
	var anchor:Vector3=p.contact_support_world
	var drift:=0.0
	var samples:=0
	for i in 3:
		p.animate(DT,0.0,Vector3.ZERO)
		if p.contact_support_leg>=0:
			p.athlete_skeleton.force_update_all_bone_transforms()
			drift=maxf(drift,p.ankle_world(1-foot).distance_to(anchor))
			samples+=1
	print("CONTACT_SUPPORT ",label," impact_gap=",impact_gap," drift=",drift," samples=",samples)
	check(samples>=2 and drift<0.075,label+" follow-through support boot remains grounded")
	check(p.position==body and p.velocity==Vector3.ZERO and p.anim_bridge.contacts==serial+1,label+" support correction never moves body or creates physical contact")
	for i in 20: p.animate(DT,0.0,Vector3.ZERO)
	check(p.contact_support_leg<0 and p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION and finite_skin(),label+" smoothly releases anchor and returns to locomotion")

func moving_support()->void:
	reset()
	var center:Vector3=p.position+Vector3(0.18,0.11,-0.48)
	p.velocity=Vector3.FORWARD*0.9
	p.begin_receive(Vector3(0,0,16),0.8,"inside_cushion",center,1.1)
	var origin:Vector3=p.position
	var anchor:Vector3=p.contact_support_world
	var samples:=0
	var max_error:=0.0
	for i in 3:
		await physics_frame
		p.drive(Vector3.FORWARD*0.18,false,DT)
		if p.contact_support_leg>=0:
			p.athlete_skeleton.force_update_all_bone_transforms()
			max_error=maxf(max_error,p.ankle_world(p.contact_support_leg).distance_to(anchor))
			samples+=1
	print("MOVING_SUPPORT displacement=",p.position.distance_to(origin)," samples=",samples," error=",max_error)
	check(p.position.distance_to(origin)>0.015 and samples>=2 and max_error<0.075,"real moving receive support stays planted while physical body travels")

func technique_twist(style:String)->float:
	reset()
	var center:Vector3=p.position+Vector3(0.18,0.11,-0.48)
	p.begin_kick(0.75,0.54,"shot",style,false,center)
	for i in 6: p.animate(DT,0.0,Vector3.ZERO)
	return p.athlete_skeleton.get_bone_pose_rotation(p.torso_bone).get_euler().y

func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	p=m.user
	for other in m.players:
		if other!=p: other.position=Vector3(27.0+float(other.team)*2.0,0.02,35.0)
	var right:=await pivot_case(1.0)
	var left:=await pivot_case(-1.0)
	check(absf(float(right.peak)-float(left.peak))<0.14 and float(right.side)*float(left.side)<0.0,"left and right body counterbalances are mirrored")
	var v60:=timed_visual_turn(60)
	var v120:=timed_visual_turn(120)
	check(v60>0.5 and absf(v60-v120)<0.04,"60 and 120 Hz visual turn loads match by elapsed time")
	await support_case(true)
	await support_case(false)
	await moving_support()
	var inside:=technique_twist("PLASE")
	var outside:=technique_twist("DIŞ")
	print("KICK_TWIST inside=",inside," outside=",outside)
	check(inside>0.025 and outside< -0.025,"inside and outside foot strikes visibly counterrotate torso in opposite directions")
	reset()
	var center:Vector3=p.position+Vector3(0.18,0.11,-0.48)
	p.begin_receive(Vector3(0,0,16),0.8,"pressure_cushion",center,0.65)
	p.lost_control()
	check(p.contact_support_leg<0 and p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION and p.pose_blend_time>0,"possession loss cancels plant immediately and blends secondary pose")
	p.clear_tackle()
	check(p.contact_support_leg<0 and p.pose_blend_time==0 and p.locomotion.pivot_load==0.0,"whistle clears new visual overlays immediately")
	p.begin_kick(0.65,0.54,"shot","PLASE",false,center)
	p.blocked_kick()
	check(p.contact_support_leg<0 and p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION and p.pose_blend_time>0,"block cancels contact plant and softens arm transition")
	m.queue_free()
	await process_frame
	print("MOTION_POLISH_0180 ",checks-failures,"/",checks)
	quit(failures)
