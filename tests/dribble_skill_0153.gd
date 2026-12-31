extends SceneTree
const Skill=preload("res://scripts/dribble_skill.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("DRIBBLE_SKILL "+label)
func setup(facing:Vector3,stat:int,pace:float=0.0,pressure:bool=false)->void:
	m.reset_match_discipline()
	for p in m.players:
		p.position=Vector3(28 if p.team==0 else -28,0.02,30 if p.team==0 else -30)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.clear_tackle()
		p.anim_bridge.clear()
		p.tackle_cooldown=0.0
		p.header_time=0.0
	m.user.position=Vector3(0,0.02,0)
	m.user.facing=facing
	m.user.rig.rotation.y=atan2(-facing.x,-facing.z)
	m.user.velocity=facing*pace
	m.user.identity["dribble"]=stat
	m.user.stamina=0.85
	m.reset_ball(facing*0.50+Vector3.UP*0.12)
	m.restart=""
	m.ball.freeze=false
	m.ball.linear_velocity=facing*pace
	m.carrier=m.user
	m.last_touch=m.user.team
	m.on_field=true
	m.finished=false
	m.clock=10.0
	m.half=false
	m.period_attack_side=-1
	m.held_by=m.user
	m.held_time=0.0
	m.claim_lock=0.0
	m.cooldown=0.0
	m.touch_delay=0.0
	m.skill_move_cooldown=0.0
	m.feint_cooldown=0.0
	m.feint_time=0.0
	m.previous_manual=Vector3.ZERO
	m.skill_move_last.clear()
	m.queued_action=""
	m.controls.clear_input()
	if pressure:
		var rival=m.players[13]
		rival.position=facing*0.50+Vector3.RIGHT*0.76+Vector3.UP*0.02
		rival.velocity=Vector3.ZERO
		rival.tackle_cooldown=2.0
		rival.stamina=0.0
func set_world_direction(direction:Vector3)->void:
	var right:Vector3=m.controls.camera_pitch_axis(Vector2.RIGHT)
	var down:Vector3=m.controls.camera_pitch_axis(Vector2.DOWN)
	m.controls.axis=Vector2(direction.dot(right),direction.dot(down))
func request(direction:Vector3)->void:
	set_world_direction(direction)
	m.controls.kick_input_axis=m.controls.movement()
	m.controls.capture_kick_axis()
	m.controls.actions.append("ÇALIM")
	m._physics_process(DT)
func real_move(facing:Vector3,direction:Vector3,stat:int,pace:float,pressure:bool=false)->Dictionary:
	setup(facing,stat,pace,pressure)
	await physics_frame
	var attempts:int=m.match_passes[m.user.team]
	var shots:int=m.match_shots[m.user.team]
	var before_stamina:float=m.user.stamina
	var contacts:int=m.user.anim_bridge.contacts
	request(direction)
	check(m.skill_move_last.get("result")=="preparing" and m.user.anim_bridge.active==Bridge.Action.FEINT,"real action queue reaches authored feint")
	check(Vector3(m.skill_move.get("direction",Vector3.ZERO)).dot(direction.normalized())>0.99,"captured world direction is never overridden")
	check(m.user.stamina<before_stamina,"dedicated action consumes actual stamina")
	var contacted:=false
	var position_before:=Vector3.ZERO
	for tick in range(15):
		await physics_frame
		var before:Vector3=m.ball.position
		set_world_direction(direction)
		m._physics_process(DT)
		if m.skill_move_last.get("result") in ["controlled","contested"]:
			check(m.ball.position.is_equal_approx(before),"physical skill never teleports ball")
			check(m.user.anim_bridge.contacts==contacts+1,"one physical authored impact")
			position_before=m.ball.position
			contacted=true
			break
	check(contacted,"physical grounded skill contact occurred")
	var result:Dictionary=m.skill_move_last.duplicate(true)
	if contacted:
		# Observe the actual rigid body after the engine integrates its impulse.
		await physics_frame
		result["measured_velocity"]=m.flat(m.ball.linear_velocity)
		result["measured_displacement"]=m.flat(m.ball.position-position_before)
		check(Vector3(result.measured_velocity).dot(direction)>0.25,"actual ball velocity follows requested direction")
		check(Vector3(result.measured_displacement).dot(direction)>0.001,"actual ball moves in requested direction")
	check(m.match_passes[m.user.team]==attempts and m.match_shots[m.user.team]==shots,"skill never generates pass or shot")
	print("SKILL_CASE ",facing," dir=",direction," stat=",stat," pace=",pace," pressure=",pressure," result=",result," carrier=",m.carrier.jersey_number if is_instance_valid(m.carrier) else -1)
	check(not m.begin_skill_move(direction),"cooldown rejects repeated activation")
	return result

func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	check(Skill.technique(Vector3.RIGHT,Vector3.FORWARD,0.0)=="sole_roll","slow lateral roll")
	check(Skill.technique(Vector3.BACK,Vector3.FORWARD,4.0)=="chop_cut","reverse cut")
	check(Skill.technique(Vector3.RIGHT,Vector3.FORWARD,6.0)=="step_over","high speed stepover")
	check(Skill.technique(Vector3.FORWARD,Vector3.FORWARD,3.0)=="body_feint","forward body feint")
	var left:=await real_move(Vector3.FORWARD,Vector3.LEFT,85,0.0)
	var right:=await real_move(Vector3.BACK,Vector3.RIGHT,85,0.0)
	check(left.get("result")=="controlled" and right.get("result")=="controlled","mirrored ground rolls stay controlled")
	var weak:=await real_move(Vector3.FORWARD,Vector3.RIGHT,25,4.0)
	var strong:=await real_move(Vector3.FORWARD,Vector3.RIGHT,90,4.0)
	check(float(strong.get("quality",0.0))>float(weak.get("quality",1.0)),"strong dribbler has higher real touch quality")
	if weak.has("measured_velocity") and strong.has("measured_velocity"):
		check(Vector3(strong.measured_velocity).dot(Vector3.RIGHT)>Vector3(weak.measured_velocity).dot(Vector3.RIGHT),"higher stat produces stronger intended physical correction")
	var step:=await real_move(Vector3.FORWARD,Vector3(0.8,0,-0.6).normalized(),88,6.4)
	check(step.get("kind")=="step_over" and step.get("result")=="controlled","running stepover actual touch")
	var chop:=await real_move(Vector3.FORWARD,Vector3(0.35,0,0.94).normalized(),90,3.0)
	check(chop.get("kind")=="chop_cut" and chop.get("result")=="controlled","reverse cut actual touch")
	var pressured:=await real_move(Vector3.FORWARD,Vector3.RIGHT,25,0.0,true)
	check(pressured.get("result")=="contested" and m.carrier==null,"actual opponent corridor pressure makes ball loose, not forced rival ownership")
	# The next physics tick is eligible for ordinary possession again.
	m._physics_process(DT)
	check(m.carrier==null or m.flat(m.carrier.position-m.ball.position).length()<=1.15,"contested touch never grants remote ownership")
	setup(Vector3.FORWARD,65)
	m.players[13].position=Vector3(-0.9,0.02,-1.1)
	await physics_frame
	request(Vector3.ZERO)
	check(Vector3(m.skill_move.get("direction",Vector3.ZERO)).x>0.45,"neutral tap escapes away from actual left-side opponent")
	setup(Vector3.FORWARD,60)
	m.carrier=m.players[13]
	check(not m.begin_skill_move(Vector3.RIGHT),"opponent possession cannot trigger")
	m.carrier=m.user
	m.user.stamina=0.05
	check(not m.begin_skill_move(Vector3.RIGHT),"fatigued player cannot trigger")
	m.user.stamina=1.0
	m.restart="Korner"
	check(not m.begin_skill_move(Vector3.RIGHT),"restart cannot trigger skill")
	setup(Vector3.FORWARD,60)
	await physics_frame
	request(Vector3.RIGHT)
	m.queue_user_kick("PAS",Vector3.FORWARD,0.5)
	check(m.skill_move.is_empty() and m.skill_move_last.get("result")=="kick","explicit pass interrupts skill before contact")
	setup(Vector3.FORWARD,60)
	await physics_frame
	request(Vector3.RIGHT)
	m.ball.linear_velocity=Vector3.FORWARD*22.0
	# Move the real ball beyond reachable contact, not the player or a counter.
	for i in range(16):
		await physics_frame
		m.advance_skill_move(DT)
	check(m.skill_move.is_empty() and m.skill_move_last.get("result")=="missed_contact","departing ball misses contact rather than teleporting")
	print("DRIBBLE_SKILL ",checks-failures,"/",checks)
	m.queue_free()
	await process_frame
	quit(failures)
