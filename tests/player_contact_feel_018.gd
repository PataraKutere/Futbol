extends SceneTree
const Feel=preload("res://scripts/player_contact_feel.gd")
const FirstTouch=preload("res://scripts/first_touch_balance.gd")
const Skill=preload("res://scripts/dribble_skill.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0

func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CONTACT_FEEL_018 ",label)
	else:
		failures+=1
		push_error("CONTACT_FEEL_018 "+label)

func reset_roster()->void:
	m.reset_match_discipline()
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(23.0 if p.team==0 else -23.0,0.02,16.0+float(i%11)*2.0)
		p.velocity=Vector3.ZERO
		p.facing=Vector3.FORWARD
		p.anim_bridge.clear()
		p.clear_tackle()
		p.stamina=1.0
		p.header_time=0.0
		p.shield_axis=Vector3.ZERO
		p.shield_weight=0.0
		p.tackle_cooldown=3.0
		p.duel_body_contacts.clear()
		p.duel_motion_frame=-1
	m.controls.clear_input()
	m.restart=""
	m.finished=false
	m.on_field=true
	m.flagged.clear()
	m.clock=5.0
	m.half=false
	m.cooldown=0.0
	m.claim_lock=0.0
	m.touch_delay=0.0
	m.experimental_first_touch=false

func setup_receive(mode:int,pressure:bool)->void:
	reset_roster()
	m.user.position=Vector3(0,0.02,0)
	m.user.velocity=Vector3.ZERO
	m.user.facing=Vector3.BACK
	m.user.rig.rotation.y=PI
	m.user.identity["dribble"]=75
	m.reset_ball(Vector3(0,0.12,0.65))
	m.ball.freeze=false
	m.controls.mode=mode
	# Actual production camera mode position, not a forged joystick world axis.
	m.camera_step(0.0)
	var world_axis:Vector3=m.controls.camera_pitch_axis(Vector2.RIGHT)
	if pressure:
		m.players[13].position=world_axis*1.05+Vector3.UP*0.02
	m.controls.axis=Vector2.RIGHT
	m.ball.linear_velocity=Vector3.FORWARD*13.0
	var mate:CharacterBody3D=m.players[1] if m.players[1]!=m.user else m.players[2]
	m.release_player=mate
	m.intended_receiver=m.user
	m.receive_window=1.0
	m.ground_pass_active=true
	m.pass_awaited=true
	m.last_pass_side=m.user.team
	m.last_touch=m.user.team

func real_receive(mode:int,pressure:bool)->Dictionary:
	setup_receive(mode,pressure)
	await physics_frame
	m.controls.axis=Vector2.RIGHT
	# Reset incoming velocity before the same physical receiving step.
	m.ball.linear_velocity=Vector3.FORWARD*13.0
	var before:Vector3=m.ball.position
	var incoming:Vector3=m.flat(m.ball.linear_velocity)
	var heading:Vector3=m.controls.camera_pitch_axis(m.controls.movement())
	var gap:float=m.flat(before-m.user.position).length()
	var pressure_gap:float=m.clearance(m.user.position,m.user.team)
	var quality:=FirstTouch.contact_quality(incoming,m.user.velocity,m.user.facing,gap,pressure_gap,m.user.skill("dribble"))
	var nearest:Vector3=m.nearest_contact_rival(m.user)
	var expected:=Feel.receive_velocity(incoming,m.user.velocity,m.user.facing,heading,quality,m.user.skill("dribble"),m.user.stamina,nearest)
	var completed:int=m.match_pass_completed[m.user.team]
	m.update_carrier(DT)
	check(m.carrier==m.user and m.match_pass_completed[m.user.team]==completed+1,"actual receiving boot counts one pass, camera %d pressure %s"%[mode,pressure])
	check(m.ball.position.is_equal_approx(before) and m.touch_settle_owner==m.user,"contact leaves ball position and starts ordinary settlement")
	await physics_frame
	var measured:Vector3=m.flat(m.ball.linear_velocity)
	check(measured.distance_to(expected)<0.48,"actual impulse agrees with camera-projected expected response %d pressure %s"%[mode,pressure])
	print("TOUCH_CASE mode=",mode," pressure=",pressure," heading=",heading," expected=",expected," actual=",measured)
	return {"measured":measured,"heading":heading}

func setup_dribble(pressure:bool)->void:
	reset_roster()
	m.user.position=Vector3(0,0.02,0)
	m.user.velocity=Vector3.ZERO
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0.0
	m.user.stamina=0.9
	m.user.identity["dribble"]=85
	m.reset_ball(Vector3(0,0.12,-0.82))
	m.ball.freeze=false
	m.carrier=m.user
	m.last_touch=m.user.team
	m.held_by=m.user
	m.held_time=0.0
	m.claim_lock=0.0
	m.skill_move_cooldown=0.0
	if pressure: m.players[13].position=Vector3(1.08,0.02,0.2)

func real_tight_guide(pressure:bool)->float:
	setup_dribble(pressure)
	await physics_frame
	var before:Vector3=m.ball.position
	m.update_carrier(DT)
	check(m.carrier==m.user and m.ball.position.is_equal_approx(before),"tight guide changes only physical impulse pressure=%s"%pressure)
	await physics_frame
	return m.flat(m.ball.linear_velocity).length()

func real_tight_skill(pressure:bool)->float:
	setup_dribble(false)
	m.ball.position=Vector3(0,0.12,-0.48)
	if pressure: m.players[13].position=Vector3(0.75,0.02,-1.35)
	await physics_frame
	check(m.begin_skill_move(Vector3.RIGHT),"actual dribble action starts pressure=%s"%pressure)
	var before:=Vector3.ZERO
	var contacted:=false
	for tick in range(15):
		await physics_frame
		before=m.ball.position
		m.advance_skill_move(DT)
		if m.skill_move_last.get("result")=="controlled":
			contacted=true
			break
	check(contacted and m.carrier==m.user and m.ball.position.is_equal_approx(before),"physical dribble contact, no forced transfer pressure=%s"%pressure)
	await physics_frame
	var speed:float=m.ball.linear_velocity.x
	check(speed>0.2 and m.ball.position.x>before.x,"real dribble touch follows requested direction pressure=%s"%pressure)
	return speed

func setup_duel(user_carries:bool,exposed:bool)->Array:
	reset_roster()
	var rival:CharacterBody3D=m.players[13]
	var victim:CharacterBody3D=m.user if user_carries else rival
	var actor:CharacterBody3D=rival if user_carries else m.user
	victim.position=Vector3(0,0.02,0)
	victim.facing=Vector3.FORWARD
	victim.velocity=Vector3.ZERO
	victim.identity["physical"]=42
	actor.identity["physical"]=85
	actor.identity["speed"]=85
	actor.position=Vector3(-1.22,0.02,0)
	actor.velocity=Vector3.RIGHT*6.5
	actor.facing=Vector3.RIGHT
	m.reset_ball(Vector3(-0.28 if exposed else 0.55,0.12,-0.58))
	m.ball.freeze=false
	m.carrier=victim
	m.last_touch=victim.team
	m.held_by=victim
	m.held_time=1.0
	m.claim_lock=0.0
	return [actor,victim]

func real_duel(user_carries:bool,exposed:bool)->void:
	var pair:=setup_duel(user_carries,exposed)
	var actor:CharacterBody3D=pair[0]
	var victim:CharacterBody3D=pair[1]
	var team:int=victim.team
	check(not m.resolve_controlled_shoulder(),"nearby body is not an actual duel")
	var saw:=false
	var released:=false
	var no_rear_foul:=true
	var before:=Vector3.ZERO
	for i in range(20):
		await physics_frame
		actor.drive(Vector3.RIGHT,true,DT)
		for impact in actor.duel_body_contacts:
			if impact.victim==victim:
				saw=true
		no_rear_foul=no_rear_foul and not m.resolve_actual_rear_impact()
		before=m.ball.position
		if m.resolve_controlled_shoulder():
			released=true
			break
	check(no_rear_foul,"side contact does not call rear foul")
	check(saw,"actual capsule impact detected user carry %s"%user_carries)
	if exposed:
		check(released and m.carrier==null and m.release_player==victim,"exposed ball becomes live loose ball, no ownership granted")
		check(m.ball.position.is_equal_approx(before) and m.last_touch==team and m.restart=="","no teleport, no synthetic last touch, no invented set piece")
		check(not m.resolve_controlled_shoulder(),"processed collision does not double the impulse")
		await physics_frame
		check(m.ball.linear_velocity.x>0.30 and m.ball.position.x>before.x,"actual side contact produces free outward ball motion")
	else:
		check(not released and m.carrier==victim and m.restart=="","sheltered ball survives side contact")

func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var incoming:=Vector3(0,0,-18.0)
	var no_pressure:=Feel.receive_velocity(incoming,Vector3.ZERO,Vector3.BACK,Vector3.ZERO,0.91,1.1,0.9,Vector3.INF)
	check(no_pressure.is_equal_approx(FirstTouch.touch_velocity(incoming,Vector3.ZERO,Vector3.BACK,Vector3.ZERO,0.91)),"clean neutral first touch unchanged")
	var shelter:=Feel.receive_velocity(incoming,Vector3.ZERO,Vector3.BACK,Vector3.ZERO,0.91,1.1,0.9,Vector3.RIGHT)
	check(shelter.x<no_pressure.x,"neutral touch cushions toward shelter from actual rival")
	var toward:=Feel.receive_velocity(incoming,Vector3.ZERO,Vector3.BACK,Vector3.RIGHT,0.91,1.1,0.9,Vector3.RIGHT)
	var away:=Feel.receive_velocity(incoming,Vector3.ZERO,Vector3.BACK,Vector3.LEFT,0.91,1.1,0.9,Vector3.RIGHT)
	check(toward.x>0.1 and away.x< -0.1 and absf(away.x)>toward.x,"manual touch still follows intent but open side has stronger correction")
	var open_dribble:=Feel.tight_dribble(Vector3.FORWARD*0.65,2.0,1.1,0.9,5.0)
	var tight:=Feel.tight_dribble(Vector3.FORWARD*0.65,2.0,1.1,0.9,1.0)
	check(open_dribble.offset==Vector3.FORWARD*0.65 and float(open_dribble.guide)==1.0,"open dribble pocket unchanged")
	check(Vector3(tight.offset).length()<Vector3(open_dribble.offset).length() and float(tight.guide)<1.0,"small pressured pocket with lower guide force, never stronger magnet")
	var open_skill:=Skill.response("sole_roll",Vector3.RIGHT,Vector3.FORWARD,Vector3.ZERO,Vector3.ZERO,1.15,0.9,4.0,2.0)
	var tight_skill:=Skill.response("sole_roll",Vector3.RIGHT,Vector3.FORWARD,Vector3.ZERO,Vector3.ZERO,1.15,0.9,0.90,1.10)
	check(Vector3(tight_skill.velocity).x>0.2 and Vector3(tight_skill.velocity).length()<Vector3(open_skill.velocity).length() and not tight_skill.contested,"tight skill shorter real directional touch, no guaranteed steal")
	var weak:=Feel.shoulder_response(Vector3.LEFT*0.60,Vector3.LEFT,Vector3.RIGHT*3.0,Vector3.ZERO,Vector3.FORWARD,Vector3(-0.6,0,-0.35),Vector3.ZERO,0.7,1.3,0.9)
	check(weak.is_empty(),"strong shield and weaker opponent resist impact")
	for mode in range(4):
		var received:=await real_receive(mode,false)
		if mode==1:
			check(Vector3(received.measured).dot(Vector3.FORWARD)>1.0,"broadcast screen right actually points along pitch")
		else:
			check(Vector3(received.measured).dot(Vector3.RIGHT)>1.0,"follow, shoulder and tactical screen right actually points across pitch")
	var free:=await real_receive(2,false)
	var under:=await real_receive(2,true)
	check(absf(Vector3(under.measured).dot(under.heading))<absf(Vector3(free.measured).dot(free.heading)),"actual camera-driven receipt shortens when opponent occupies selected lane")
	var open_guide:=await real_tight_guide(false)
	var tight_guide:=await real_tight_guide(true)
	print("GUIDE_CASE open=",open_guide," tight=",tight_guide)
	check(tight_guide>0.2 and tight_guide<open_guide,"actual nearby-pressure guide impulse is weaker, not a magnet")
	var open_speed:=await real_tight_skill(false)
	var tight_speed:=await real_tight_skill(true)
	print("SKILL_SPEED_CASE open=",open_speed," tight=",tight_speed)
	check(tight_speed>0.2 and tight_speed<open_speed,"actual skill boot contact stays shorter in tight space")
	for user_carries in [true,false]:
		await real_duel(user_carries,true)
		await real_duel(user_carries,false)
	m.queue_free()
	await process_frame
	print("PLAYER_CONTACT_FEEL_018 ",checks-failures,"/",checks)
	quit(failures)
