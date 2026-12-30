extends SceneTree
const G=preload("res://scripts/ai_challenge_geometry.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
var checks:=0
var failures:=0
var m
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("AI_CHALLENGE "+label)
func setup(team:int,ball_offset:Vector3,victim_offset:Vector3)->Array:
	for p in m.players:
		p.position=Vector3(25 if p.team==0 else -25,0.02,30)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.tackle_cooldown=0.0
		p.tackle_time=0.0
		p.anim_bridge.clear()
	var actor=m.players[2 if team==0 else 13]
	var victim=m.players[13 if team==0 else 2]
	actor.position=Vector3(0,0.02,0)
	actor.facing=Vector3.RIGHT
	victim.position=victim_offset+Vector3.UP*0.02
	victim.facing=Vector3.RIGHT
	m.reset_ball(ball_offset+Vector3.UP*0.12)
	m.restart=""
	m.ball.freeze=false
	m.carrier=victim
	m.last_touch=victim.team
	m.held_time=1.0
	m.claim_lock=0.0
	m.touch_delay=0.0
	return [actor,victim]
func run()->void:
	check(G.crossing_fraction(Vector3(-1,0,0),Vector3(1,0,0),0.4)<0.5,"actual swept segment contact")
	check(G.crossing_fraction(Vector3(-1,0,0.5),Vector3(1,0,0.5),0.4)==INF,"near miss not contact")
	check(G.opportunity(Vector3.RIGHT,Vector3.RIGHT*3,Vector3.RIGHT,Vector3.RIGHT,1.0)=="","rear path through opponent rejected")
	check(G.opportunity(Vector3.RIGHT*0.9,Vector3.RIGHT,Vector3.FORWARD,Vector3.RIGHT,1.0)=="stand","exposed standing challenge selected")
	check(G.opportunity(Vector3.RIGHT*1.65,Vector3.RIGHT*4,Vector3.FORWARD,Vector3.RIGHT,1.0)=="slide","reachable side slide selected")
	check(G.ball_first_window(Vector3.RIGHT*0.9,Vector3.ZERO,Vector3.RIGHT*1.6,Vector3.ZERO,Vector3.RIGHT*2,Vector3.RIGHT,1.0,1.0,false),"actual standing ball-first forecast allows exposed ball")
	check(not G.ball_first_window(Vector3.RIGHT*1.7,Vector3.ZERO,Vector3.RIGHT*1.0,Vector3.ZERO,Vector3.RIGHT*4,Vector3.RIGHT,1.0,1.0,true),"forecast rejects lunge through body")
	check(G.ball_first_window(Vector3.RIGHT*1.55,Vector3.ZERO,Vector3.RIGHT*1.55+Vector3.FORWARD*1.3,Vector3.ZERO,Vector3.RIGHT*4,Vector3.RIGHT,1.0,1.0,true),"forecast allows unobstructed slide")
	check(not G.ball_first_window(Vector3.RIGHT*0.9,Vector3.RIGHT*8,Vector3.FORWARD*2,Vector3.ZERO,Vector3.RIGHT*2,Vector3.RIGHT,1.0,1.0,false),"forecast rejects unreachable departing ball")
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	for team in [0,1]:
		var pair:=setup(team,Vector3.RIGHT*0.9,Vector3.RIGHT*1.6)
		var actor=pair[0]
		var victim=pair[1]
		check(not m.begin_ai_challenge(m.user,victim,false),"manual user excluded")
		check(m.begin_ai_challenge(actor,victim,false),"standing animation begins")
		check(actor.anim_bridge.active==Bridge.Action.TACKLE,"standing tackle bridge active")
		var contact_before:int=actor.anim_bridge.contacts
		for i in range(15):
			await physics_frame
			actor.drive(Vector3.RIGHT*0.58,false,1.0/60)
			var before:Vector3=m.ball.position
			if m.advance_ai_challenge(1.0/60):
				check(m.ball.position.is_equal_approx(before),"standing contact never teleports ball")
				break
		check(m.carrier==actor and actor.anim_bridge.contacts==contact_before+1,"true standing foot contact wins possession once")
		pair=setup(team,Vector3.RIGHT*1.55,Vector3.RIGHT*1.55+Vector3.FORWARD*1.3)
		actor=pair[0]
		victim=pair[1]
		check(m.begin_ai_challenge(actor,victim,true),"ball-first slide begins")
		contact_before=actor.anim_bridge.contacts
		for i in range(25):
			await physics_frame
			actor.drive(Vector3.RIGHT,true,1.0/60)
			var before:Vector3=m.ball.position
			if m.advance_ai_challenge(1.0/60):
				check(m.ball.position.is_equal_approx(before),"slide contact never teleports ball")
				break
		check(m.carrier==null and actor.slide_resolved and actor.anim_bridge.contacts==contact_before+1 and m.restart=="","clean slide releases real ball without foul")
		pair=setup(team,Vector3.RIGHT*2.0,Vector3.RIGHT*1.05)
		actor=pair[0]
		victim=pair[1]
		check(m.begin_ai_challenge(actor,victim,true),"committed slide animation")
		m.carrier=null
		m.release_player=victim
		m.ball.linear_velocity=Vector3.RIGHT*9
		var foul_before:int=m.diagnostic_counts.ai_challenge_foul[team]
		for i in range(20):
			await physics_frame
			actor.drive(Vector3.RIGHT,true,1.0/60)
			if m.advance_ai_challenge(1.0/60): break
		check(m.restart=="Serbest vuruş" and m.diagnostic_counts.ai_challenge_foul[team]==foul_before+1,"late body-first contact after release whistles")
		pair=setup(team,Vector3.RIGHT*0.8,Vector3.FORWARD*2.0)
		actor=pair[0]
		victim=pair[1]
		check(m.begin_ai_challenge(actor,victim,false),"standing whiff can start")
		m.ball.linear_velocity=Vector3.RIGHT*20
		var clean_before:int=m.diagnostic_counts.ai_challenge_clean[team]
		foul_before=m.diagnostic_counts.ai_challenge_foul[team]
		for i in range(18):
			await physics_frame
			actor.drive(Vector3.RIGHT*0.58,false,1.0/60)
			m.advance_ai_challenge(1.0/60)
		check(m.diagnostic_counts.ai_challenge_clean[team]==clean_before and m.diagnostic_counts.ai_challenge_foul[team]==foul_before,"whiff adds neither possession nor foul")
	m.queue_free()
	await process_frame
	print("AI_CHALLENGE ",checks-failures,"/",checks)
	quit(failures)
