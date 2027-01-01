extends SceneTree
# Controlled match scenes exercise the real planning, timed kick, physical
# flight, receiving contact and teammate motion path against live geometry.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const AI=preload("res://scripts/team_tactical_ai.gd")
const DT:=1.0/60.0
var checks:=0
var failed:=0
var m
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS TEAM_IDENTITY ",label)
	else:
		failed+=1
		push_error("TEAM_IDENTITY "+label)
func fixture(style:String,receiver_at:Vector3)->void:
	m.restart=""
	m.reset_ball(Vector3(0,0.12,-10.65))
	m.ball.freeze=false
	m.tactic_profiles.assign([style,"BALANCED"])
	m.clock=20.0
	m.half=false
	m.cooldown=0
	m.touch_delay=0
	m.claim_lock=0
	m.request=0
	m.flagged.clear()
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(28.0 if i%2==0 else -28.0,0.02,40.0 if p.team==0 else -43.0+(i%3)*2.0)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.signal_time=0.0
	m.players[1].position=Vector3(0,0.02,-10)
	m.players[1].facing=Vector3.FORWARD
	m.players[2].position=receiver_at
	m.players[2].facing=Vector3.FORWARD
	m.carrier=m.players[1]
	m.held_by=m.carrier
	m.held_time=1.2
	m.ai_targets.clear()
	m.tactical_plan_tick=-100
func tick_live()->void:
	await physics_frame
	m.clock+=DT
	m.cooldown=maxf(0.0,m.cooldown-DT)
	m.update_carrier(DT)
	m.advance_kick_windup()
	m.team_step(DT)
func run()->void:
	# The actual career entry chooses the opponent/club identity independent
	# of how much the manager likes the controlled athlete.
	Career.current=Career.fresh()
	Career.current.club="anadolu"
	Career.current.trust=12
	Career.session={"kind":"league","club":"anadolu","opponent":"marti"}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	m.diagnostics_enabled=true
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	check(m.tactic_profiles==["SHORT_PASS","COUNTER"],"career entry assigns fixed identities to real clubs")
	check(m.team_identity_name(0)=="Kısa pas" and m.team_identity_name(1)=="Kontra atak" and AI.identity_for("yildirim")=="PRESS","distinct identity labels")
	var snap:Dictionary=m.match_resume_snapshot()
	check(snap.tactics==["SHORT_PASS","COUNTER"],"match resume persists the identities")
	check(AI.passing_preference("SHORT_PASS",9,3,0.1,false)>AI.passing_preference("SHORT_PASS",24,3,0.1,false),"short pass favors genuine short connected lanes")
	check(AI.passing_preference("COUNTER",20,14,0.2,true)>AI.passing_preference("COUNTER",20,14,0.2,false),"counter preference activates only on regain")
	check(m.TACTICS.PRESS.depth>m.TACTICS.COUNTER.depth and m.TACTICS.PRESS.screen<m.TACTICS.COUNTER.screen,"high press holds a higher and tighter shape")
	# Short pass: policy selects an actual eligible teammate, releases the
	# normal rolling ball, and records the action only at physical contact.
	fixture("SHORT_PASS",Vector3(8,0.02,-13))
	await physics_frame
	var passer:CharacterBody3D=m.players[1]
	var relay:CharacterBody3D=m.players[2]
	check(m.try_identity_outlet(passer,-1),"short-pass team selects a safe 4-15.5m outlet")
	check(m.diagnostic_counts.ai_short_passes[0]==0 and m.pending_kick.receiver==relay,"scheduled short pass is not counted before contact")
	for i in range(4): m.advance_kick_windup()
	check(m.diagnostic_counts.ai_short_passes[0]==1 and m.intended_receiver==relay,"normal windup physically releases short pass")
	for i in range(20): await physics_frame
	check(m.ball.position.x>1.0 and m.ball.linear_velocity.x>1.0,"short-pass ball really travels into selected lane")
	# Actual controlled-ball team changes, not loose transitions, trigger a
	# counter; use two different player bodies in the production scene.
	fixture("COUNTER",Vector3(0,0.02,-28))
	await physics_frame
	m.carrier=m.players[12]
	m.update_tactical_play()
	m.carrier=null
	m.update_tactical_play()
	check(not m.counter_active(0),"loose ball alone is not a regain")
	m.carrier=passer
	m.held_time=0.8
	m.update_tactical_play()
	check(m.counter_active(0) and m.diagnostic_counts.ai_counter_regains[0]==1,"opponent-to-team control starts a bounded counter window")
	check(m.try_identity_outlet(passer,-1),"counter selects the open forward outlet")
	for i in range(4): m.advance_kick_windup()
	check(m.intended_receiver==relay and m.diagnostic_counts.ai_counter_passes[0]==1,"counter is a real released forward pass")
	m.reset_ball(Vector3(0,0.12,0))
	check(not m.counter_active(0),"restart clears counter window")
	# An open teammate signals, but manual control and the ball do not move
	# because of this signal. It must not be repeated each physics frame.
	fixture("PRESS",Vector3(8,0.02,-12))
	await physics_frame
	m.carrier=m.user
	m.user.position=passer.position
	passer.position=Vector3(-25,0.02,31)
	m.held_time=0.60
	var user_start:Vector3=m.user.position
	var user_velocity:Vector3=m.user.velocity
	var ball_start:Vector3=m.ball.position
	m.update_tactical_play()
	check(m.tactical_call==relay and relay.signal_time>0.0 and m.diagnostic_counts.ai_support_calls[0]>=1,"open teammate raises a natural pass-request signal")
	var call_count:int=m.diagnostic_counts.ai_support_calls[0]
	m.update_tactical_play()
	check(m.diagnostic_counts.ai_support_calls[0]==call_count and m.carrier==m.user and m.ball.position==ball_start and m.user.position==user_start and m.user.velocity==user_velocity,"request rate limited and never forces manual input or a pass")
	# User's actual call is honored for an available, safe recipient, not
	# when a fresh defender physically occupies the passing lane.
	fixture("PRESS",Vector3(22,0.02,-22))
	m.user.position=Vector3(8,0.02,-15)
	m.user.velocity=Vector3.ZERO
	m.players[12].position=Vector3(4,0.02,-12.8)
	await physics_frame
	m.request=1.25
	check(not m.try_requested_pass(passer) and m.pending_kick.is_empty(),"user request cannot force a blocked pass")
	m.players[12].position=Vector3(-28,0.02,-40)
	await physics_frame
	check(m.try_requested_pass(passer) and m.pending_kick.receiver==m.user and m.request>0.0,"safe user request schedules the actual intended receiver")
	for i in range(4): m.advance_kick_windup()
	check(m.intended_receiver==m.user and m.request==0.0 and m.route_receive_target.is_finite(),"request consumed only on real timed pass release")
	# A real one-two, started by a moving AI player and completed through
	# the ordinary physics and reception hooks. No teleport after fixture.
	fixture("SHORT_PASS",Vector3(6,0.02,-11))
	await physics_frame
	passer.velocity=Vector3(0,0,-3.2)
	check(m.kick(passer,relay.position,m.ground_speed_to(relay.position,passer.skill("pass")),0.12,0.0,"pass",relay,false,true),"moving player executes first physical wall pass")
	check(m.tactical_wall.get("phase","")=="outgoing","genuine short exchange creates a potential wall run")
	var saw_run:=false
	var saw_relay:=false
	var returned:=false
	var station:=Vector3.INF
	var retained_frames:=0
	for tick in range(200):
		await tick_live()
		if m.ai_targets.has(m.players.find(passer)) and not m.tactical_wall.is_empty() and m.tactical_wall.phase=="outgoing":
			var target:Vector3=m.ai_targets[m.players.find(passer)]
			if target.z<passer.position.z-1.0: saw_run=true
			if not station.is_finite(): station=target
			elif station.distance_to(target)<0.02: retained_frames+=1
		if m.tactical_wall.get("phase","")=="received": saw_relay=true
		if m.diagnostic_counts.ai_wall_completions[0]>0:
			returned=true
			break
	check(saw_run,"off-ball original passer actually runs into a forward return lane")
	check(retained_frames>=8,"clear committed return station remains fixed during actual pass flight")
	check(saw_relay,"physical first receiving contact activates wall return")
	check(returned and m.diagnostic_counts.ai_wall_returns[0]==1,"relay physically returns the ball and actual reception completes one-two")
	# Same fixture with opponent control must not preserve a return plan.
	m.reset_ball(Vector3(0,0.12,0))
	check(m.tactical_wall.is_empty() and m.tactical_call==null,"restart removes wall and request state")
	m.queue_free()
	await process_frame
	Career.session={}
	Career.current={}
	print("TEAM_IDENTITY_0142 ",checks-failed,"/",checks)
	quit(0 if failed==0 else 1)
