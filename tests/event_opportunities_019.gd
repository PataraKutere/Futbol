extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS EVENT_OPPORTUNITIES_019 ",label)
	else:
		failures+=1
		push_error("FAIL EVENT_OPPORTUNITIES_019 "+label)

func clear_field(m:Node3D,team:int)->void:
	m.restart=""
	m.ball.freeze=false
	m.finished=false
	m.request=0.0
	m.controls.clear_input()
	m.controls.clear_actions()
	var forward:float=-1.0 if team==0 else 1.0
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-23.0+float(i%5)*3.0,0.02,-forward*(18.0+float(i%9)*2.0))
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.stamina=1.0

func switch_fixture(m:Node3D,team:int,flank:float)->void:
	clear_field(m,team)
	var forward:float=-1.0 if team==0 else 1.0
	var passer:CharacterBody3D=m.players[1 if team==0 else 12]
	var receiver:CharacterBody3D=m.players[2 if team==0 else 13]
	var blocker:CharacterBody3D=m.players[11 if team==0 else 0]
	var deep_a:CharacterBody3D=m.players[20 if team==0 else 9]
	var deep_b:CharacterBody3D=m.players[21 if team==0 else 10]
	passer.position=Vector3(0,0.02,forward*12.0)
	passer.facing=Vector3(0,0,forward)
	receiver.position=Vector3(flank*28.0,0.02,forward*17.0)
	deep_a.position=Vector3(-flank*25.0,0.02,forward*35.0)
	deep_b.position=Vector3(-flank*25.0,0.02,forward*48.0)
	blocker.position=Vector3(-flank*1.8,0.02,forward*12.0)
	m.reset_ball(passer.position+Vector3(0,0.10,forward*0.65))
	m.carrier=passer
	m.cooldown=0.0
	m.held_time=1.4
	var before_switch:int=m.diagnostic_counts.wide_switches[team]
	var before_outlet:int=m.diagnostic_counts.wide_outlets[team]
	var before_pass:int=m.match_passes[team]
	var before_complete:int=m.match_pass_completed[team]
	var accepted:bool=m.try_wide_outlet(passer,forward)
	check(accepted and m.pending_kick.get("receiver")==receiver and m.pending_kick.get("event")=="wide_switches","safe longer real central-to-wide outlet selected")
	if accepted:
		var distance:float=m.flat(m.pending_kick.target-m.ball.position).length()
		check(distance>26.0 and distance<=34.0,"switch is new attainable distance range")
		for tick in range(4): m.advance_kick_windup()
		check(m.diagnostic_counts.wide_switches[team]==before_switch+1 and m.diagnostic_counts.wide_outlets[team]==before_outlet+1 and m.match_passes[team]==before_pass+1,"only actual kick counts extended ordinary outlet")
		for tick in range(180):
			await physics_frame
			m.update_carrier(DT)
			if m.carrier!=null or m.restart!="": break
		check(m.carrier==receiver and m.match_pass_completed[team]==before_complete+1,"actual physical long switch arrives at intended teammate")
	else: check(false,"switch physically reaches receiver")
	clear_field(m,team)
	passer.position=Vector3(0,0.02,forward*12.0)
	passer.facing=Vector3(0,0,forward)
	receiver.position=Vector3(flank*28.0,0.02,forward*17.0)
	deep_a.position=Vector3(-flank*25.0,0.02,forward*35.0)
	deep_b.position=Vector3(-flank*25.0,0.02,forward*48.0)
	blocker.position=Vector3(flank*14.0,0.02,forward*14.8)
	m.players[12 if team==0 else 1].position=Vector3(-flank*1.8,0.02,forward*12.0)
	m.reset_ball(passer.position+Vector3(0,0.10,forward*0.65))
	m.carrier=passer
	m.cooldown=0.0
	m.held_time=1.4
	check(not m.try_wide_outlet(passer,forward) and m.pending_kick.is_empty(),"blocked long switch is never selected")
	# The longer switch may not displace an already viable ordinary wide
	# outlet, even when the deeper runner looks appealing.
	blocker.position=Vector3(-flank*18.0,0.02,forward*10.0)
	var short_mate:CharacterBody3D=m.players[3 if team==0 else 14]
	short_mate.position=Vector3(flank*24.5,0.02,forward*15.5)
	check(m.try_wide_outlet(passer,forward) and m.pending_kick.get("receiver")==short_mate and m.pending_kick.get("event")=="wide_outlets","ordinary safe outlet keeps priority over longer fallback")
	m.cancel_kick_windup()

func run_fixture(m:Node3D)->void:
	clear_field(m,0)
	var runner:CharacterBody3D=m.players[1]
	var defender:CharacterBody3D=m.players[11]
	var keeper:CharacterBody3D=m.players[21]
	m.user.position=Vector3(0,0.02,-19.0)
	m.user.facing=Vector3.FORWARD
	runner.position=Vector3(-3,0.02,-32.9)
	runner.facing=Vector3.FORWARD
	runner.velocity=Vector3.FORWARD*4.4
	defender.position=Vector3(22,0.02,-35.0)
	keeper.position=Vector3(22,0.02,-49.0)
	m.reset_ball(Vector3(0,0.12,-19.65))
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=0.80
	m.cooldown=10.0
	m.clock=10.0
	m.ai_tick=5
	var initial:=runner.position
	var before_starts:int=m.diagnostic_counts.event_depth_run_starts[0]
	var before_frames:int=m.diagnostic_counts.event_depth_run_frames[0]
	var before_offside:int=m.diagnostic_counts.offside_calls[0]
	check(not m.likely_offside(runner,0),"runner legally onside at commitment")
	m.team_step(DT)
	check(m.event_depth_runner==runner and m.event_depth_point.z< -35.0 and m.diagnostic_counts.event_depth_run_starts[0]==before_starts+1,"one physical near-line runner has a timed target, beyond original clamp")
	var peak:=-runner.position.z
	for tick in range(55):
		await physics_frame
		m.clock+=DT
		m.team_step(DT)
		peak=maxf(peak,-runner.position.z)
	print("DEPTH_RUN_PEAK ",peak," near_frames=",m.diagnostic_counts.event_depth_run_near_frames[0]," beyond_frames=",m.diagnostic_counts.event_depth_run_beyond_frames[0])
	check(peak> -initial.z+2.0 and m.diagnostic_counts.event_depth_run_frames[0]>before_frames,"player physically advances rather than just a tactical label")
	check(peak>35.05 and m.diagnostic_counts.event_depth_run_beyond_frames[0]>0,"real timed motion can challenge second-last defender line")
	check(m.diagnostic_counts.offside_calls[0]==before_offside and m.restart=="","being beyond line without actual involvement never creates a whistle")
	check(m.diagnostic_counts.event_depth_run_starts[0]==before_starts+1,"same possession cannot repeatedly start timed run")
	check(m.user.position.distance_to(Vector3(0,0.02,-19.0))<0.15,"manual carrier never driven by timed-run assist")
	m.reset_ball(Vector3(0,0.12,0))
	check(not is_instance_valid(m.event_depth_runner) and not m.event_depth_used,"reset discards previous run")

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for f in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	await switch_fixture(m,0,1.0)
	await switch_fixture(m,1,-1.0)
	await run_fixture(m)
	m.queue_free()
	await process_frame
	print("EVENT_OPPORTUNITIES_019 %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
