extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Flight=preload("res://scripts/set_piece_target.gd")
const Pref=preload("res://scripts/control_preferences.gd")
var m
var near_runner:CharacterBody3D
var far_runner:CharacterBody3D
var total:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	total+=1
	if ok: print("PASS TARGET_LOCK ",label)
	else:
		failed+=1
		push_error("TARGET_LOCK "+label)
func setup()->void:
	m.reset_ball(Vector3(0,0.12,0))
	m.restart=""
	m.finished=false
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.on_field=true
	for p in m.players:
		p.position=Vector3(28.0 if p.team==0 else -28.0,0.02,40.0 if p.team==0 else -40.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.stamina=1.0
	m.user.position=Vector3(0,0.02,0.60)
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0
	m.user.identity["pass"]=60
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=0.75
	m.controls.clear_input()
	near_runner=m.players[3]
	far_runner=m.players[4]
	near_runner.position=Vector3(1.35,0.02,-8)
	far_runner.position=Vector3(0,0.02,-27)
	near_runner.facing=Vector3.BACK
	far_runner.facing=Vector3.BACK
func delivery(power:float,expected:CharacterBody3D,action:String="PAS")->Dictionary:
	var attempts:int=m.match_passes[0]
	var contacts:int=m.user.anim_bridge.contacts
	m.queue_user_kick(action,Vector3.FORWARD,power)
	check(not m.pending_kick.is_empty() and m.pending_kick.receiver==expected,"charge %.2f chooses expected actual runner"%power)
	for i in 4: m.advance_kick_windup()
	await physics_frame
	var speed:float=m.flat(m.ball.linear_velocity).length()
	check(bool(m.last_pass_intent.get("target_lock",false)),"actual release records target lock")
	check(m.carrier==null and m.intended_receiver==expected and m.match_passes[0]==attempts+1 and m.user.anim_bridge.contacts==contacts+1,"one boot contact and receiver at charge %.2f"%power)
	check(m.ball.linear_velocity.normalized().dot(Vector3.FORWARD)>cos(deg_to_rad(12.0)),"same manual world ray at charge %.2f"%power)
	var best:=INF
	var completions:int=m.match_pass_completed[0]
	var receiving_contacts:int=expected.anim_bridge.contacts
	var incoming:=0.0
	for i in range(250):
		await physics_frame
		if action!="PAS":
			var point:Vector3=m.intended_receive_target(expected)
			if m.locked_route_available(expected): point=m.route_receive_target
			var movement:Vector3=m.flat(point-expected.position)
			expected.drive((movement*1.6).limit_length(),true,1.0/60.0)
		var gap:float=m.flat(m.ball.position-expected.position).length()
		best=minf(best,gap)
		incoming=m.flat(m.ball.linear_velocity).length()
		m.update_carrier(1.0/60.0)
		if is_instance_valid(m.carrier): break
	check(m.carrier==expected and best<0.85 and m.match_pass_completed[0]==completions+1 and expected.anim_bridge.contacts==receiving_contacts+1,"real controlled first touch by selected runner: charge %.2f gap %.3f"%[power,best])
	await physics_frame
	var residual:float=m.flat(m.ball.linear_velocity).length()
	check(residual<incoming and residual>0.1 and m.flat(m.ball.position-expected.position).length()<1.0,"first touch absorbs speed by physical impulse")
	return {"speed":speed,"gap":best,"arrival":incoming,"residual":residual}
func cross_delivery()->void:
	setup()
	near_runner.position=Vector3(4,0.02,-17)
	far_runner.position=Vector3(25,0.02,30)
	Pref.set_assist("cross",Pref.ASSIST_AUTO)
	await physics_frame
	m.queue_user_kick("ORTA",Vector3.FORWARD,0.50,"KAVİS")
	check(m.pending_kick.get("receiver")==near_runner and m.pending_kick.has("locked_cross"),"full joystick cross locks the real receiver")
	for i in 5: m.advance_kick_windup()
	await physics_frame
	check(m.carrier==null and m.intended_receiver==near_runner and m.aerial_route_active,"cross physically launches toward locked recipient")
	var point:Vector3=m.route_receive_target
	var gap:=INF
	for i in 180:
		await physics_frame
		gap=minf(gap,m.flat(m.ball.position-point).length())
		if i>10 and m.ball.position.y<0.18: break
	check(gap<1.0,"actual curved flight reaches predicted cross landing")

func receiver_run()->void:
	setup()
	await physics_frame
	m.queue_user_kick("PAS",Vector3.FORWARD,0.08)
	for i in 4: m.advance_kick_windup()
	await physics_frame
	var start:Vector3=near_runner.position
	var toward:Vector3=m.flat(m.ball.position-start).normalized()
	for i in 6:
		m.team_step(1.0/60.0)
		await physics_frame
	check(m.intended_receiver==near_runner and m.carrier==null,"AI keeps intended recipient while pass is in flight")
	check(m.flat(near_runner.position-start).dot(toward)>0.04 and m.flat(near_runner.velocity).dot(toward)>0.2,"actual team AI starts the selected receiver toward the ball")

func opponent_cut()->void:
	setup()
	await physics_frame
	m.queue_user_kick("PAS",Vector3.FORWARD,0.08)
	check(m.pending_kick.get("receiver")==near_runner,"pass locks before defender enters path")
	var rival:CharacterBody3D=m.players[12]
	var path:Vector3=m.flat(near_runner.position-m.ball.position).normalized()
	rival.position=m.flat(m.ball.position)+path*4.0+Vector3.UP*0.02
	rival.facing=-path
	for i in 4: m.advance_kick_windup()
	await physics_frame
	for i in 100:
		await physics_frame
		m.update_carrier(1.0/60.0)
		if m.carrier!=null: break
	check(m.carrier==rival,"physical rival contact intercepts locked pass")

func physical_lane_ranking()->void:
	setup()
	# A high ball clears the midfield defender, while a real grounded
	# delivery risks contact. The same defender is dangerous at landing.
	var point:=Vector3(0,0,-28)
	far_runner.position=point+Vector3.UP*0.02
	near_runner.position=Vector3(24,0.02,30)
	var defender:CharacterBody3D=m.players[12]
	defender.position=Vector3(0,0.02,-14)
	await physics_frame
	var launch:Dictionary=m.lob_launch(m.user,point)
	var flight:Dictionary=Flight.forecast(m.ball.position,Vector3.FORWARD*float(launch.speed)+Vector3.UP*float(launch.lift),0.0)
	var ground_risk:float=m.passing_risk(m.user,point)
	var air_risk:float=m.aerial_delivery_risk(m.user,flight)
	check(ground_risk>0.9 and air_risk<ground_risk,"height-aware risk distinguishes blocked ground corridor from lob")
	defender.position=Vector3(flight.endpoint.x,0.02,flight.endpoint.z)
	await physics_frame
	check(m.aerial_delivery_risk(m.user,flight)>air_risk and m.aerial_delivery_risk(m.user,flight)>0.65,"defender at actual landing remains dangerous")
	setup()
	near_runner.position=Vector3(24,0.02,30)
	far_runner.position=Vector3(0,0.02,-47)
	far_runner.velocity=Vector3.FORWARD*7
	await physics_frame
	var route:Dictionary=m.controlled_route(m.user,far_runner,false,false,0.0,Vector3.FORWARD,true)
	check(not route.feasible,"rolling model rejects impossible long weak delivery")
	check(m.select_pass_receiver(m.user,false,Vector3.FORWARD,false,false,{"level":Pref.ASSIST_AUTO,"power":0.0})==null,"automatic target lock refuses impossible travel instead of promising reception")
	m.queue_user_kick("PAS",Vector3.ZERO,0.0)
	check(not m.pending_kick.is_empty() and m.pending_kick.receiver==null,"neutral weak pass into space queues without invented receiver")
	var aim:Vector3=m.pending_kick.target
	var expected:float=m.space_pass_speed(m.user,aim,false,false,0.0)
	for i in 4: m.advance_kick_windup()
	await physics_frame
	check(m.intended_receiver==null and m.flat(m.ball.linear_velocity).normalized().dot(Vector3.FORWARD)>0.99,"neutral space pass physically preserves facing and no target lock")
	check(absf(m.flat(m.ball.linear_velocity).length()-expected)<0.5,"space delivery uses recoverable physical launch pace")

func lob_matrix()->void:
	# Real rigid body: the selected runner's landing remains valid across
	# near/mid/far ranges and lateral velocity at the actual boot contact.
	for distance in [10.0,20.0,30.0]:
		setup()
		near_runner.position=Vector3(1.0,0.02,-distance)
		near_runner.velocity=Vector3.RIGHT*2.0
		far_runner.position=Vector3(25,0.02,30)
		await physics_frame
		var route:Dictionary=m.locked_lob_route(m.user,near_runner,false)
		check(route.feasible,"lob %.0fm has reachable physical landing"%distance)
		m.queue_user_kick("LOB",Vector3.FORWARD,clampf(distance/32.0,0,1))
		check(m.pending_kick.get("receiver")==near_runner,"lob %.0fm locks moving teammate"%distance)
		for i in 5: m.advance_kick_windup()
		await physics_frame
		check(m.intended_receiver==near_runner and m.aerial_route_active,"lob %.0fm publishes timed arrival"%distance)
		var point:Vector3=m.route_receive_target
		var gap:=INF
		for i in 220:
			await physics_frame
			if i>10 and m.ball.position.y<0.18:
				gap=m.flat(m.ball.position-point).length()
				break
		check(gap<0.85,"lob %.0fm real landing error %.3fm"%[distance,gap])
	# In a real team step the named runner converges on the airborne delivery
	# and takes a legal touch, without gravity or ownership being overridden.
	setup()
	near_runner.position=Vector3(1,0.02,-20)
	near_runner.velocity=Vector3.RIGHT*3.0
	far_runner.position=Vector3(25,0.02,30)
	await physics_frame
	m.queue_user_kick("LOB",Vector3.FORWARD,0.6)
	for i in 5: m.advance_kick_windup()
	await physics_frame
	var initial:Vector3=near_runner.position
	var contacts:int=near_runner.anim_bridge.contacts
	for i in 200:
		m.team_step(1.0/60.0)
		await physics_frame
		m.update_carrier(1.0/60.0)
		if is_instance_valid(m.carrier): break
	check(m.flat(near_runner.position-initial).length()>0.4,"selected aerial runner physically approaches arrival")
	check(m.carrier==near_runner and near_runner.anim_bridge.contacts>contacts,"selected aerial runner controls the live ball")
	setup()
	await physics_frame
	m.queue_user_kick("PAS",Vector3.FORWARD,0.08)
	check(m.pending_kick.get("receiver")==near_runner,"original lock before late tackle")
	near_runner.slide_recovery=0.3
	for i in 4: m.advance_kick_windup()
	await physics_frame
	check(m.intended_receiver==null and m.last_pass_intent.get("override_reason","")=="manual_space","unavailable runner becomes space pass instead of phantom receiver")
	check(m.flat(m.ball.linear_velocity).normalized().dot(Vector3.FORWARD)>0.99,"late invalidation preserves input axis")

func live_air_deflection()->void:
	setup()
	near_runner.position=Vector3(0,0.02,-22)
	far_runner.position=Vector3(25,0.02,30)
	await physics_frame
	m.queue_user_kick("LOB",Vector3.FORWARD,0.65)
	for i in 5: m.advance_kick_windup()
	await physics_frame
	var old:Vector3=m.route_receive_target
	var receiver:CharacterBody3D=m.intended_receiver
	for i in 12:
		await physics_frame
		m.update_carrier(1.0/60.0)
	# A real lateral deflection changes the physical arrival without a
	# second kick command, transform edit or ownership transfer.
	m.ball.apply_central_impulse(Vector3.RIGHT*4.5*m.ball.mass)
	await physics_frame
	var forecast:Dictionary=Flight.forecast(m.ball.position,m.ball.linear_velocity,m.ball.spin)
	m.refresh_locked_air_route(receiver)
	check(m.intended_receiver==receiver and receiver==near_runner and m.carrier==null,"deflection does not invent a new recipient or possession")
	check(m.route_receive_target.is_finite() and m.route_receive_target.distance_to(old)>1.0,"air route follows real deflected flight")
	var nearest:=INF
	for point in forecast.points:
		nearest=minf(nearest,m.flat(Vector3(point)-m.route_receive_target).length())
	check(nearest<0.01 and m.route_receive_remaining>0.0,"updated meeting belongs to actual flight samples")
	var before:Vector3=m.ball.position
	m.refresh_locked_air_route(receiver)
	check(m.ball.position==before,"route refresh is prediction only")
	var rival:CharacterBody3D=m.players[12]
	rival.position=m.route_receive_target+Vector3(0.3,0.02,0)
	rival.velocity=Vector3.ZERO
	var challenge:Vector3=m.aerial_contest_target(rival)
	check(challenge.is_finite() and m.carrier==null and m.intended_receiver==receiver,"rival can contest the same aerial route without ownership transfer")

func run()->void:
	var old:=Pref.get_assist("pass")
	var old_cross:=Pref.get_assist("cross")
	Pref.set_assist("pass",Pref.ASSIST_AUTO)
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for j in 3: await physics_frame
	m.set_physics_process(false)
	setup()
	await physics_frame
	var short:=await delivery(0.08,near_runner)
	setup()
	await physics_frame
	var long:=await delivery(1.0,far_runner)
	check(long.speed>short.speed+2.5,"strong long delivery has physically higher speed")
	print("PASS_CHARGE_SPEED short=",short.speed," long=",long.speed," gaps=",short.gap,",",long.gap," arrivals=",short.arrival,",",long.arrival," residual=",short.residual,",",long.residual)
	setup()
	await physics_frame
	await delivery(1.0,far_runner,"SERT PAS")
	setup()
	await physics_frame
	await delivery(0.08,near_runner,"ARA PAS")
	setup()
	await physics_frame
	var ahead:Dictionary=m.controlled_route(m.user,near_runner,true,false,0.5,Vector3.FORWARD,true)
	check(ahead.point.z<near_runner.position.z-0.4,"stationary runner gets reachable space ahead")
	check(m.flat(ahead.point-near_runner.position).length()<=m.reachable_lead(near_runner,Vector3.FORWARD*10,ahead.time).length()+0.01,"through lead respects receiver acceleration")
	m.queue_user_kick("ARA PAS",Vector3.FORWARD,0.20)
	var locked:CharacterBody3D=m.pending_kick.receiver
	for i in 4: m.advance_kick_windup()
	await physics_frame
	check(locked==near_runner and m.intended_receiver==locked and m.route_receive_target.z<locked.position.z-0.4,"through release retains lead")
	for i in 110:
		m.team_step(1.0/60.0)
		await physics_frame
		m.update_carrier(1.0/60.0)
		if m.carrier!=null: break
	check(m.carrier==locked,"AI runner meets through ball at physical contact")
	setup()
	# Defender on the path between the two teammates: the distant option
	# should no longer outrank a real open short outlet just from power.
	for x in [-0.15,0.15]:
		var rival:CharacterBody3D=m.players[12 if x<0.0 else 13]
		rival.position=Vector3(x,0.02,-17.0)
		rival.facing=Vector3.BACK
	await physics_frame
	var target:CharacterBody3D=m.select_pass_receiver(m.user,false,Vector3.FORWARD,false,false,{"level":Pref.ASSIST_AUTO,"power":1.0})
	check(target==near_runner,"even maximum charge does not substitute a blocked long lane for the open short runner")
	check(m.passing_risk(m.user,m.pass_intercept_plan(m.user,far_runner,false,false,1.0).point)>m.passing_risk(m.user,m.pass_intercept_plan(m.user,near_runner,false,false,1.0).point),"actual defender distinguishes lane risk")
	await cross_delivery()
	await receiver_run()
	await opponent_cut()
	await physical_lane_ranking()
	await lob_matrix()
	await live_air_deflection()
	Pref.set_assist("pass",old)
	Pref.set_assist("cross",old_cross)
	m.queue_free()
	await process_frame
	print("TARGET_LOCK ",total-failed,"/",total)
	quit(1 if failed or total!=67 else 0)
