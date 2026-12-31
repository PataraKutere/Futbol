extends SceneTree
const DT:=1.0/60.0
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS EVENT_PRIORITY_PROBE_NEXT ",label)
	else:
		failures+=1
		push_error("FAIL EVENT_PRIORITY_PROBE_NEXT "+label)
func pressured_run_fixture(m:Node3D)->void:
	m.restart=""
	m.ball.freeze=false
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-23.0+float(i%5)*3.0,0.02,18.0+float(i%9)*2.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.stamina=1.0
	var runner:CharacterBody3D=m.players[1]
	var defender:CharacterBody3D=m.players[11]
	var keeper:CharacterBody3D=m.players[21]
	var press:CharacterBody3D=m.players[12]
	m.user.position=Vector3(0,0.02,-19.0)
	m.user.facing=Vector3.FORWARD
	runner.position=Vector3(-3,0.02,-32.9)
	runner.facing=Vector3.FORWARD
	runner.velocity=Vector3.FORWARD*4.4
	defender.position=Vector3(22,0.02,-35.0)
	keeper.position=Vector3(22,0.02,-49.0)
	press.position=Vector3(2.2,0.02,-19.0)
	m.reset_ball(Vector3(0,0.12,-19.65))
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=0.80
	m.cooldown=10.0
	m.clock=10.0
	m.ai_tick=5
	var frames:int=m.diagnostic_counts.event_depth_run_frames[0]
	m.team_step(DT)
	check(m.event_depth_runner==runner,"eligible forward commits while nearby carrier pressured")
	# Observation, not an inverted assertion that would freeze this defect.
	var observed_priority:bool=m.diagnostic_counts.event_depth_run_frames[0]>frames and m.ai_targets.get(m.players.find(runner))==m.event_depth_point
	var before_offside:int=m.diagnostic_counts.offside_calls[0]
	var peak:float=-runner.position.z
	for tick in range(30):
		await physics_frame
		m.clock+=DT
		m.team_step(DT)
		peak=maxf(peak,-runner.position.z)
	print("EVENT_PRIORITY_OBSERVATION ",JSON.stringify({"committed_run_retained":observed_priority,"run_frames":m.diagnostic_counts.event_depth_run_frames[0]-frames,"peak_depth":peak}))
	check(m.diagnostic_counts.offside_calls[0]==before_offside and m.restart=="","without involvement no new offside whistle")
	check(m.user.position.distance_to(Vector3(0,0.02,-19.0))<0.15,"manual carrier remains controlled by user")
func run()->void:
	var m:Node3D=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	await physics_frame
	m.diagnostics_enabled=true
	m.set_physics_process(false)
	await pressured_run_fixture(m)
	m.queue_free()
	await process_frame
	print("EVENT_PRIORITY_PROBE_NEXT %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
