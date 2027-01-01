extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Keeper=preload("res://scripts/keeper_balance.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CONTACT_KEEPER_240 ",label)
	else:
		failures+=1
		push_error("CONTACT_KEEPER_240 "+label)

func clear(m:Node3D)->void:
	m.cancel_kick_windup()
	m.controls.clear_input()
	m.controls.clear_actions()
	m.restart=""
	m.finished=false
	m.on_field=true
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-28.0+float(i%11)*5.0,0.02,-32 if i<11 else -41)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.stamina=1.0
		p.save_time=0
		p.dive_time=0
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0

func receive_and_shield(m:Node3D)->void:
	clear(m)
	var p:CharacterBody3D=m.user
	var rival:CharacterBody3D=m.players[13]
	p.position=Vector3.ZERO
	p.facing=Vector3.FORWARD
	p.rig.rotation.y=0
	rival.position=Vector3(0,0.02,1.0)
	m.reset_ball(Vector3(0,0.12,-0.62))
	m.ball.freeze=false
	m.carrier=p
	var point:Vector3=m.ball.position
	p.protect_from(rival,m.ball.position)
	check(p.shield_weight>0.1 and p.shield_axis.dot(p.facing)>0.8,"sheltered grounded ball enables actual protection")
	check(m.ball.position==point,"shield posture does not relocate ball")
	p.protect_from(rival,Vector3(0,0.12,0.62))
	check(p.shield_weight==0.0 and p.shield_axis==Vector3.ZERO,"exposed opponent-side ball cannot be reeled through the body")
	p.protect_from(rival,Vector3(0,0.12,-1.45))
	check(p.shield_weight==0.0 and p.shield_axis==Vector3.ZERO,"unreachable ball does not grant protective posture")
	rival.position=Vector3(1.1,0.02,0.0)
	m.reset_ball(Vector3(0,0.12,-0.62))
	m.ball.freeze=false
	m.intended_receiver=m.players[14]
	m.release_player=rival
	m.last_pass_side=1
	m.last_touch=1
	m.pass_awaited=true
	m.ground_pass_active=true
	m.receive_window=1.0
	m.touch_delay=0.0
	m.controls.mode=2
	m.camera_step(0.0)
	m.controls.axis=Vector2.LEFT
	m.ball.linear_velocity=Vector3(0,0,12)
	point=m.ball.position
	m.update_carrier(DT)
	check(m.carrier==p and m.touch_settle_owner==p,"real intercepted ground pass uses controlled first-touch settlement")
	check(m.ball.position==point,"interception uses one impulse, no snap")
	await physics_frame
	check(m.ball.linear_velocity.x< -0.25,"manual direction away from pressure affects actual intercepted ball")
	check(m.ball.linear_velocity.length()<12.0,"cushion sheds incoming energy")
	m.controls.axis=Vector2.ZERO

func keeper_case(m:Node3D,position:Vector3,v:Vector3)->void:
	clear(m)
	var p:CharacterBody3D=m.user
	p.position=Vector3(0,0.02,48.0)
	p.facing=Vector3.FORWARD
	p.rig.rotation.y=0.0
	p.identity["defense"]=60
	m.reset_ball(position)
	m.ball.freeze=false
	m.ball.linear_velocity=v
	m.last_touch=1
	m.touch_delay=0.0

func closing_case(m:Node3D,moving:bool)->float:
	clear(m)
	# Real custom match keeper route is enabled; no career state or save file.
	m.test_match_config={"keeper_probe":true}
	var attacker:CharacterBody3D=m.players[1]
	var keeper:CharacterBody3D=m.team_keeper(1)
	for p in m.active_roster:
		if p!=attacker and p!=keeper:
			p.position=Vector3(27,0.02,20 if p.team==0 else -18)
	attacker.position=Vector3(3,0.02,-40.0)
	attacker.facing=Vector3.FORWARD
	attacker.rig.rotation.y=0.0
	attacker.velocity=Vector3.FORWARD*4.4 if moving else Vector3.ZERO
	keeper.position=Vector3(0.8,0.02,-51.7)
	keeper.facing=Vector3.BACK
	keeper.velocity=Vector3.ZERO
	keeper.stamina=1.0
	m.reset_ball(Vector3(3,0.12,-40.62))
	m.ball.freeze=false
	m.ball.linear_velocity=attacker.velocity
	m.carrier=attacker
	m.held_by=attacker
	m.held_time=0.9
	var initial:Vector3=keeper.position
	var before:int=m.saves
	check(m.keeper_one_v_one_target(keeper,1.0).is_finite(),"uncovered actual one-on-one closing station")
	for tick in range(36):
		await physics_frame
		attacker.drive(Vector3.FORWARD if moving else Vector3.ZERO,moving,DT)
		m.update_carrier(DT)
		m.keeper_step(keeper,1.0,DT)
	check(m.saves==before and m.carrier==attacker and keeper.position.z>initial.z,"keeper advances under actual movement without phantom save")
	return keeper.position.z-initial.z

func run()->void:
	Career.session={}
	Profile.current=Profile.defaults()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	await receive_and_shield(m)
	m.queue_free()
	await process_frame
	Profile.current=Profile.defaults()
	Profile.current.role="GK"
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	check(m.user.is_keeper,"actual selected goalkeeper match role")
	keeper_case(m,Vector3(0,0.12,45.80),Vector3(0,0,12))
	var before:int=m.saves
	m.controls.actions.append("KURTAR")
	m._physics_work(DT)
	check(m.manual_keeper_save_left>0.0,"real KURTAR action arms bounded contact window")
	check(not m.advance_manual_keeper_save(0.0) and m.saves==before and m.carrier==null,"distant press does not award a save")
	var caught:=false
	for i in range(16):
		await physics_frame
		var at:Vector3=m.ball.position
		if m.advance_manual_keeper_save(DT):
			check(m.ball.position==at,"actual swept save does not teleport ball")
			caught=true
			break
	check(caught and m.saves==before+1 and m.carrier==m.user and m.user.keeper_hands,"real early press reaches one legal low catch")
	check(not m.advance_manual_keeper_save(DT) and m.saves==before+1,"single contact cannot double count")
	keeper_case(m,Vector3(m.Balance.KEEPER_ARM_REACH+m.user.reach_radius+m.Football.RADIUS+0.35,0.12,45.8),Vector3(0,0,12))
	before=m.saves
	check(m.request_manual_keeper_save(0.0),"off-path shot still permits manual attempt")
	for i in range(16):
		await physics_frame
		m.advance_manual_keeper_save(DT)
	check(m.saves==before and m.carrier==null and m.manual_keeper_save_left<=0.0,"miss outside actual body/glove expires without save")
	keeper_case(m,Vector3(0,0.12,47.40),Vector3(0,0,25))
	before=m.saves
	check(m.request_manual_keeper_save(0.0),"hard real nearby shot accepts input")
	check(m.advance_manual_keeper_save(DT) and m.saves==before+1 and m.carrier==null,"hard ball parries instead of automatic catch")
	await physics_frame
	check(m.ball.linear_velocity.length()<25.0 and m.ball.linear_velocity.y<0.5,"physical low parry loses energy and remains low")
	keeper_case(m,Vector3(0,0.12,47.4),Vector3(0,0,12))
	m.pass_awaited=true
	m.last_pass_side=0
	m.last_touch=0
	check(not m.request_manual_keeper_save(0.0),"teammate backpass cannot be manually handled")
	keeper_case(m,Vector3(0,0.12,34.4),Vector3(0,0,12))
	m.user.position.z=35.0
	before=m.saves
	check(m.request_manual_keeper_save(0.0) and not m.advance_manual_keeper_save(DT) and m.saves==before,"manual glove save cannot handle a ball outside the legal penalty area")
	for rating in [35,99]:
		keeper_case(m,Vector3(0,0.12,47.40),Vector3(0,0,21.0))
		m.user.identity["defense"]=rating
		before=m.saves
		check(m.request_manual_keeper_save(0.0) and m.advance_manual_keeper_save(DT) and m.saves==before+1,"actual grounded save with handling rating "+str(rating))
		check((m.carrier==m.user and m.user.keeper_hands)==(rating==99),"same actual contact: low handling parries, high handling secures")
	var weak:=Keeper.save_response(Vector3(0,0.12,47.4),Vector3(0,0,21.0),Vector3(0,0,52.5),-1.0,Vector3(0,0,48),Vector3.ZERO,0.1,true,0.87)
	var strong:=Keeper.save_response(Vector3(0,0.12,47.4),Vector3(0,0,21.0),Vector3(0,0,52.5),-1.0,Vector3(0,0,48),Vector3.ZERO,0.1,true,1.10)
	check(not weak.secured and strong.secured,"same actual contact demand distinguishes weak vs strong handling")
	var stationary:=await closing_case(m,false)
	var charging:=await closing_case(m,true)
	print("KEEPER_CLOSING stationary=",stationary," running=",charging)
	check(charging>stationary+0.05,"actual charging attacker yields faster 1v1 closing than stationary carrier")
	m.queue_free()
	await process_frame
	Profile.current={}
	print("CONTACT_KEEPER_240 ",checks-failures,"/",checks)
	quit(failures)
