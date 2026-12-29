extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var failures:=0
var checks:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,s:String)->void:
	checks+=1
	if ok: print("PASS DIAG ",s)
	else:
		failures+=1
		push_error("FAIL DIAG "+s)
func cross(m,start:Vector3,dir:Vector3,team:int)->String:
	m.restart=""
	m.ball.freeze=false
	m.reset_ball(start)
	m.last_touch=team
	m.ball.strike(dir,12,0.12)
	for i in range(60):
		await physics_frame
		m.boundary()
		if m.restart!="": break
	return m.restart
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	m.diagnostics_enabled=true
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	check(await cross(m,Vector3(33,0.12,0),Vector3.RIGHT,0)=="Taç","physical touchline crossing awards throw")
	check(m.diagnostic_counts.touchline_cross[0]==1 and m.diagnostic_counts.throw_awarded[1]==1,"throw location and last touch logged")
	check(await cross(m,Vector3(10,0.12,-51.5),Vector3.FORWARD,1)=="Korner","defender last touch physically crosses goal line")
	check(m.diagnostic_counts.corner_awarded[0]==1 and m.diagnostic_counts.goal_line_cross[1]==1,"corner and last touch logged")
	check(await cross(m,Vector3(11,0.12,-51.5),Vector3.FORWARD,0)=="Aut","attacker last touch awards goal kick")
	check(m.diagnostic_counts.goal_kick_awarded[1]==1,"goal kick logged")
	m.restart=""
	m.ball.freeze=false
	for p in m.players:
		p.position=Vector3(26 if p.team==0 else -26,0.02,22)
		p.velocity=Vector3.ZERO
	var passer=m.players[1]
	var runner=m.players[2]
	var defender=m.players[11]
	m.players[21].position=Vector3(0,0,-50.5)
	defender.position=Vector3(9,0,-35)
	passer.position=Vector3(0,0.02,-24)
	passer.facing=Vector3.FORWARD
	runner.position=Vector3(0,0.02,-39)
	m.reset_ball(Vector3(0,0.12,-24.65))
	m.carrier=passer
	m.cooldown=0
	check(m.likely_offside(runner,0),"runner beyond second defender is offside")
	check(m.kick(passer,runner.position,m.pass_speed(15.0),0.12,0,"pass",runner),"physical offside pass accepted pending touch")
	check(m.flagged.has(runner) and m.diagnostic_counts.offside_flagged_kicks[0]>0,"flagged runner recorded at kick")
	for i in range(180):
		await physics_frame
		m.update_carrier(1.0/60.0)
		if m.carrier==runner: break
	check(m.carrier==runner,"flagged runner reached actual pass")
	m._physics_process(1.0/60.0)
	check(m.restart=="Ofsayt" and m.diagnostic_counts.offside_calls[0]==1,"offside called on real touch, not just flag")
	check(m.diagnostic_counts.ai_pass_attempts[0]>=1 and m.diagnostic_counts.ai_pass_completed[0]>=1,"AI physical pass attribution recorded")
	# Explicit lane case with one open and one blocked path, no gameplay tuning.
	m.restart=""
	m.ball.freeze=false
	m.reset_ball(Vector3(0,0.12,0))
	passer.position=Vector3(0,0.02,0.65)
	for p in m.players:
		if p.team==1: p.position=Vector3(23,0.02,20)
	var before:int=m.diagnostic_counts.ai_open_lanes[0]
	check(m.safe_lane(passer,Vector3(0,0,-15),true),"open AI lane")
	defender.position=Vector3(0,0,-7)
	defender.velocity=Vector3.ZERO
	check(not m.safe_lane(passer,Vector3(0,0,-15),true),"blocked AI lane")
	check(m.diagnostic_counts.ai_open_lanes[0]==before+1 and m.diagnostic_counts.ai_blocked_lanes[0]>=1,"lane metrics distinguish open and blocked")
	m.queue_free()
	await process_frame
	print("MATCH_DIAGNOSTICS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
