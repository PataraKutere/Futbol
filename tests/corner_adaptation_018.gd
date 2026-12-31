extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CORNER_ADAPT_018 ",label)
	else:
		failures+=1
		push_error("FAIL CORNER_ADAPT_018 "+label)

func side_fixture(m:Node3D,team:int,flank:float)->void:
	var forward:float=-1.0 if team==0 else 1.0
	var corner:=Vector3(flank*33.9,0,forward*52.4)
	m.stop_play("Korner",team,corner)
	var first_plan:Dictionary=m.restart_plan(false)
	check(not first_plan.has("mode") and first_plan.lift==7.0,"first corner retains regular high delivery")
	m.resume_play(7.0)
	check(m.restart=="" and not m.ball.freeze and m.last_ai_corner_team==team,"ordinary AI corner really released")
	await physics_frame
	check(m.ball.linear_velocity.y>3.0,"first physical delivery airborne")
	# Isolate the observed second-ball/blocked-shot geometry. Both kick and
	# defender block run through the actual rigid-body paths, with normal
	# boundary scoring, not a fabricated restart/counter.
	var shooter:CharacterBody3D=m.players[1 if team==0 else 12]
	var defender:CharacterBody3D=m.players[11 if team==0 else 0]
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-20.0+float(i%5)*7.0,0.02,9.0+float(i/5)*3.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	shooter.position=Vector3(flank*16.0,0.02,forward*51.5)
	shooter.facing=Vector3.LEFT*flank
	defender.position=Vector3(flank*14.0,0.02,forward*51.15)
	m.reset_ball(Vector3(flank*15.5,0.12,forward*51.5))
	m.restart=""
	m.ball.freeze=false
	m.carrier=shooter
	m.cooldown=0
	m.clock+=0.9
	var before_blocks:int=m.diagnostic_counts.boundary_blocks[1-team]
	var before_corners:int=m.diagnostic_counts.corner_awarded[team]
	var before_passes:int=m.match_passes[team]
	check(m.kick(shooter,Vector3(0,0,forward*52.5),16.0,0.0,0.0,"shot"),"real near-byline shot")
	for i in range(90):
		await physics_frame
		m.clock+=DT
		m.update_carrier(DT)
		m.boundary()
		if m.restart!="": break
	check(m.diagnostic_counts.boundary_blocks[1-team]==before_blocks+1,"real defender glancing obstruction")
	check(m.restart=="Korner" and m.taker.team==team and m.diagnostic_counts.corner_awarded[team]==before_corners+1,"physical blocked shot awards ordinary second corner")
	check(m.corner_retry and is_instance_valid(m.corner_short_receiver),"repeat block prepares an actual nearby teammate")
	var option:Dictionary=m.restart_plan(false)
	var receiver:CharacterBody3D=m.corner_short_receiver
	check(option.get("mode","")=="short_corner" and option.receiver==receiver and option.ground,"repeat outcome chooses legal available short corner")
	check(not m.restart_plan(true).has("mode"),"manual corner remains unchanged")
	var original:Vector3=defender.position
	var from_corner:Vector3=m.flat(receiver.position-m.spot).normalized()
	defender.position=m.flat(m.spot)+from_corner*9.3+Vector3.UP*0.02
	check(not m.restart_plan(false).has("mode"),"opponent blocking actual short lane rejects it")
	defender.position=original
	var saved:Dictionary=m.match_resume_snapshot()
	check(int(saved.get("corner_short_receiver",-1))==m.players.find(receiver),"pending short outlet uses stable saved roster slot")
	var legacy:=saved.duplicate(true)
	legacy.erase("corner_short_receiver")
	Career.session["resume"]=legacy
	m.restore_match()
	check(not m.corner_retry and not m.restart_plan(false).has("mode"),"legacy corner resume remains ordinary")
	Career.session["resume"]=saved
	m.restore_match()
	check(m.corner_retry and m.corner_short_receiver==receiver and m.restart_plan(false).get("mode","")=="short_corner","actual match resume restores chosen short receiver")
	m.resume_play(7.0)
	check(m.restart=="" and m.intended_receiver==receiver and m.ground_pass_active and m.match_passes[team]==before_passes+1,"accepted short delivery targets actual teammate once")
	var receipt:=false
	for i in range(100):
		await physics_frame
		m.update_carrier(DT)
		if m.carrier!=null:
			receipt=m.carrier==receiver
			break
	check(receipt and m.restart=="" and m.diagnostic_counts.corner_awarded[team]==before_corners+1,"legal short pass physically received, no invented or suppressed corner")
	m.stop_play("Santra",1-team,Vector3.ZERO)

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	await side_fixture(m,0,1.0)
	await side_fixture(m,1,-1.0)
	m.queue_free()
	await process_frame
	print("CORNER_ADAPT_018 %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
