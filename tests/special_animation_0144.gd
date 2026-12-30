extends SceneTree
const Player=preload("res://scripts/player.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
const DT:=1.0/60.0
var total:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	total+=1
	if ok: print("PASS SPECIAL_ANIMATION ",label)
	else:
		failed+=1
		push_error("FAIL SPECIAL_ANIMATION "+label)
func snapshot(p:CharacterBody3D)->Array[Quaternion]:
	var result:Array[Quaternion]=[]
	for j in p.athlete_skeleton.get_bone_count():
		result.append(p.athlete_skeleton.get_bone_pose_rotation(j))
	return result
func difference(a:Array[Quaternion],b:Array[Quaternion])->float:
	var result:=0.0
	for j in a.size(): result+=a[j].angle_to(b[j])
	return result
func run()->void:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	p.facing=Vector3.FORWARD
	var poses:Dictionary={}
	var original:Vector3=p.position
	for item in [["body_feint",4.0,Vector3.RIGHT],["step_over",6.0,Vector3.RIGHT],["chop_cut",4.0,Vector3.BACK],["sole_roll",1.0,Vector3.RIGHT]]:
		p.clear_tackle()
		p.velocity=Vector3.FORWARD*item[1]
		p.begin_feint(item[2])
		check(p.anim_bridge.technique==item[0],item[0]+" chosen from real speed and direction")
		p.animate(DT,item[1])
		var start:=snapshot(p)
		for j in 6: p.animate(DT,item[1])
		var mid:=snapshot(p)
		check(difference(start,mid)>0.3,item[0]+" phased skeletal movement")
		poses[item[0]]=mid
		p.lost_control()
		check(p.anim_bridge.active==Bridge.Action.LOCOMOTION,item[0]+" possession cancellation")
	for a in poses:
		for b in poses:
			if a<b: check(difference(poses[a],poses[b])>0.35,a+" differs from "+b)
	check(p.position==original,"no authored root motion on physical body")
	for style in ["chest_trap","thigh_control","instep_cushion"]:
		p.clear_tackle()
		var contact:Vector3=p.position+Vector3(0.2,1.2 if style=="chest_trap" else (0.8 if style=="thigh_control" else 0.11),-0.35)
		var count:int=p.anim_bridge.contacts
		p.begin_receive(Vector3.BACK*12,0.8,style,contact)
		check(p.anim_bridge.contacts==count+1 and p.receive_leg_override==1,style+" single contact uses actual side")
		var impact:=snapshot(p)
		for i in 7: p.animate(DT,1.5)
		check(difference(impact,snapshot(p))>0.25,style+" distinct absorption phase")
		p.clear_tackle()
		check(p.anim_bridge.active==Bridge.Action.LOCOMOTION and p.impact_leg==-1,style+" whistle cancels")
	var k0=Player.new()
	var k1=Player.new()
	root.add_child(k0)
	root.add_child(k1)
	k0.setup(0,Vector3(5,0,0),true)
	k1.setup(1,Vector3(-5,0,0),true)
	k0.rig.rotation.y=0
	k1.rig.rotation.y=PI
	for k in [k0,k1]:
		k.clear_tackle()
		k.glove_side=1.0
		k.dive_time=0.18
		k.save_height=1.45
		k.animate(DT,0.0)
		var lead:=1 if k.team==0 else 0
		check(absf(k.arms[lead].rotation.z)>absf(k.arms[1-lead].rotation.z)+0.25,"pre-contact reach mirrors team "+str(k.team))
		k.begin_save(1.0,17.0,2.0,false,true)
		check(k.rig.global_position.x>k.position.x+0.15,"world-space dive goes toward same ball side team "+str(k.team))
		var at_contact:=snapshot(k)
		for i in 9: k.animate(DT,0.0)
		check(difference(at_contact,snapshot(k))>0.3,"landing and arm recoil team "+str(k.team))
		k.clear_tackle()
		check(absf(k.rig.position.x)<0.001 and absf(k.rig.rotation.z)<0.001,"restart clears lateral pose team "+str(k.team))
		k.save_height=0.2
		k.begin_save(0,12,0.1,true,true)
		for i in 30: k.animate(DT,0.0)
		check(k.keeper_hands and k.elbows[0].rotation.x>1.0 and k.elbows[1].rotation.x>1.0,"secured ball hold persists after save team "+str(k.team))
		k.lost_control()
		k.animate(DT,0)
		check(not k.keeper_hands and k.elbows[0].rotation.x<1.0,"hold clears after release team "+str(k.team))
		var contacts:int=k.anim_bridge.contacts
		k.begin_save(-1,20,2.5,false,false)
		check(k.anim_bridge.contacts==contacts and not k.keeper_hands,"miss is visual only team "+str(k.team))
	check(k0.position==Vector3(5,0,0) and k1.position==Vector3(-5,0,0),"keeper animation never translates physics body")
	p.queue_free()
	k0.queue_free()
	k1.queue_free()
	await process_frame
	print("SPECIAL_ANIMATION_0144 ",total-failed,"/",total)
	quit(1 if failed else 0)
