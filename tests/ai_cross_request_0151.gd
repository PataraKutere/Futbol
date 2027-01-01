extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS AI_CROSS ",label)
	else:
		failed+=1
		push_error("AI_CROSS "+label)
func arrange()->void:
	m.restart=""
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.clock=30.0
	m.request=0.0
	m.cross_request=false
	m.through_request=false
	m.flagged.clear()
	m.ai_air_decision_tick=-100
	m.cancel_kick_windup()
	m.held_time=1.5
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-31.0 if i%2==0 else 31.0,0.02,39.0 if p.team==0 else -48.0)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.clear_tackle()
		p.anim_bridge.clear()
		p.header_time=0.0
func carrier_at(p:CharacterBody3D,at:Vector3,heading:Vector3)->void:
	p.position=at
	p.facing=heading
	m.reset_ball(at+heading*0.53+Vector3.UP*0.12)
	m.ball.freeze=false
	m.cooldown=0.0
	m.carrier=p
	m.held_by=p
	m.held_time=1.5
func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(4): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	# The user explicitly asks for a lofted ball in real match input.
	arrange()
	var passer:CharacterBody3D=m.players[2]
	carrier_at(passer,Vector3(24,0.02,-26),Vector3.LEFT)
	m.user.position=Vector3(5,0.02,-36)
	m.user.facing=Vector3.RIGHT
	await physics_frame
	var plan:Dictionary=m.ai_aerial_plan(passer,m.user,true)
	check(not plan.is_empty() and plan.aim.distance_to(Vector3(5,0,-36))<0.2,"valid requested cross targets actual teammate rather than goal")
	m.controls.actions.append("ORTA İSTE")
	m._physics_process(DT)
	check(m.cross_request and m.request>0.0,"live action stores distinct cross intent")
	check(not m.try_requested_pass(passer),"cross intent cannot silently trigger ground request")
	var requested:bool=m.pending_kick.get("event","")=="ai_requested_crosses"
	check(requested,"team AI schedules requested cross via actual match tick")
	for i in range(6):
		await physics_frame
		m.advance_kick_windup()
	check(m.intended_receiver==m.user and not m.ground_pass_active and m.aerial_route_active and m.diagnostic_counts.ai_requested_crosses[0]==1,"one real lofted release retains requested recipient and flight route")
	check(m.request==0.0 and not m.cross_request and m.restart=="","request consumed only at actual release; no fabricated stoppage")
	var peak:=0.0
	var near:=INF
	var physically_received:=false
	for i in range(170):
		await physics_frame
		peak=maxf(peak,m.ball.position.y)
		near=minf(near,m.flat(m.ball.position-m.user.position).length())
		m.update_carrier(DT)
		if m.carrier==m.user:
			physically_received=true
			break
	check(peak>2.0 and near<1.2,"requested ball flies in real arc and reaches recipient region: peak %.2f gap %.2f"%[peak,near])
	check(physically_received and m.diagnostic_counts.receiver_intended[0]>0,"actual receiving contact completes the cross, no possession assignment")
	# AI independently chooses to lift a pass over a real blocked ground lane.
	arrange()
	passer=m.players[3]
	carrier_at(passer,Vector3(0,0.02,0),Vector3.FORWARD)
	var runner:CharacterBody3D=m.players[4]
	runner.position=Vector3(0,0.02,-17)
	runner.velocity=Vector3.FORWARD*3.5
	runner.facing=Vector3.FORWARD
	m.players[11].position=Vector3(0,0.02,-7)
	m.players[12].position=Vector3(2,0.02,1.2)
	await physics_frame
	check(m.passing_risk(passer,m.ground_pass_aim(passer,runner))>=0.58,"physical defender blocks the rolling channel")
	plan=m.ai_aerial_plan(passer,runner)
	check(not plan.is_empty() and plan.landing.z<runner.position.z-2.0,"loft plan follows actual forward run")
	if plan.is_empty():
		print("DEBUG air plan empty, p ",passer.position," runner ",runner.position," vel ",runner.velocity)
	check(m.try_ai_aerial_pass(passer,-1),"ordinary AI can choose safe raised pass over blocked channel")
	for i in range(6):
		await physics_frame
		m.advance_kick_windup()
	check(m.intended_receiver==runner and m.diagnostic_counts.ai_aerial_passes[0]==1 and not m.ground_pass_active,"independent AI launches real raised pass")
	var landing:Vector3=m.route_receive_target
	var arrival:float=m.route_receive_remaining
	check(landing.is_finite() and arrival>1.2 and landing.z< -17.0,"AI receiver uses forecast actual flight destination")
	peak=0.0
	near=INF
	var done:=false
	for i in range(160):
		await physics_frame
		peak=maxf(peak,m.ball.position.y)
		near=minf(near,m.flat(m.ball.position-landing).length())
		m.update_carrier(DT)
		if m.carrier!=null:
			done=true
			break
		m.team_step(DT)
		if m.restart!="": break
	check(peak>2.0 and near<2.0,"AI raised pass physically travels over defender and into landing region, peak %.2f gap %.2f"%[peak,near])
	check(done and m.carrier==runner,"AI teammate reaches pass through its normal physical reception")
	# Unsafe/offside user request is never forced.
	arrange()
	passer=m.players[3]
	carrier_at(passer,Vector3(0,0.02,-20),Vector3.FORWARD)
	m.user.position=Vector3(0,0.02,-50)
	m.cross_request=true
	m.request=2.0
	check(m.likely_offside(m.user,0),"fixture user beyond legal release line")
	check(not m.try_requested_cross(passer) and m.pending_kick.is_empty(),"offside request declined; no forced possession")
	check(not m.try_requested_pass(passer),"declined aerial request does not become forced ground pass")
	m.cooldown=1.0
	m.carrier=m.players[11]
	m.team_step(DT)
	check(not m.cross_request and m.request==0.0,"opponent regain clears stale aerial request")
	# Balanced friendly matches used to defer valid ground requests until
	# a later discretionary distribution. Use the same live request path
	# as a career team without granting possession or bypassing risk.
	arrange()
	passer=m.players[3]
	carrier_at(passer,Vector3(0,0.02,6),Vector3.FORWARD)
	m.user.position=Vector3(0,0.02,-6)
	m.user.facing=Vector3.BACK
	m.tactic_profiles.assign(["BALANCED","BALANCED"])
	await physics_frame
	check(not m.career_match and not m.tactical_enabled(0),"ordinary balanced match fixture")
	m.controls.actions.append("İSTE")
	m._physics_process(DT)
	check(m.pending_kick.get("receiver")==m.user and m.pending_kick.get("ground",false),"balanced AI honors safe real user ground request")
	for i in range(5):
		await physics_frame
		m.advance_kick_windup()
	check(m.carrier==null and m.intended_receiver==m.user and m.ground_pass_active and m.request<=0.0,"request released through ordinary timed boot contact")
	var received:=false
	for i in range(150):
		await physics_frame
		m.update_carrier(DT)
		if m.carrier!=null:
			received=m.carrier==m.user
			break
	check(received,"normal user request ends in measured physical foot reception")
	arrange()
	passer=m.players[3]
	carrier_at(passer,Vector3(0,0.02,6),Vector3.FORWARD)
	m.user.position=Vector3(0,0.02,-6)
	m.players[12].position=Vector3(0.2,0.02,-6)
	m.request=1.25
	check(not m.try_requested_pass(passer) and m.pending_kick.is_empty(),"marked ground request rejected")
	m.carrier=m.players[12]
	m.cooldown=1.0
	m.team_step(DT)
	check(m.request==0.0,"opponent regain clears stale ground request")
	m.queue_free()
	await process_frame
	print("AI_CROSS_REQUEST_0151 ",checks-failed,"/",checks)
	quit(1 if failed>0 else 0)
