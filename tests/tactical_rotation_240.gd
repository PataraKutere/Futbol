extends SceneTree
## All decisions integrated through actual 11v11 team_step. Fixture state
## only, normal CharacterBody movement and existing physical ball ownership.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Rotation=preload("res://scripts/attacking_rotation.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("TACTICAL_240 "+label)
func isolate()->void:
	m.restart=""
	m.reset_ball(Vector3(0,0.12,0))
	m.ball.freeze=true
	m.restart=""
	m.cooldown=100
	m.request=0
	m.flagged.clear()
	m.tactic_profiles.assign(["SHORT_PASS","PRESS"])
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-30.0 if i%2==0 else 30.0,0.02,35.0 if p.team==0 else -39.0)
		p.velocity=Vector3.ZERO
		p.facing=Vector3.FORWARD if p.team==0 else Vector3.BACK
		p.stamina=1.0
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.header_time=0.0
		p.clear_directional_turn()
	m.ai_targets.clear()
	m.reset_tactical_play()
	m.tactical_plan_tick=-100
	m.clock=22.0
	m.ai_tick=11
func tick()->void:
	await physics_frame
	m.clock+=DT
	m.team_step(DT)
func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	m.diagnostics_enabled=true
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	isolate()
	var wing:CharacterBody3D=m.players[2]
	var interior:CharacterBody3D=m.players[4]
	var carrier:CharacterBody3D=m.user
	carrier.position=Vector3(14,0.02,-12)
	carrier.velocity=Vector3(0,0,-3)
	wing.position=Vector3(22,0.02,-12)
	interior.position=Vector3(11,0.02,-9)
	m.players[13].position=Vector3(-24,0.02,-38)
	m.players[17].position=Vector3(24,0.02,-36)
	m.ball.position=Vector3(14,0.12,-12.65)
	m.carrier=carrier
	m.held_by=carrier
	m.held_time=0.7
	var home_wing:Vector3=wing.home
	var home_interior:Vector3=interior.home
	var start_wing:Vector3=wing.position
	var start_interior:Vector3=interior.position
	var user_start:Vector3=carrier.position
	var ball_start:Vector3=m.ball.position
	await tick()
	var plan:Dictionary=m.tactical_rotation.duplicate()
	check(plan.size()==2 and plan.has(wing) and plan.has(interior),"genuine flank pair allocated, no other players moved by role swap")
	if plan.has(wing) and plan.has(interior):
		var inside:=Vector3(plan[wing])
		var width:=Vector3(plan[interior])
		check(inside.x<start_wing.x-5.0 and inside.z<start_wing.z-2.0,"wing commits inward-forward diagonal")
		check(width.x>start_interior.x+4.0 and width.distance_to(inside)>8.0,"interior fills wide lane with separate passing angle")
		check(inside.z>=-m.offside_line(0)+0.35 and width.z>=-m.offside_line(0)+0.35,"both assigned legal destinations")
		check(Vector3(m.ai_targets[m.players.find(wing)]).distance_to(inside)<0.06 and Vector3(m.ai_targets[m.players.find(interior)]).distance_to(width)<0.06,"production team_step obeys coordinated assignments")
		for i in 24: await tick()
		check(wing.position.x<start_wing.x-0.45 and wing.position.z<start_wing.z-0.45 and interior.position.x>start_interior.x+0.45,"both actual character bodies move in opposite lateral directions")
		check(m.tactical_rotation==plan,"stable pair and targets across short commitment")
		var route:=Vector3(plan[wing])-wing.position
		var lead:=wing.position+route.normalized()*1.6
		check(m.rotation_pass_bonus(carrier,wing,lead,0.15,4.0,0.2)>0.0,"safe attainable lead into actual diagonal run preferred")
		check(m.rotation_pass_bonus(carrier,wing,lead,0.55,4.0,0.2)==0.0 and m.rotation_pass_bonus(carrier,wing,lead,0.15,4.0,-0.2)==0.0,"no preference for intercepted or unreachable route")
		check(m.rotation_pass_bonus(carrier,wing,wing.position-route.normalized(),0.15,4.0,0.2)==0.0,"no preference for pass behind moving teammate")
		check(wing.home==home_wing and interior.home==home_interior and m.user.position==user_start and m.ball.position.distance_to(ball_start)<0.001,"formation slots, manual actor and ball unchanged")
		check(m.diagnostic_counts.coordinated_rotation_assignments[0]==1,"one coordinated opportunity, not per-frame counter")
	m.carrier=m.players[12]
	await tick()
	check(m.tactical_rotation.is_empty(),"turnover abandons attacking pair")
	m.reset_ball(Vector3(0,0.12,0))
	check(m.tactical_rotation.is_empty() and m.tactical_screen_plan.is_empty(),"restart clears tactical transient state")
	# Goal-side screen: leave the closer rear teammate available for the
	# block, choose an attainable station between the carrier and outlet.
	isolate()
	var opponent:CharacterBody3D=m.players[12]
	var primary:CharacterBody3D=m.players[7]
	var rear:CharacterBody3D=m.players[3]
	var cover:CharacterBody3D=m.players[8]
	var threat:CharacterBody3D=m.players[13]
	opponent.position=Vector3(8,0.02,10)
	opponent.velocity=Vector3(0,0,2.2)
	opponent.facing=Vector3.BACK
	primary.position=Vector3(8,0.02,11.4)
	rear.position=Vector3(8,0.02,8.4)
	cover.position=Vector3(4,0.02,14.0)
	threat.position=Vector3(0,0.02,18.0)
	m.ball.position=Vector3(8,0.12,10.65)
	m.carrier=opponent
	m.held_by=opponent
	m.held_time=0.75
	var cover_start:Vector3=cover.position
	await tick()
	var screen:Dictionary=m.tactical_screen_plan.duplicate()
	check(screen.get("actor")==cover,"attainable goal-side cover beats closer player behind carrier")
	if screen.has("point"):
		var point:=Vector3(screen.point)
		check(point.z>opponent.position.z+2.8 and point.x<opponent.position.x,"screen occupies actual forward passing corridor")
		check(Vector3(m.ai_targets[m.players.find(cover)]).distance_to(point)<0.06,"actual defensive movement target equals screen")
		check(not m.tactical_marks.has(primary) and not m.tactical_marks.has(cover) and not m.tactical_marks.has(m.user),"presser cover and manual actor remain excluded from marks")
		var start_gap:=cover_start.distance_to(point)
		for i in 18: await tick()
		check(cover.position.distance_to(point)<start_gap-0.15,"cover physically moves into screen")
		check(m.tactical_screen_plan.get("actor")==cover,"cover does not thrash between nearby defenders")
	# A real moving attacker and actual ball must still have normal ownership.
	check(m.carrier==opponent and m.ball.freeze,"coverage never awards synthetic possession")
	print("TACTICAL_ROTATION_240 ",checks-failures,"/",checks)
	m.queue_free()
	await process_frame
	quit(failures)
