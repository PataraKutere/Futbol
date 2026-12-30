extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Tuning=preload("res://scripts/match_tuning.gd")
var failures:=0
var checks:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS AI_AERIAL ",label)
	else:
		failures+=1
		push_error("FAIL AI_AERIAL "+label)
func place(m:Node3D,p:CharacterBody3D,z:float,height:float,gap:float,incoming:Vector3)->void:
	for q in m.active_roster:
		q.position=Vector3(-28.0 if q.jersey_number%2==0 else 28.0,0.02,15.0)
		q.velocity=Vector3.ZERO
		q.clear_tackle()
		q.header_time=0.0
		q.header_lock=0.0
		q.jump_height=0.0
		q.stamina=1.0
	m.restart=""
	m.finished=false
	m.reset_ball(Vector3(0,height,z-gap))
	m.ball.freeze=false
	m.ball.linear_velocity=incoming
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	p.position=Vector3(0,0.02,z)
	p.facing=Vector3.FORWARD
	p.rig.rotation.y=0.0
	var keeper:CharacterBody3D=m.team_keeper(1)
	keeper.position=Vector3(0,0.02,-47.0)
	m.carrier=null
	m.flagged.clear()
	m.pending_kick.clear()
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	var shooter:CharacterBody3D=m.players[3]
	place(m,shooter,-36.0,0.12,0.56,Vector3.ZERO)
	m.carrier=shooter
	m.held_by=shooter
	m.held_time=1.0
	var old_shots:int=m.match_shots[0]
	m.team_step(1.0/60.0)
	check(not m.pending_kick.is_empty() and m.pending_kick.actor==shooter and m.pending_kick.kind=="shot" and m.pending_kick.loft>2.4,"real AI chooses raised shot from balanced position versus advancing keeper")
	for i in range(6): m.advance_kick_windup()
	await physics_frame
	check(m.match_shots[0]==old_shots+1 and m.diagnostic_counts.ai_air_shots[0]==1 and m.active_shot.style=="YÜKSEK","actual contact records raised technique once, not shot intent")
	check(m.ball.linear_velocity.y>2.5 and m.ball.linear_velocity.z< -15.0,"physical launch has upward and goalward velocity")
	var crossing_height:float=-1.0
	for i in range(100):
		await physics_frame
		if m.ball.position.z< -52.35:
			crossing_height=m.ball.position.y
			break
	check(crossing_height>0.75 and crossing_height<2.23,"real Godot shot reaches goal line above grass and below bar: "+str(crossing_height))
	place(m,shooter,-49.0,0.12,0.5,Vector3.ZERO)
	check(is_equal_approx(m.ai_shot_loft(shooter,Vector3(2,0,-52.5)),Tuning.SHOT_AI_LOFT),"close-range geometry retains original low shot")
	place(m,shooter,-38.0,0.77,0.45,Vector3(0.5,-1.9,-2.0))
	m.intended_receiver=shooter
	m.receive_window=1.0
	m.pass_awaited=true
	m.last_pass_side=0
	old_shots=m.match_shots[0]
	m.update_carrier(1.0/60.0)
	await physics_frame
	check(m.match_shots[0]==old_shots+1 and m.diagnostic_counts.ai_volleys[0]==1 and m.active_shot.style=="VOLE","actual reachable incoming aerial pass volley before chest trap")
	check(m.ball.linear_velocity.z< -14.0 and m.ball.linear_velocity.y>0.5 and shooter.technique=="VOLE","volley impulse and authored animation correspond")
	check(absf(shooter.impact_foot.distance_to(shooter.impact_target)-0.11)<0.02,"volley boot touches actual ball surface within 2 cm")
	place(m,shooter,-38.0,1.35,0.45,Vector3(0,-1.9,-2.0))
	old_shots=m.match_shots[0]
	check(not m.try_ai_volley(shooter) and m.match_shots[0]==old_shots,"torso-height miss cannot become a foot volley")
	place(m,shooter,-38.0,0.77,1.70,Vector3(0,-1.9,-2.0))
	check(not m.try_ai_volley(shooter),"distant airborne ball cannot be volleyed")
	place(m,shooter,-38.0,0.77,0.45,Vector3(0,1.9,-2.0))
	check(not m.try_ai_volley(shooter),"rising ball not treated as incoming descending volley")
	place(m,shooter,-38.0,0.77,0.45,Vector3(0,-1.9,-2.0))
	m.flagged.append(shooter)
	old_shots=m.match_shots[0]
	check(m.try_ai_volley(shooter) and m.restart=="Ofsayt" and m.match_shots[0]==old_shots,"actual offside aerial involvement awards indirect free kick, no shot")
	place(m,shooter,-36.0,2.46,0.12,Vector3(0,-0.55,0))
	m.intended_receiver=shooter
	m.receive_window=1.0
	m.pass_awaited=true
	m.last_pass_side=0
	old_shots=m.match_shots[0]
	m.team_step(1.0/60.0)
	check(shooter.header_time>0.0 and m.match_shots[0]==old_shots,"AI predicts reachable head-height intercept and begins ballistic jump; no instant strike")
	for i in range(33):
		await physics_frame
		m.team_step(1.0/60.0)
		if m.match_shots[0]>old_shots: break
	await physics_frame
	check(m.match_shots[0]==old_shots+1 and m.diagnostic_counts.ai_header_shots[0]==1 and shooter.header_resolved and m.ball.linear_velocity.z< -5.0,"AI jump connects to actual descending ball and produces real header shot")
	check(not m.resolve_header(shooter),"same header cannot score or contact twice")
	m.queue_free()
	await process_frame
	print("AI_AERIAL_0145 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
