extends SceneTree
const DT:=1.0/60.0
var checks:=0
var failures:=0
var m
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("MATCH_REALISM_200 "+label)
func reset(at:Vector3)->void:
	m.reset_ball(at)
	m.restart=""
	m.ball.freeze=false
	m.cooldown=0
	m.touch_delay=0
	m.claim_lock=0
	for p in m.players:
		p.position=Vector3(25.0 if p.team==0 else -25.0,0.02,25.0 if p.team==0 else -25.0)
		p.velocity=Vector3.ZERO
func run()->void:
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.on_field=true
	var player:CharacterBody3D=m.user
	var mate:CharacterBody3D=m.players[3]
	var rival:CharacterBody3D=m.players[13]
	reset(Vector3(0,0.12,0))
	mate.position=Vector3(0,0.02,0.65)
	mate.facing=Vector3.FORWARD
	player.position=Vector3(5.0,0.02,-18)
	player.facing=Vector3.FORWARD
	m.carrier=mate
	await physics_frame
	check(m.kick(mate,Vector3(0,0,-22),17.8,0.12,0,"pass",player,false,true),"ordinary physical pass starts")
	await physics_frame
	var initial_gap:float=m.flat(player.position-m.intended_receive_target(player)).length()
	var assist:Vector3=m.reception_direction(Vector3.ZERO)
	print("AUTO_RECEIVE ",initial_gap," ",assist," target=",m.receive_target(player)," ball=",m.ball.position," user=",player.position," side=",m.last_pass_side," window=",m.receive_window)
	check(assist.length()>0.45 and assist.normalized().dot(m.flat(m.intended_receive_target(player)-player.position).normalized())>0.90,"distant recipient gets real jogging direction")
	check(m.reception_direction(Vector3.RIGHT)==Vector3.RIGHT,"manual overrides automatic receiving")
	for i in 30:
		player.drive(m.reception_direction(Vector3.ZERO),false,DT)
		await physics_frame
	check(m.flat(player.position-m.intended_receive_target(player)).length()<initial_gap+0.5,"movement toward live physical pass")
	# A heavy touch outside boot reach stays a live rigid body rather than
	# being attracted back to the carrier's pocket.
	reset(Vector3(0,0.12,-1.6))
	player.position=Vector3(0,0.02,0)
	player.velocity=Vector3.ZERO
	player.facing=Vector3.FORWARD
	m.ball.linear_velocity=Vector3(0,0,-8.0)
	m.carrier=player
	var uncontrolled_speed:Vector3=m.ball.linear_velocity
	m.update_carrier(DT)
	check(m.carrier==null and m.ball.linear_velocity.is_equal_approx(uncontrolled_speed),"fast heavy touch stays free without a pull impulse")
	# Explicit weak foot changes the actual matching delivery profile.
	reset(Vector3(-0.35,0.12,0))
	player.position=Vector3(0,0.02,0.6)
	player.facing=Vector3.FORWARD
	player.identity["dominant_foot"]="right"
	player.identity["weak_foot"]=1
	var weak:float=m.pass_speed_for_actor(player,Vector3(0,0,-20),false,false,10.0)
	check(m.contact_foot(player)==0 and m.weak_contact_factor(player)<0.9,"actual ball side determines weak foot")
	player.identity.weak_foot=5
	var trained:float=m.pass_speed_for_actor(player,Vector3(0,0,-20),false,false,10.0)
	check(trained>weak,"two-footed player retains more real pass power")
	player.identity.erase("weak_foot")
	# Both ends: actual centered shot permits a hold, then a real release.
	for team in [0,1]:
		var side:float=-1.0 if team==0 else 1.0
		var keeper:CharacterBody3D=m.team_keeper(team)
		reset(Vector3(0.10,0.16,-side*50.25))
		keeper.position=Vector3(0.02,0.02,-side*50.5)
		keeper.facing=Vector3(0,0,side)
		keeper.save_time=0.0
		keeper.dive_time=0.0
		m.ball.linear_velocity=Vector3(0,0,-side*15.0)
		m.last_touch=1-team
		m.keeper_step(keeper,side,DT)
		check(m.carrier==keeper and keeper.keeper_hands,"physical close save catches team "+str(team))
		await physics_frame
		for i in 30:
			m.update_carrier(DT)
			await physics_frame
		check(m.carrier==keeper and keeper.keeper_hands and m.ball.position.y>0.45,"caught ball remains physically held, not frozen")
		check(not m.ball.freeze and m.flat(m.ball.position-keeper.position).length()<0.9,"held ball in hand range")
		m.cooldown=0
		check(m.kick(keeper,keeper.position+Vector3(0,0,side*12),11.0,0.0),"actual hand distribution")
		check(m.carrier==null and not keeper.keeper_hands,"release clears hand state")
		await physics_frame
		check(m.ball.linear_velocity.dot(Vector3(0,0,side))>7,"release has physical forward impulse")
	# Advantage should never synthesize an outcome: progress and loss are
	# evaluated against current ball/possession after the recorded foul.
	reset(Vector3(0,0.12,-15))
	player.position=Vector3(0,0.02,-14.5)
	player.velocity=Vector3(0,0,-3.6)
	player.facing=Vector3.FORWARD
	rival.position=Vector3(0.6,0.02,-13.9)
	m.carrier=player
	m.foul(player,rival,"unclassified")
	check(not m.pending_advantage.is_empty() and m.restart=="","eligible real contact allows advantage")
	m.ball.position=Vector3(0,0.12,-20)
	check(not m.advantage_step() and m.pending_advantage.is_empty() and m.restart=="","advantage fulfilled by real forward progress")
	reset(Vector3(0,0.12,-15))
	player.position=Vector3(0,0.02,-14.5)
	player.velocity=Vector3(0,0,-4)
	rival.position=Vector3(0.6,0.02,-13.9)
	m.carrier=player
	m.foul(player,rival,"unclassified")
	m.carrier=rival
	check(m.advantage_step() and m.restart=="Serbest vuruş","lost advantage returns to foul spot")
	check(absf(m.spot.z+14.5)<0.001,"original foul position retained")
	m.queue_free()
	await process_frame
	print("MATCH_REALISM_200 %d/%d passed"%[checks-failures,checks])
	quit(failures)
