extends SceneTree
## Actual skinned rig samples; no physics outcomes substituted by pose metrics.
const DT:=1.0/60.0
var checks:=0
var failures:=0
var m
var p
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("MOTION_CONTINUITY "+label)
func bones(actor)->Array[Quaternion]:
	var sk:Skeleton3D=actor.athlete_skeleton
	sk.force_update_all_bone_transforms()
	var rotations:Array[Quaternion]=[]
	for j in sk.get_bone_count():
		rotations.append(sk.get_bone_pose_rotation(j))
	return rotations
func gap(a:Array[Quaternion],b:Array[Quaternion])->float:
	var result:=0.0
	for j in a.size(): result=maxf(result,a[j].angle_to(b[j]))
	return result
func reset(actor)->void:
	actor.clear_tackle()
	actor.position=Vector3(0,0.02,0)
	actor.velocity=Vector3.ZERO
	actor.rig.rotation.y=0
	actor.facing=Vector3.FORWARD
	actor.kick_leg=1
	for i in 30: actor.animate(DT,0.0,Vector3.ZERO)
func keeper_case(actor, hz:int, high:bool, held:bool, side:float)->void:
	reset(actor)
	actor.save_height=2.15 if high else 0.25
	var contacts:int=actor.anim_bridge.contacts
	var origin:Vector3=actor.position
	actor.begin_save(side,22.0,2.5,held,true,"corner" if high else "")
	var impact:=bones(actor)
	var last:=impact
	var peak:=0.0
	var end_jump:=0.0
	var end_pos:=0.0
	var tail:=0.0
	for j in range(roundi(hz*0.48)):
		var y:float=actor.rig.position.y
		actor.animate(1.0/hz,0.0,Vector3.ZERO)
		var next:=bones(actor)
		var t:=float(j+1)/hz
		peak=maxf(peak,gap(impact,next))
		if t>=0.32:
			end_jump=maxf(end_jump,gap(last,next))
			end_pos=maxf(end_pos,absf(y-actor.rig.position.y))
		last=next
		if t>0.4: tail=maxf(tail,absf(actor.rig.rotation.z))
	print("KEEPER_MOTION hz=",hz," high=",high," held=",held," side=",side," peak=",peak," end_bone_rad=",end_jump," end_height_m=",end_pos," tail_lean=",tail)
	check(peak>0.4 and end_jump<0.45 and end_pos<0.07,"save contact then smooth recovery")
	check(actor.anim_bridge.active==actor.AnimBridge.Action.LOCOMOTION and tail<0.005,"keeper completes landing and returns")
	check(actor.anim_bridge.contacts==contacts+1 and actor.position==origin and actor.velocity==Vector3.ZERO and actor.keeper_hands==held,"visual result does not manufacture contact or motion")
func receive_case(hz:int)->void:
	reset(p)
	var contacts:int=p.anim_bridge.contacts
	var ball:Vector3=p.position+Vector3(0.18,0.11,-0.48)
	p.begin_receive(Vector3(0,0,16),0.8,"pressure_cushion",ball,0.65)
	var origin:Vector3=p.position
	var load:=0.0
	for j in roundi(hz*0.32):
		p.animate(1.0/hz,0.0,Vector3.ZERO)
		load=maxf(load,absf(p.upper_balance.z))
	print("RECEIVE_LOAD hz=",hz," roll=",load)
	check(load>0.025 and p.position==origin and p.anim_bridge.contacts==contacts+1,"receiving boot absorbs with grounded support body language")
	check(p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION and p.contact_support_leg<0,"receive does not become stuck")
func directional_case(hz:int)->void:
	reset(p)
	var dt:=1.0/float(hz)
	for i in roundi(float(hz)/2.0): p.animate(dt,4.0,Vector3.FORWARD*4.0)
	var forward_arms:float=absf(p.arms[0].rotation.z)
	for i in roundi(float(hz)/2.0): p.animate(dt,4.0,Vector3.RIGHT*4.0)
	var shuffle:float=p.locomotion.side_shuffle
	var shuffle_arms:float=absf(p.arms[0].rotation.z)
	for i in roundi(float(hz)/2.0): p.animate(dt,4.0,Vector3.BACK*4.0)
	print("DIRECTIONAL_GAIT hz=",hz," shuffle=",shuffle," spread=",shuffle_arms," forward_spread=",forward_arms," backpedal=",p.locomotion.backpedal)
	check(shuffle>0.9 and shuffle_arms>forward_arms+0.08 and p.locomotion.backpedal>0.9,"actual lateral travel and backpedal read differently from forward gait")
	# At constant speed a reversal cannot collapse the visual stride axis.
	for i in roundi(float(hz)/4.0):
		p.animate(dt,4.0,Vector3.FORWARD*4.0)
		check(absf(p.locomotion.direction.length()-1.0)<0.001,"unit gait axis through full reversal")
	for i in roundi(float(hz)/2.0): p.animate(dt,0.0,Vector3.ZERO)
	check(absf(p.locomotion.side_shuffle)<0.01 and p.locomotion.backpedal<0.01,"directional pose returns to standing")
func windup_case()->void:
	reset(p)
	var contacts:int=p.anim_bridge.contacts
	var origin:Vector3=p.position
	check(p.begin_kick_windup(0.85,"shot","SERT",false,7),"windup begins")
	var max_twist:=0.0
	for i in 6:
		check(not p.anim_bridge.advance_windup(),"no early release")
		p.animate(DT,0.0,Vector3.ZERO)
		max_twist=maxf(max_twist,absf(p.upper_balance.y))
	check(max_twist>0.05 and p.anim_bridge.contacts==contacts,"visible shoulder loading during windup without premature impact")
	check(p.anim_bridge.advance_windup(),"final physics tick permits release")
	p.begin_kick(0.85,0.54,"shot","SERT",false,p.position+Vector3(0.18,0.11,-0.48))
	check(p.anim_bridge.contacts==contacts+1 and p.position==origin,"exactly one authoritative kick contact")
	p.blocked_kick()
	check(p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION,"block cancels strike without animation lock")
func run()->void:
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	p=m.user
	var keeper=m.team_keeper(0)
	for hz in [60,120]:
		for held in [false,true]:
			keeper_case(keeper,hz,held,held,-1.0)
		keeper_case(m.team_keeper(1),hz,true,false,1.0)
		receive_case(hz)
		directional_case(hz)
	windup_case()
	m.queue_free()
	await process_frame
	print("MOTION_CONTINUITY ",checks-failures,"/",checks)
	quit(failures)
