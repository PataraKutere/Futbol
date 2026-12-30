extends SceneTree
const Flow=preload("res://scripts/matchflow_balance.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS FLOW_BALANCE ",label)
	else:
		failures+=1
		push_error("FAIL FLOW_BALANCE "+label)
func _initialize()->void:
	run.call_deferred()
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
	check(Flow.depth_run_target(24,28,16,4,0.8,0.6,0.8)>28.0,"onside runner accelerates beyond line toward reachable space")
	check(not is_finite(Flow.depth_run_target(24,28,16,4,0.8,2.0,0.8)),"late pass timing cancels burst rather than endless offside camping")
	check(not is_finite(Flow.depth_run_target(24,28,16,4,0.1,0.6,0.8)),"backward facing carrier does not initiate burst")
	check(Flow.late_duel(Vector3(-0.65,0,0.05),Vector3(5.0,0,0),Vector3.ZERO,Vector3(0,0,-2.0),Vector3.FORWARD,Vector3(0,0,-1.10)),"late side impact without playable ball is an offence")
	check(not Flow.late_duel(Vector3(-0.65,0,0.05),Vector3(2,0,-2),Vector3.ZERO,Vector3(0,0,-2),Vector3.FORWARD,Vector3(0,0,-1.10)),"parallel low impact contact not an offence")
	check(not Flow.late_duel(Vector3(-0.65,0,0.05),Vector3(5.0,0,0),Vector3.ZERO,Vector3(0,0,-2.0),Vector3.FORWARD,Vector3(-0.20,0,-0.1)),"ball available at impact means no automatic foul")
	check(not Flow.late_duel(Vector3(-0.65,0,0.05),Vector3(5.0,0,0),Vector3.ZERO,Vector3(0,0,-2.0),Vector3.FORWARD,Vector3(0,1.5,-1.10)),"airborne unrelated ball excluded")
	check(Flow.shot_contact(Vector3(0.35,0.12,0.32),Vector3.FORWARD*25,Vector3.ZERO,Vector3.ZERO,0.01667)!=Vector3.ZERO,"shot path crosses actual central boot radius")
	check(Flow.shot_contact(Vector3(1.2,0.12,0.32),Vector3.FORWARD*25,Vector3.ZERO,Vector3.ZERO,0.01667)==Vector3.ZERO,"near miss cannot reflect")
	check(Flow.shot_contact(Vector3(0.35,1.2,0.32),Vector3.FORWARD*25,Vector3.ZERO,Vector3.ZERO,0.01667)==Vector3.ZERO,"shot above boot reach cannot reflect")
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	arrange(m)
	var passer=m.players[1] if m.players[1]!=m.user else m.players[2]
	var runner=m.players[3]
	if runner==m.user: runner=m.players[4]
	var defender=m.players[11]
	m.players[21].position=Vector3(0,0.02,-50.5)
	m.players[20].position=Vector3(8,0.02,-28)
	passer.position=Vector3(0,0.02,-16)
	runner.position=Vector3(3,0.02,-27.8)
	m.reset_ball(Vector3(0,0.12,-16.6))
	m.cooldown=0.0
	m.carrier=passer
	check(m.kick(passer,Vector3(3,0,-33),20.0,0.12,0,"pass",runner),"real pass released at runner")
	check(not m.flagged.has(runner),"onside position at kick snapshot")
	runner.position.z=-30.0
	check(not m.flagged.has(runner),"later movement cannot retroactively create offside")
	m.reset_ball(Vector3(0,0.12,-16.6))
	m.cooldown=0.0
	m.cooldown=0
	m.carrier=passer
	check(m.kick(passer,Vector3(3,0,-33),20.0,0.12,0,"pass",runner) and m.flagged.has(runner),"actual offside at release snapshot flags receiver")
	arrange(m)
	passer.position=Vector3(0.35,0.02,-28.0)
	defender.position=Vector3(0,0.02,-30.0)
	m.reset_ball(Vector3(0.35,0.12,-28.6))
	m.cooldown=0.0
	m.carrier=passer
	m.ball.freeze=false
	check(m.kick(passer,Vector3(0.35,0,-52.5),27.0,0.0,0,"shot"),"real central shot starts")
	for i in range(40):
		await physics_frame
		m.update_carrier(1.0/60.0)
		if m.diagnostic_counts.shot_deflections[1]>0: break
	check(m.diagnostic_counts.shot_deflections[1]==1 and m.last_touch==1 and m.shot_summary.get("result")=="blocked","live swept shot contact changes physical velocity and last touch")
	check(m.restart=="" and m.score==[0,0],"shot contact did not fabricate boundary, goal or foul")
	arrange(m)
	passer.position=Vector3(0,0.02,0)
	passer.velocity=Vector3(0,0,-2)
	passer.facing=Vector3.FORWARD
	defender.position=Vector3(-0.65,0.02,0.05)
	defender.velocity=Vector3(5,0,0)
	m.reset_ball(Vector3(0,0.12,-1.10))
	m.carrier=passer
	m.claim_lock=0
	m.held_time=1.0
	m._physics_process(1.0/60.0)
	check(m.restart=="Serbest vuruş" and m.diagnostic_counts.late_duel_fouls[1]==1,"actual late body contact awards free kick via match referee")
	m.queue_free()
	await process_frame
	print("FLOW_BALANCE ",checks-failures,"/",checks)
	quit(1 if failures else 0)
