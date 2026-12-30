extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS RULE_PROBE ",label)
	else:
		failures+=1
		push_error("FAIL RULE_PROBE "+label)
func arrange(m:Node3D)->void:
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-29 if i%2==0 else 29,0.02,25)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.cooldown=0.0
	m.touch_delay=0.0
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	m.rule_probe_enabled=true
	arrange(m)
	var passer=m.players[3]
	var runner=m.players[2]
	var defender=m.players[12]
	passer.position=Vector3(0,0.02,-12)
	runner.position=Vector3(3,0.02,-17)
	m.players[21].position=Vector3(0,0.02,-50)
	m.players[19].position=Vector3(-8,0.02,-15)
	m.reset_ball(Vector3(0,0.12,-12.6))
	m.carrier=passer
	m.ball.freeze=false
	m.cooldown=0.0
	check(m.observed_offside_candidate(runner,passer,"fixture")==m.likely_offside(runner,0) and m.rule_observation.candidate_counts["fixture:offside_reject"]==1,"actual rejected candidate logged without changing decision")
	runner.position.z=-14.8
	check(not m.observed_offside_candidate(runner,passer,"fixture"),"real onside candidate remains eligible")
	runner.position.z=-17.0
	check(m.kick(passer,runner.position,15,0.12,0,"pass",runner) and m.flagged.has(runner),"actual kick-time flag and intended receiver recorded")
	check(m.rule_observation.pending_flag.intended_flagged,"flagged intended target distinguished from uninvolved")
	await physics_frame
	m.ball.position=runner.position+Vector3(0,0.12,0.1)
	m.touch_delay=0.0
	m._physics_process(1.0/60.0)
	check(m.restart=="Ofsayt" and m.rule_observation.flagged_releases[-1].outcome=="actual_offside_call","actual flagged receiver control remains authoritative offside")
	arrange(m)
	passer.position=Vector3(0,0.02,-12)
	runner.position=Vector3(3,0.02,-17)
	m.players[21].position=Vector3(0,0.02,-50)
	m.players[19].position=Vector3(-8,0.02,-15)
	defender.position=Vector3(0,0.02,-15)
	m.reset_ball(Vector3(0,0.12,-12.6))
	m.carrier=passer
	m.ball.freeze=false
	m.cooldown=0.0
	check(m.kick(passer,Vector3(0,0,-25),17,0.12,0,"shot") and m.flagged.has(runner),"shot release may contain uninvolved flagged runner")
	await physics_frame
	m.ball.position=defender.position+Vector3(0,0.12,0.1)
	m.touch_delay=0.0
	m._physics_process(1.0/60.0)
	check(m.restart=="" and m.rule_observation.flagged_releases[-1].outcome=="opponent_control" and not m.rule_observation.flagged_releases[-1].intended_flagged,"uninvolved flag plus opponent control never whistles")
	arrange(m)
	passer.position=Vector3(0,0.02,-12)
	runner.position=Vector3(3,0.02,-17)
	m.players[21].position=Vector3(0,0.02,-50)
	m.players[19].position=Vector3(-8,0.02,-15)
	m.reset_ball(Vector3(0,0.12,-12.6))
	m.carrier=passer
	m.ball.freeze=false
	m.cooldown=0.0
	check(m.kick(passer,runner.position,15,0.12,0,"pass",runner),"separate actual flagged target pass")
	m.receive_window=0.001
	m.update_carrier(1.0/60.0)
	check(m.rule_observation.pending_flag.receiver_timeout,"actual intended receive window expiry observed separately from offside")
	arrange(m)
	passer.position=Vector3(0,0.02,-12)
	passer.facing=Vector3.FORWARD
	passer.velocity=Vector3(0,0,-3)
	defender.position=Vector3(0,0.02,-11.45)
	defender.velocity=Vector3(0,0,-3)
	m.reset_ball(Vector3(0,0.12,-12.6))
	m.carrier=passer
	m.observe_near_contacts()
	defender.position.x=3
	m.observe_near_contacts()
	check(m.rule_observation.near_frames["episode:insufficient_run_speed"]==1 and m.restart=="","actual near body episode has concrete non-foul reason")
	defender.position=Vector3(0,0.02,-11.45)
	defender.velocity=Vector3(0,0,-7)
	m._physics_process(1.0/60.0)
	check(m.restart=="Serbest vuruş" and m.rule_observation.near_frames["episode:whistle"]==1,"real hard rear collision episode classified actual whistle")
	arrange(m)
	m.carrier=passer
	check(not m.begin_user_tackle(false,Vector3.FORWARD) and m.rule_observation.tackle_counts["rejected:no_defense_or_keeper"]==1,"rejected user tackle actual reason recorded")
	m.reset_ball(Vector3(0,0.12,0.1))
	defender.position=Vector3(0,0.02,0.7)
	m.user.position=Vector3(0,0.02,-0.3)
	m.carrier=defender
	check(m.begin_user_tackle(false,Vector3.BACK) and m.carrier==m.user,"actual legal tackle wins ball")
	check(m.rule_observation.tackle_counts["outcome:legal_ball_first"]==1 and m.restart=="","legal ball-first outcome not foul")
	m.queue_free()
	await process_frame
	print("RULE_OBSERVATION ",checks-failures,"/",checks)
	quit(1 if failures else 0)
