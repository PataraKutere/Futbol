extends SceneTree
## The real match drives all physics. Visual samples are separately stepped
## at 60/120 Hz to prove they cannot alter physical reach, impulse or root.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Pose=preload("res://scripts/receive_pose_profile.gd")
const Gait=preload("res://scripts/player_locomotion.gd")
var m
var checks:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("ARRIVAL_GAIT_220 "+label)
func bones(p)->Array[Quaternion]:
	var result:Array[Quaternion]=[]
	for j in p.athlete_skeleton.get_bone_count(): result.append(p.athlete_skeleton.get_bone_pose_rotation(j))
	return result
func gap(a:Array[Quaternion],b:Array[Quaternion])->float:
	var maximum:=0.0
	for j in a.size(): maximum=maxf(maximum,a[j].angle_to(b[j]))
	return maximum
func reset_player(p)->void:
	p.clear_tackle()
	p.position=Vector3(0,0.02,0)
	p.velocity=Vector3.ZERO
	p.facing=Vector3.FORWARD
	p.rig.rotation.y=0.0
	p.dribble_weight=0.0
	for j in 30: p.animate(1.0/60.0,0.0,Vector3.ZERO)
func stride_case(hz:int)->void:
	var gait:=Gait.new()
	var dt:=1.0/float(hz)
	for i in hz: gait.update(dt,4.0,Vector2.RIGHT,0.0,1.0,Vector3.FORWARD)
	var old:=gait.directional_stride_scale
	gait.update(dt,4.0,Vector2.DOWN,0.0,1.0,Vector3.RIGHT)
	var first_jump:=absf(gait.directional_stride_scale-old)
	var previous:=gait.directional_stride_scale
	var max_jump:=first_jump
	for i in roundi(0.30*hz):
		gait.update(dt,4.0,Vector2.DOWN,0.0,1.0,Vector3.RIGHT)
		max_jump=maxf(max_jump,absf(gait.directional_stride_scale-previous))
		previous=gait.directional_stride_scale
	check(first_jump<0.10 and gait.directional_stride_scale<0.75,"directional step length transfers smoothly "+str(hz))
	check(absf(gait.half_stride*2.0*gait.cadence/gait.stance-4.0)<0.001,"distance still matches actual gait exactly "+str(hz))
	print("STRIDE_TRANSFER ",hz," first_delta=",first_jump," max_delta=",max_jump," baseline_unfiltered=0.26")
func preview_case(hz:int)->void:
	var p=m.user
	reset_player(p)
	var dt:=1.0/float(hz)
	var pos:Vector3=p.position
	var serial:int=p.anim_bridge.contacts
	var target:Vector3=pos+Vector3(0.04,0.11,-2.6)
	var incoming:=Vector3(0,0,16.0)
	var projected:=Pose.preview_ground_point(pos,target,incoming,Vector3.ZERO)
	check(projected.distance_to(pos)<0.60 and target.distance_to(pos)>2.5,"future boot-pocket preview, not distant current ball")
	p.prepare_receive_pose(target,0.65,incoming,4.0)
	var leg:int=p.prepare_leg
	for i in roundi(0.09*hz):
		var jitter:=0.035 if i%2==0 else -0.035
		p.prepare_receive_pose(pos+Vector3(jitter,0.11,-2.6),0.65,incoming,4.0)
		p.animate(dt,0.0,Vector3.ZERO)
		check(p.prepare_leg==leg,"near-centre target jitter retains prepared foot "+str(hz))
	check(p.prepare_visual_weight>0.30,"arriving ball already changes real weighted pose before contact")
	var prior:=bones(p)
	var tail:=0.0
	for i in roundi(0.24*hz):
		p.animate(dt,0.0,Vector3.ZERO)
		var sample:=bones(p)
		tail=maxf(tail,gap(prior,sample))
		prior=sample
	check(p.prepare_kind==0 and p.receive_prepare_blend<=0.001 and tail<0.35,"abandoned arrival pose eases back without a hard snap "+str(hz))
	check(p.position==pos and p.velocity==Vector3.ZERO and p.anim_bridge.contacts==serial,"preview doesn't move physical body or fabricate contact "+str(hz))
	# A different actual action cancels the prior receiving layer.
	p.prepare_receive_pose(target,0.65,incoming,4.0)
	p.animate(dt,0.0,Vector3.ZERO)
	p.prepare_kick_pose(pos+Vector3(0,0.11,-0.55))
	for i in roundi(0.20*hz): p.animate(dt,0.0,Vector3.ZERO)
	check(p.prepare_kind==0 and p.receive_prepare_blend==0.0,"kick preview cannot leave stale receive state "+str(hz))
	p.prepare_receive_pose(target,0.65,incoming,4.0)
	p.animate(dt,0.0,Vector3.ZERO)
	p.begin_tackle(Vector3.FORWARD,false)
	p.animate(dt,0.0,Vector3.ZERO)
	check(p.prepare_kind==0 and p.receive_prepare_blend==0.0,"physical tackle cancels the awaiting preview "+str(hz))
	print("PREVIEW_FADE ",hz," projected_m=",projected.distance_to(pos)," max_bone_delta=",tail)
func ball_load_case(hz:int)->void:
	var p=m.user
	reset_player(p)
	var dt:=1.0/float(hz)
	var pos:Vector3=p.position
	p.dribble_weight=1.0
	p.velocity=Vector3.FORWARD*3.0
	p.visual_dribble_target=pos+Vector3(0.36,0.11,-0.48)
	for i in roundi(hz*0.25): p.animate(dt,3.0,p.velocity)
	var right_load:float=p.visual_dribble_load
	var right_torso:Quaternion=p.athlete_skeleton.get_bone_pose_rotation(p.torso_bone)
	p.visual_dribble_target=pos+Vector3(-0.36,0.11,-0.48)
	for i in roundi(hz*0.25): p.animate(dt,3.0,p.velocity)
	var left_load:float=p.visual_dribble_load
	var left_torso:Quaternion=p.athlete_skeleton.get_bone_pose_rotation(p.torso_bone)
	check(right_load>0.70 and left_load< -0.70 and right_torso.angle_to(left_torso)>0.12,"actual torso counterbalance mirrors ball side "+str(hz))
	check(p.position==pos and p.velocity==Vector3.FORWARD*3,"ball-balanced gait adds no physical speed "+str(hz))
	print("DRIBBLE_LOAD ",hz," right=",right_load," left=",left_load," torso_angle=",right_torso.angle_to(left_torso))
func live_pass()->void:
	var p=m.user
	m.reset_ball(Vector3(0,0.12,0))
	m.restart=""
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.on_field=true
	m.finished=false
	m.controls.clear_input()
	for i in m.players.size():
		var q=m.players[i]
		q.position=Vector3(24.0 if i%2==0 else -24.0,0.02,18.0+float(i%10)*2.2 if q.team==0 else -18.0-float(i%10)*2.2)
		q.velocity=Vector3.ZERO
		q.clear_tackle()
	reset_player(p)
	p.position=Vector3(3.0,0.02,-20.0)
	p.facing=Vector3.BACK
	p.rig.rotation.y=PI
	var origin:Vector3=p.position
	var mate=m.players[3]
	mate.position=Vector3(0,0.02,0.64)
	mate.facing=Vector3.FORWARD
	m.carrier=mate
	await physics_frame
	check(m.kick(mate,Vector3(0,0,-20),m.ground_pass_speed(20),0.0,0.0,"pass",p,false,true),"actual teammate pass impulse")
	await physics_frame
	var samples:=0
	var anticipations:=0
	var support_gap:=0.0
	var far_preview:=false
	var prior:int=p.anim_bridge.contacts
	var received:=false
	m.set_physics_process(true)
	for i in 180:
		await physics_frame
		await process_frame
		if p.prepare_kind in [2,4] and p.prepare_visual_weight>0.02 and p.prepare_leg>=0:
			anticipations+=1
			var support:int=1-p.prepare_leg
			if p.planted[support]:
				samples+=1
				p.athlete_skeleton.force_update_all_bone_transforms()
				support_gap=maxf(support_gap,p.ankle_world(support).distance_to(p.plant_anchor[support]))
			if m.flat(m.ball.position-p.position).length()>1.8 and p.prepare_visual_world.distance_to(p.position)<1.0: far_preview=true
		if m.carrier==p:
			received=true
			break
		if m.carrier!=null and m.carrier!=mate: break
	m.set_physics_process(false)
	print("LIVE_ARRIVAL moved=",p.position.distance_to(origin)," anticipation_samples=",anticipations," support_samples=",samples," support_gap=",support_gap," far_preview=",far_preview," received=",received)
	check(received and p.position.distance_to(origin)>1.0 and p.anim_bridge.contacts==prior+1,"real automatic receiving still physically reaches the pass")
	check(anticipations>1 and far_preview,"real match anticipates the projected ball before current ball is nearby")
	check(samples>0 and support_gap<0.075,"moving receiver retains a real weighted support anchor")
func run()->void:
	Profile.current=Profile.defaults()
	Career.current=Career.fresh()
	var club:Dictionary=Career.academy_clubs()[0]
	Career.current.club=club.id
	Career.session={"kind":"academy","club":club.id,"serial":1}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	for hz in [60,120]:
		stride_case(hz)
		preview_case(hz)
		ball_load_case(hz)
	await live_pass()
	print("ARRIVAL_GAIT_220 ",checks-failures,"/",checks)
	m.queue_free()
	await process_frame
	quit(failures)
