extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CORNER_DIRECT_RETURN_019 ",label)
	else:
		failures+=1
		push_error("FAIL CORNER_DIRECT_RETURN_019 "+label)

func side_case(m:Node3D,team:int,flank:float)->void:
	var forward:float=-1.0 if team==0 else 1.0
	m.stop_play("Korner",team,Vector3(flank*33.9,0,forward*52.4))
	m.resume_play(7.0)
	check(m.restart=="" and m.last_ai_corner_team==team,"actual first AI corner delivery")
	await physics_frame
	check(m.ball.linear_velocity.y>3.0,"first corner has physical flight")
	for p in m.players:
		p.position=Vector3(-flank*23.0,0.02,-forward*20.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	var attacker:CharacterBody3D=m.players[1 if team==0 else 12]
	var defender:CharacterBody3D=m.players[11 if team==0 else 0]
	attacker.position=Vector3(flank*16.0,0.02,forward*51.50)
	attacker.facing=Vector3.LEFT*flank
	defender.position=Vector3(flank*14.0,0.02,forward*51.15)
	m.reset_ball(Vector3(flank*15.5,0.12,forward*51.5))
	m.restart=""
	m.ball.freeze=false
	m.carrier=attacker
	m.cooldown=0.0
	m.clock+=0.8
	var previous_shots:int=m.match_shots[team]
	var previous_corner:int=m.diagnostic_counts.corner_awarded[team]
	var previous_block:int=m.diagnostic_counts.boundary_blocks[1-team]
	# Physical glancing pass clearance copied from authoritative boundary
	# fixtures. Crucially this is not a shot; there is no shot-summary event.
	check(m.kick(attacker,Vector3(0,0,forward*51.5),16.0,0.0,0.0,"pass"),"actual lateral delivery before direct clearance")
	for f in range(80):
		await physics_frame
		m.clock+=DT
		m.update_carrier(DT)
		m.boundary()
		if m.restart!="": break
	check(m.diagnostic_counts.boundary_blocks[1-team]==previous_block+1 and m.match_shots[team]==previous_shots,"actual defending boot blocks pass, no shot fabricated")
	check(m.restart=="Korner" and m.taker.team==team and m.diagnostic_counts.corner_awarded[team]==previous_corner+1,"real second corner remains awarded")
	var plan:Dictionary=m.restart_plan(false)
	check(m.corner_retry and plan.get("mode","")=="short_corner" and plan.receiver==m.corner_short_receiver,"directly cleared prior corner also activates safe variation")
	var receiver:CharacterBody3D=m.corner_short_receiver
	m.resume_play(7.0)
	check(m.restart=="" and m.intended_receiver==receiver and m.ground_pass_active,"short delivery physically released toward real teammate")
	var received:=false
	for f in range(100):
		await physics_frame
		m.update_carrier(DT)
		if m.carrier!=null:
			received=m.carrier==receiver
			break
	check(received and m.diagnostic_counts.corner_awarded[team]==previous_corner+1 and m.match_shots[team]==previous_shots,"actual receipt without changing corner or shot counters")
	m.stop_play("Santra",1-team,Vector3.ZERO)

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for f in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	await side_case(m,0,1.0)
	await side_case(m,1,-1.0)
	m.queue_free()
	await process_frame
	print("CORNER_DIRECT_RETURN_019 %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
