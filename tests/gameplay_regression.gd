extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Landing=preload("res://scripts/landing_indicator.gd")
var failures:=0
var checks:=0

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool,label:String) -> void:
	checks+=1
	if ok: print("PASS REGRESSION ",label)
	else:
		failures+=1
		push_error("FAIL REGRESSION "+label)

func ticks(n:int) -> void:
	for i in range(n):
		await physics_frame

func isolate(m) -> void:
	for i in range(m.players.size()):
		var p=m.players[i]
		p.position=Vector3((24.0 if i%2==0 else -24.0),0.02,22.0+i)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.ball.freeze=false
	m.carrier=null
	m.cooldown=0
	m.touch_delay=0

func deliver(m,p,q) -> bool:
	m.cooldown=0
	m.touch_delay=0
	m.carrier=p
	m.ball.position=p.position+Vector3(0,0.10,-0.65)
	m.ball.linear_velocity=Vector3.ZERO
	if not m.kick(p,q.position,m.pass_speed(m.flat(q.position-m.ball.position).length()),0.12,0.0,"pass",q):
		return false
	for i in range(180):
		await physics_frame
		m.cooldown=maxf(0.0,m.cooldown-1.0/60.0)
		m.update_carrier(1.0/60.0)
		if m.carrier!=null:
			return m.carrier==q
	return false

func run() -> void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await ticks(3)
	m.set_physics_process(false)
	m.stop_play("Santra",0,Vector3.ZERO)
	check(m.restart=="Santra" and m.ball.freeze and m.taker.team==0,"kickoff frozen and correct team")
	var before:int=m.match_passes[0]
	m.resume_play(6.0)
	if m.taker==m.user:
		check(m.restart=="Santra" and m.ball.freeze and m.match_passes[0]==before,"user kickoff requires input")
		m.controls.actions.append("PAS")
		m.resume_play(0.016)
	check(m.restart=="" and not m.ball.freeze and m.match_passes[0]==before+1,"kickoff uses actual pass")
	isolate(m)
	var a=m.players[0]
	var b=m.players[1]
	var c=m.players[2]
	a.position=Vector3(0,0.02,6)
	b.position=Vector3(0,0.02,-6)
	c.position=Vector3(0,0.02,-18)
	# This is a legal passing chain: keep two defenders beyond the
	# receivers (well wide of the route), not all in their opponent's half.
	m.players[11].position=Vector3(24,0.02,-25)
	m.players[21].position=Vector3(-24,0.02,-49)
	var received:int=m.match_pass_completed[0]
	check(await deliver(m,a,b),"first actual 12m pass received")
	check(await deliver(m,b,c),"second actual 12m pass received")
	check(m.match_pass_completed[0]==received+2,"two real receptions counted once")
	isolate(m)
	var keeper=m.players[21]
	keeper.position=Vector3(0,0.02,-50.5)
	keeper.save_time=0.0
	m.reset_ball(Vector3(0,1.2,-44.5))
	m.ball.strike(Vector3.FORWARD,23,4.85)
	var saves:int=m.saves
	for i in range(24):
		await physics_frame
		m.keeper_step(keeper,1.0,1.0/60.0)
		if m.saves>saves: break
	check(m.saves==saves+1,"penalty-area shot physically saved")
	isolate(m)
	var enemy=m.players[11]
	var user=m.user
	user.position=Vector3(0,0.02,0)
	enemy.position=Vector3(0,0.02,-1.25)
	enemy.facing=Vector3.BACK
	m.reset_ball(Vector3(0,0.12,-0.65))
	m.carrier=enemy
	var return_ball:=Vector3(0,0.15,-6.2)
	var deflected:Vector3=m.safer_rebound(return_ball,Vector3.FORWARD,user.team)
	check(absf(deflected.x)>1 and is_equal_approx(deflected.length(),return_ball.length()) and deflected.y==return_ball.y,"avoid attacker without adding energy")
	check(m.safer_rebound(Vector3.RIGHT*7,Vector3.RIGHT,user.team)==Vector3.RIGHT*7,"open rebound unmodified")
	check(m.claim_lock>0.25,"new possession lock")
	var before_stand:int=user.anim_bridge.contacts
	check(m.begin_user_tackle(false,Vector3.FORWARD) and m.carrier==user and user.anim_bridge.contacts==before_stand+1,"standing tackle wins cleanly once")
	user.clear_tackle()
	m.carrier=enemy
	var before_slide:int=user.anim_bridge.contacts
	check(m.begin_user_tackle(true,Vector3.FORWARD) and m.resolve_user_tackle(true,Vector3.FORWARD),"clean slide reaches ball first")
	check(m.carrier==null and m.last_touch==user.team and user.slide_resolved and m.touch_delay>0.2,"clean slide clears possession with touch delay")
	check(user.anim_bridge.contacts==before_slide+1 and user.anim_bridge.impact_frame>=0,"slide registers physical contact once")
	check(not m.resolve_user_tackle(true,Vector3.FORWARD) and user.anim_bridge.contacts==before_slide+1,"no repeat slide contact")
	user.clear_tackle()
	user.stamina=1.0
	user.position=Vector3(0,0.02,0)
	enemy.position=Vector3(0,0.02,-0.60)
	enemy.facing=Vector3.FORWARD
	m.reset_ball(Vector3(0,0.12,-1.8))
	m.carrier=enemy
	m.begin_user_tackle(true,Vector3.FORWARD)
	m.resolve_user_tackle(true,Vector3.FORWARD)
	check(m.restart=="Serbest vuruş" and m.ball.freeze and m.carrier==null,"rear body contact creates foul and possession stoppage")
	isolate(m)
	user.position=Vector3.ZERO
	user.stamina=1
	enemy.position=Vector3.FORWARD*0.65
	m.reset_ball(Vector3.FORWARD*0.4+Vector3.UP*0.12)
	m.carrier=enemy
	m.begin_user_tackle(true,Vector3.FORWARD)
	m.cooldown=0
	check(m.kick(enemy,Vector3.FORWARD*12,16,0.12,0.0,"pass"),"pass released during slide")
	await ticks(8)
	check(m.ball.position.z< -1.2 and m.carrier==null,"ball beyond tackle reach")
	user.velocity=Vector3.FORWARD*5
	check(m.resolve_user_tackle(true,Vector3.FORWARD) and m.restart=="Serbest vuruş","late slide after release reaches referee")
	isolate(m)
	m.reset_ball(Vector3(0,0.12,0))
	m.ball.strike(Vector3.FORWARD,15.0,5.5,2.0)
	await ticks(2)
	var forecast:=Landing.predict(m.ball.position,m.ball.linear_velocity,m.ball.spin)
	var point:Vector3=forecast.point
	check(forecast.seconds>0.6 and point.z< -8.0,"air forecast has physical flight duration")
	m.landing_indicator.update_ball(m.ball,0.1)
	var start_radius:float=m.landing_indicator.scale.x
	var contact:=Vector3.ZERO
	for i in range(180):
		await physics_frame
		m.landing_indicator.update_ball(m.ball,1.0/60.0)
		if m.ball.position.y<0.18 and m.ball.linear_velocity.y<0:
			contact=m.ball.position
			break
	check(contact!=Vector3.ZERO and m.flat(point).distance_to(m.flat(contact))<1.4,"forecast within 1.4m of physical landing")
	m.landing_indicator.forecast_time=0.20
	m.landing_indicator.sample_delay=0.09
	m.ball.position.y=1.0
	m.landing_indicator.update_ball(m.ball,0.01)
	check(m.landing_indicator.scale.x<start_radius,"landing ring contracts as contact approaches")
	isolate(m)
	user.position=Vector3(0,0.02,-35)
	user.facing=Vector3.FORWARD
	user.header_lock=0.0
	user.stamina=1.0
	m.reset_ball(Vector3(0,2.5,-35.12))
	m.ball.linear_velocity=Vector3(0,-2,0)
	# Reproduce a preceding kick whose normal cooldown elapsed during flight.
	m.cooldown=0.0
	check(m.can_request_header(user) and user.begin_header(Vector3.FORWARD),"airborne ball starts jump action")
	check(not m.resolve_header(user),"too-early high ball cannot be headed")
	user.drive(Vector3.ZERO,false,0.29)
	check(user.jump_height>0.38 and user.header_ready(),"ballistic jump reaches header window")
	m.ball.position=Vector3(0,user.header_height(),-35.12)
	var old_shots:int=m.match_shots[0]
	check(m.resolve_header(user) and m.match_shots[0]==old_shots+1 and user.header_resolved,"timed head contact strikes ball")
	check(not m.resolve_header(user),"same jump cannot strike twice")
	await ticks(2)
	check(m.ball.linear_velocity.z< -5.0,"header sends actual rigid body toward goal")
	isolate(m)
	user.position=Vector3(0,0.02,0)
	user.velocity=Vector3.ZERO
	user.stamina=1.0
	user.drive(Vector3.FORWARD,true,1.0/60.0)
	var fresh:float=user.velocity.length()
	user.position=Vector3(0,0.02,0)
	user.velocity=Vector3.ZERO
	user.stamina=0.17
	user.drive(Vector3.FORWARD,true,1.0/60.0)
	check(user.velocity.length()<fresh and user.fatigue_acceleration()<0.8,"low stamina reduces real sprint acceleration")
	check(not m.sounds.voices.has("breath") and not m.sounds.play("breath"),"fatigue-only audio removed at source")
	check(not m.sounds.has_method("fatigue") and not m.sounds.cue_count.has("breath"),"no fatigue trigger or queued breath")
	isolate(m)
	user.position=Vector3.ZERO
	user.facing=Vector3.FORWARD
	m.flagged.clear()
	for height in [1.3,0.85]:
		m.reset_ball(Vector3(0,height,-0.35))
		m.ball.linear_velocity=Vector3(0,-2,7)
		m.intended_receiver=user
		m.pass_awaited=true
		m.receive_window=1.0
		user.clear_tackle()
		check(m.try_aerial_cushion() and m.carrier==null,"aerial contact leaves ball free")
		check(user.anim_bridge.technique==("chest_trap" if height>1 else "thigh_control"),"height selects correct receiving pose")
		check(not m.try_aerial_cushion(),"one upper body impulse per pass")
	m.reset_ball(Vector3(0,0.12,-0.42))
	m.ball.linear_velocity=Vector3(0,0,8)
	m.cooldown=0
	m.intended_receiver=user
	m.release_player=m.players[2]
	m.last_pass_side=user.team
	m.pass_awaited=true
	m.receive_window=1.0
	m.queued_action="PAS"
	m.queued_time=0.25
	m.queued_direction=Vector3.FORWARD
	m.queued_style=""
	user.clear_tackle()
	var prior:int=m.match_pass_completed[user.team]
	m.update_carrier(1.0/60)
	check(m.redirect_ready and m.match_pass_completed[user.team]==prior+1,"queued first-time pass counts one reception")
	m.try_queued_kick(1.0/60)
	check(m.carrier==null and user.anim_bridge.technique=="one_touch_redirect" and not m.redirect_ready,"one touch releases without second cushion")
	for sample in [[9,"roll_short"],[19,"throw_out"],[38,"drop_kick"]]:
		isolate(m)
		keeper.position=Vector3(0,0.02,-50)
		keeper.facing=Vector3.BACK
		m.reset_ball(Vector3(0,0.16,-49.6))
		m.carrier=keeper
		keeper.save_height=0.16
		keeper.begin_save(0,12,0,true)
		for frame in range(26):
			await physics_frame
			keeper.animate(1.0/60,0)
			m.update_carrier(1.0/60)
		check(m.carrier==keeper and m.ball.position.y>0.55,"secure grip before "+sample[1])
		if sample[0]==9:
			Career.session["resume"]=m.match_resume_snapshot()
			m.carrier=null
			m.restore_match()
			check(m.carrier==keeper and keeper.keeper_hands,"resume preserves secured ball")
		m.cooldown=0
		var count:int=keeper.anim_bridge.contacts
		check(m.kick(keeper,keeper.position+Vector3.BACK*sample[0],15,0.12) and keeper.anim_bridge.technique==sample[1] and not keeper.keeper_hands and keeper.anim_bridge.contacts==count+1,sample[1])
		await ticks(2)
		check(m.ball.linear_velocity.z>6 and (m.ball.linear_velocity.y<0 if sample[0]<13 else m.ball.linear_velocity.y>1),"release trajectory "+sample[1])
	m.carrier=keeper
	Career.session["resume"]=m.match_resume_snapshot()
	Career.session["resume"].erase("keeper_hands")
	m.restore_match()
	check(m.carrier==keeper and not keeper.keeper_hands,"older save keeps ordinary foot possession")
	m.queue_free()
	await process_frame
	print("GAMEPLAY_REGRESSION ",checks-failures,"/",checks," passed")
	quit(0 if failures==0 else 1)
