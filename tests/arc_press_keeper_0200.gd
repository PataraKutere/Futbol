extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Arc=preload("res://scripts/arc_press.gd")
const K=preload("res://scripts/keeper_balance.gd")
const Challenge=preload("res://scripts/ai_challenge_geometry.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS ARC_PRESS_KEEPER_0200 ",label)
	else:
		failed+=1
		push_error("ARC_PRESS_KEEPER_0200 "+label)
func reset()->void:
	m.set_physics_process(false)
	m.restart=""
	m.finished=false
	m.cancel_kick_windup()
	m.clear_ai_challenge()
	m.arc_press_memory.clear()
	m.goal_side_plan.clear()
	m.ai_targets.clear()
	m.tactical_marks.clear()
	m.tactical_help.clear()
	m.tactical_help_tick=-100
	m.cooldown=2.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.held_time=0.7
	m.on_field=true
	for p in m.players:
		var i:int=m.players.find(p)
		p.position=Vector3(28.0 if i%2==0 else -28.0,0.02,35.0 if p.team==0 else -42.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.header_time=0.0
		p.stamina=1.0
	m.controls.clear_input()

func choose_seed(team:int,index:int)->int:
	for n in range(1,10000):
		if K.contact_roll(n,team,index)>0.98: return n
	return 0

func parry_fixture(y:float)->void:
	reset()
	var p:CharacterBody3D=m.team_keeper(1)
	var origin:=Vector3(1.25,y,-49.65)
	p.position=Vector3(0.95,0.02,-50.0)
	p.velocity=Vector3.ZERO
	p.save_time=0.0
	p.dive_time=0.0
	p.jump_height=0.0
	m.reset_ball(origin)
	m.restart=""
	m.ball.freeze=false
	m.last_touch=0
	var incoming:=Vector3(0,0,-24)
	m.ball.linear_velocity=incoming
	m.match_rng.seed=choose_seed(1,m.keeper_contact_index[1]+1)
	var goal:Vector3=m.forecast_crossing(origin,incoming,-52.5)
	var response:=K.save_response(origin,incoming,goal,1.0,p.position,p.velocity,0.45,true)
	check(not response.secured and response.kind!="corner","high-speed "+str(y)+" contact is a parry, not an invented catch")
	var original:Vector3=response.velocity
	var attacker:CharacterBody3D=m.players[2]
	attacker.position=origin+Vector3(original.x,0,original.z).normalized()*2.5
	attacker.position.y=0.02
	var danger:Array[Vector3]=[attacker.position]
	var routed:Vector3=m.keeper_safe_parry(p,origin,incoming,response,1.0)
	check(K.opponent_lane_gap(origin,routed,danger)>K.opponent_lane_gap(origin,original,danger)+0.15,"actual nearby opponent guides a safer small-angle parry "+str(y))
	check(routed.length()<=original.length()+0.001 and routed.z>=-0.001,"no added rebound energy or direction into goal mouth "+str(y))
	var before:int=m.saves
	var count:int=m.diagnostic_counts.keeper_attempts[1]
	var score_before:Array=m.score.duplicate()
	var before_ball:Vector3=m.ball.position
	m.keeper_step(p,1.0,DT)
	check(m.saves==before+1 and m.diagnostic_counts.keeper_attempts[1]==count+1 and m.carrier==null,"actual glove/body contact saves once without auto-claim "+str(y))
	check(m.ball.position.distance_to(before_ball)<0.001 and m.score==score_before,"physical parry does not teleport ball or award goal")
	await physics_frame
	var outgoing:Vector3=m.ball.linear_velocity
	print("PAR_RAY ",y," actual=",outgoing," baseline=",original," routed=",routed)
	check(outgoing.length()<incoming.length()*0.63 and outgoing.z>=-0.1 and m.last_touch==1,"physical outgoing ball retains damped separating path "+str(y))
	check(K.opponent_lane_gap(origin,outgoing,danger)>K.opponent_lane_gap(origin,original,danger)+0.05,"actual outgoing shot avoids direct nearby opponent lane "+str(y))
	m.keeper_step(p,1.0,DT)
	check(m.diagnostic_counts.keeper_attempts[1]==count+1,"no repeated keeper roll/contact")

func run()->void:
	Career.current=Career.fresh()
	Career.current.club="anadolu"
	Career.session={"kind":"league","club":"anadolu","opponent":"marti"}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	check(m.career_match,"real career enables new defensive and 1v1 policies")
	reset()
	var attacker:CharacterBody3D=m.user
	attacker.position=Vector3(0,0.02,-10)
	attacker.facing=Vector3.FORWARD
	attacker.rig.rotation.y=0.0
	var defender:CharacterBody3D=m.players[12]
	defender.position=Vector3(0,0.02,-7)
	var runner:CharacterBody3D=m.players[2]
	runner.position=Vector3(5,0.02,-17)
	m.reset_ball(Vector3(0,0.12,-10.6))
	m.restart=""
	m.ball.freeze=false
	m.carrier=attacker
	m.held_by=attacker
	m.held_time=1.0
	m.last_touch=0
	await physics_frame
	var route:Dictionary=m.arc_press_route(defender,attacker)
	check(route.get("kind")=="arc_press" and absf(Vector3(route.point).x)>1.5,"rear defender gets a lateral arc, not straight pursuit")
	var original_pos:Vector3=defender.position
	var ball_before:Vector3=m.ball.position
	var player_before:Vector3=attacker.position
	var score_before:Array=m.score.duplicate()
	m.team_step(DT)
	check(Vector3(m.ai_targets[m.players.find(defender)]).distance_to(route.point)<0.15,"actual career team_step follows curve instead of rear target")
	check(m.ball.position==ball_before and attacker.position==player_before and m.carrier==attacker and m.score==score_before,"pressure route alone cannot create any contact or score")
	var lateral:=0.0
	var ball_gap:=INF
	var contact_before:int=m.diagnostic_counts.ai_challenge_clean[1]
	var progressed:=false
	for i in range(90):
		await physics_frame
		m.clock+=DT
		attacker.drive(Vector3.FORWARD*0.28,false,DT)
		m.update_carrier(DT)
		m.team_step(DT)
		m.advance_ai_challenge(DT)
		if m.resolve_actual_rear_impact(): break
		lateral=maxf(lateral,absf(defender.position.x-attacker.position.x))
		ball_gap=minf(ball_gap,m.flat(defender.position-m.ball.position).length())
		if defender.position.z<attacker.position.z-0.2: progressed=true
		if m.carrier!=attacker: break
	print("ARC_RUN lateral=",lateral," ball_gap=",ball_gap," progressed=",progressed," clean=",m.diagnostic_counts.ai_challenge_clean[1]-contact_before," carrier=",m.players.find(m.carrier))
	check(defender.position.distance_to(original_pos)>1.5 and lateral>1.0,"real body takes distinct lateral route")
	check(progressed or ball_gap<1.0 or m.carrier!=attacker,"curve reaches a real flank/contact opportunity")
	# Deliberately far or already near the ball must use ordinary path.
	check(Arc.route(Vector3(0,0,4),Vector3(0,0,-10),Vector3.ZERO,Vector3.FORWARD,Vector3(0,0.12,-10.6),Vector3(0,0,-52.5),Vector3.INF).is_empty(),"far defender no speculative arc")
	check(Arc.route(Vector3(0.5,0,-10),Vector3(0,0,-10),Vector3.ZERO,Vector3.FORWARD,Vector3(0,0.12,-10.6),Vector3(0,0,-52.5),Vector3.INF).is_empty(),"near physical challenge is not delayed by arc")
	reset()
	attacker.position=Vector3(0,0.02,-10)
	attacker.facing=Vector3.FORWARD
	defender.position=Vector3(1.7,0.02,-11.4)
	runner.position=Vector3(5,0.02,-15)
	m.reset_ball(Vector3(0,0.12,-10.6))
	m.restart=""
	m.ball.freeze=false
	m.carrier=attacker
	m.held_by=attacker
	m.held_time=0.80
	await physics_frame
	route=m.arc_press_route(defender,attacker)
	check(route.get("kind")=="lane_screen","a nearby real forward teammate defines a press screen")
	if route.has("point"):
		var projected:=Geometry3D.get_closest_point_to_segment(Vector3(route.point),m.flat(m.ball.position),m.flat(runner.position))
		check(projected.distance_to(route.point)<0.15,"screen point lies on actual receiver's pass corridor")
	var original_user:CharacterBody3D=m.user
	m.user=defender
	defender.position=Vector3(0,0.02,-7)
	m.arc_press_memory.clear()
	m.controls.sync_input_mode()
	m.controls.fingers[41]="BASKI"
	check(m.press_direction(Vector3.RIGHT).is_equal_approx(Vector3.RIGHT),"strong joystick wins while real press held")
	var assisted:Vector3=m.press_direction(Vector3.ZERO)
	check(absf(assisted.x)>0.25 and assisted.length()<=1.001,"neutral press button follows curve with bounded drive")
	m.user=original_user
	# Keeper progression in a genuine uncovered one-on-one; no save until
	# actual contact. Covered or far situations retain ordinary position.
	reset()
	attacker.position=Vector3(3,0.02,-41)
	attacker.facing=Vector3.FORWARD
	m.reset_ball(Vector3(3,0.12,-41.6))
	m.restart=""
	m.ball.freeze=false
	m.carrier=attacker
	var keeper:CharacterBody3D=m.team_keeper(1)
	keeper.position=Vector3(0.9,0.02,-50.0)
	keeper.velocity=Vector3.ZERO
	keeper.save_time=0.0
	keeper.dive_time=0.0
	var before:int=m.saves
	var target:Vector3=m.keeper_one_v_one_target(keeper,1.0)
	check(target.is_finite() and target.z> -48.0 and target.z<attacker.position.z-2.0,"uncovered 1v1 keeper narrows true shooting angle without passing ball")
	for i in range(35):
		await physics_frame
		m.keeper_step(keeper,1.0,DT)
	check(keeper.position.z> -48.7 and m.saves==before and m.carrier==attacker,"actual keeper moves off line, no fictitious save while distant")
	defender.position=Vector3(2.5,0.02,-43.0)
	check(not m.keeper_one_v_one_target(keeper,1.0).is_finite(),"goal-side defender cover cancels aggressive keeper step")
	check(not K.one_v_one_target(Vector3(1,0.12,-21),Vector3(1,0.02,-20.5),Vector3.FORWARD,1.0,false).is_finite(),"far ball stays goalkeeper's normal depth")
	print("ONE_V_ONE actual keeper=",keeper.position," plan=",target," legacy_z=",-m.keeper_depth(m.ball.position,1.0))
	check(target.z> -m.keeper_depth(m.ball.position,1.0)+0.8,"1v1 geometry closes measurably more than normal depth")
	defender.position=Vector3(28,0.02,-12)
	m.cooldown=0.0
	m.match_rng.seed=choose_seed(1,m.keeper_contact_index[1]+1)
	var score_start:int=m.score[0]
	var attempts_start:int=m.diagnostic_counts.keeper_attempts[1]
	check(m.kick(attacker,Vector3(0.5,0,-52.5),19.0,0.0,0.0,"shot"),"actual uncovered 1v1 attacker releases real rolling shot")
	attacker.position=Vector3(28,0.02,12)
	for tick in range(90):
		await physics_frame
		m.keeper_step(keeper,1.0,DT)
		m.boundary()
		if m.saves>before or m.restart!="": break
	check(m.saves-before+m.score[0]-score_start==1 and m.diagnostic_counts.keeper_attempts[1]-attempts_start<=1,"1v1 shot resolves through actual save or goal, never both")
	# Actual boot-first standing contest: fast tangential incoming ball is
	# not automatically trapped. It may be directed away from a rival's foot.
	reset()
	m.user.position=Vector3(0,0.02,0)
	m.user.facing=Vector3.RIGHT
	var victim:CharacterBody3D=m.players[12]
	victim.position=Vector3(1.6,0.02,0.55)
	victim.facing=Vector3.FORWARD
	var contact_ball:=Vector3(0.62,0.12,0)
	m.reset_ball(contact_ball)
	m.restart=""
	m.ball.freeze=false
	m.carrier=victim
	m.last_touch=1
	var incoming:=Vector3.FORWARD*14.0
	m.ball.linear_velocity=incoming
	var baseline:Dictionary=Challenge.standing_response(incoming,Vector3.ZERO,Vector3.RIGHT)
	var rival:CharacterBody3D=m.players[13]
	rival.position=contact_ball+Vector3(baseline.velocity).normalized()*2.0
	rival.position.y=0.02
	var cards:Dictionary=m.discipline_snapshot()
	var count:int=m.diagnostic_counts.user_challenge_contested[0]
	var actual_before:Vector3=m.ball.position
	check(m.resolve_user_tackle(false,Vector3.RIGHT),"real boot-first touch resolves a fast standing contest")
	check(m.carrier==null and m.diagnostic_counts.user_challenge_contested[0]==count+1 and m.last_touch==0,"one real contested toe contact leaves a loose ball, not an automatic claim")
	check(m.ball.position.distance_to(actual_before)<0.001 and m.restart=="" and m.discipline_snapshot()==cards,"clean contact never teleports ball or produces a card/whistle")
	await physics_frame
	var outgoing:Vector3=m.ball.linear_velocity
	var foot_lane:Array[Vector3]=[rival.position]
	check(K.opponent_lane_gap(contact_ball,outgoing,foot_lane)>K.opponent_lane_gap(contact_ball,baseline.velocity,foot_lane)+0.15 and outgoing.length()<incoming.length(),"physical standing clearance avoids nearby opponent lane without increasing energy")
	await parry_fixture(0.12)
	await parry_fixture(1.35)
	m.queue_free()
	await process_frame
	print("ARC_PRESS_KEEPER_0200 ",checks-failed,"/",checks)
	quit(failed)
