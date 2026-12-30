extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS WING_TRACE ",label)
	else:
		failures+=1
		push_error("FAIL WING_TRACE "+label)
func arrange(m:Node3D)->void:
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-29 if i%2==0 else 29,0.02,25)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.cooldown=1.0
	m.touch_delay=0.0
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	arrange(m)
	var holder=m.players[3]
	var winger=m.players[2]
	var helper=m.players[4]
	var helper2=m.players[5]
	var defender=m.players[12]
	holder.position=Vector3(16,0.02,-12)
	winger.position=Vector3(23,0.02,-13)
	helper.position=Vector3(8,0.02,-12)
	helper2.position=Vector3(6,0.02,-12)
	defender.position=Vector3(15.2,0.02,-11.5)
	m.players[21].position=Vector3(0,0.02,-50)
	m.players[19].position=Vector3(-8,0.02,-36)
	m.reset_ball(Vector3(16,0.12,-12.6))
	m.carrier=holder
	m.cooldown=2.0
	m.held_by=holder
	var contenders:Array[CharacterBody3D]=[winger,helper,helper2]
	check(m.protected_wide_option(contenders,holder)==winger,"nearby safe wide-role receiver not pulled inward")
	var alone:Array[CharacterBody3D]=[winger]
	check(m.protected_wide_option(alone,holder)==null,"sole safety helper remains available")
	defender.position=winger.position+Vector3(1.0,0,0)
	check(m.protected_wide_option(contenders,holder)==null,"marked wide option not protected")
	defender.position=Vector3(15.2,0.02,-11.5)
	m.team_step(1.0/60.0)
	check(m.ai_targets[2].x>=26.5 and m.ai_targets[2].z>=-35.35,"actual wide-role target retains width and respects real line")
	check(m.ai_targets[4].x<16.0 and m.ai_targets[5].x>16.0 and m.ai_targets[4].z>-12.6 and m.ai_targets[5].z>-12.6,"other two teammates still offer central safety angles")
	check(m.diagnostic_counts.wide_shape_preserved[0]>0,"actual match-step records protected shape exposure")
	arrange(m)
	winger.position=Vector3(24,0.02,-18)
	winger.facing=Vector3.FORWARD
	m.reset_ball(Vector3(24,0.12,-18.6))
	m.carrier=winger
	m.ball.freeze=false
	m.cooldown=2.0
	var candidate:Vector3=m.safe_wide_carry_target(winger,-1.0)
	check(candidate.is_finite() and candidate.x>26.0 and candidate.z<-20.0,"clear winger has a reachable forward-outside grass route")
	check(m.dribble_lane(winger,-1.0)==candidate,"unpressured wide carrier actually selects this physical lane")
	defender.position=Vector3(25,0.02,-19)
	check(not m.safe_wide_carry_target(winger,-1.0).is_finite(),"opponent blocks outside lane so normal choice is restored")
	defender.position=Vector3(8,0.02,0)
	winger.position.z=-42
	check(not m.safe_wide_carry_target(winger,-1.0).is_finite(),"byline approach does not blindly force outside dribble")
	check(m.restart=="" and m.score==[0,0],"shape and carry route generate no fabricated rules events")
	m.queue_free()
	await process_frame
	print("WING_TRACE_BALANCE ",checks-failures,"/",checks)
	quit(1 if failures else 0)
