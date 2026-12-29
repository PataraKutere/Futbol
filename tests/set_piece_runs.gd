extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var failures:=0
var checks:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS BOX AI ",label)
	else:
		failures+=1
		push_error(label)
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.stop_play("Korner",0,Vector3(33.4,0,-51.5))
	var ai=m.set_piece_runs
	check(ai.zones.size()==4 and ai.attackers.size()==4 and ai.defenders.size()==4,"four real box lanes and paired team runners")
	var unique:Dictionary={}
	for p in ai.attackers+ai.defenders:
		if is_instance_valid(p): unique[p.get_instance_id()]=p
	check(unique.size()==8 and not unique.values().has(m.user) and not unique.values().has(m.taker),"eight distinct assigned AI, no user or taker")
	ai.show_aim(ai.zones[0])
	var first:int=ai.hot_zone
	ai.show_aim(ai.zones[2])
	check(first==0 and ai.hot_zone==2 and ai.zone_mesh.multimesh.instance_count==4,"aim highlights near/far post with one mesh batch")
	m.set_piece_style("ORTA")
	m.set_piece_contact(Vector2(0.0,0.15))
	m.set_piece_power(0.7)
	m.piece_preview(0.016)
	check(ai.visible and ai.selected_name()!="","actual preview highlights target zone")
	m.set_piece_fire()
	m.resume_play(0.3)
	check(m.restart=="" and ai.active and not ai.visible and m.carrier==null,"real corner release starts runners, hides aim rings")
	var lane:int=ai.hot_zone
	var a=ai.attackers[lane]
	var d=ai.defenders[lane]
	var target_a:Vector3=ai.run_target(a)
	var target_d:Vector3=ai.run_target(d)
	check(target_a.is_finite() and target_d.is_finite() and target_a.distance_to(target_d)>0.4,"attacker and defender have distinct contested positions")
	var before_a:Vector3=a.position
	var before_d:Vector3=d.position
	for i in range(20):
		await physics_frame
		m.team_step(1.0/60.0)
	check(a.position.distance_to(before_a)>0.12 and d.position.distance_to(before_d)>0.12,"both real AI bodies run while ball is airborne")
	# Controlled race: descending ball in the penalty area, both opponents can
	# begin a jump but cannot receive a goal or strike from a distance.
	ai.begin_flight(ai.zones[1],6.0)
	var z:Vector3=ai.zones[1]
	a=ai.attackers[1]
	d=ai.defenders[1]
	a.position=z+Vector3(0.4,0.02,0)
	d.position=z+Vector3(-0.4,0.02,0)
	a.velocity=Vector3.ZERO
	d.velocity=Vector3.ZERO
	a.header_lock=0.0
	d.header_lock=0.0
	a.stamina=1.0
	d.stamina=1.0
	m.carrier=null
	m.cooldown=0.0
	m.ball.position=z+Vector3(0,2.60,0)
	m.ball.linear_velocity=Vector3(0,-1.1,0)
	var before_score:Array=m.score.duplicate()
	ai.update_flight(m.ball,null,0.016)
	check(ai.should_jump(a,m.ball) and ai.should_jump(d,m.ball),"same landing window schedules two opposed AI jumps")
	m.team_step(1.0/60.0)
	check(a.header_time>0.0 and d.header_time>0.0,"real paired AI jumps are triggered by team step")
	check(m.score==before_score and not a.header_resolved and not d.header_resolved,"jump alone neither scores nor strikes")
	var clear:Vector3=ai.header_direction(d)
	check(clear.z*ai.forward<0.0,"defender's intended header is away from own net")
	var state:Dictionary=ai.save_state(m.players)
	ai.clear()
	ai.restore_state(m.players,state)
	check(ai.active and ai.hot_zone==1 and ai.attackers[1]==a and ai.defenders[1]==d,"optional airborne contest survives match resume")
	m.carrier=m.user
	ai.update_flight(m.ball,m.carrier,0.016)
	check(not ai.active,"control returns to normal AI once possession is gained")
	m.queue_free()
	await process_frame
	print("SET_PIECE_RUNS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
