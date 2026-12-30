extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS GOAL_SIDE ",label)
	else:
		failures+=1
		push_error("FAIL GOAL_SIDE "+label)
func fixture(m:Node3D,attack:int,flank:float)->void:
	var side:float=-1.0 if attack==0 else 1.0
	var attacker:CharacterBody3D=m.players[0 if attack==0 else 11]
	var chaser:CharacterBody3D=m.players[12 if attack==0 else 1]
	var blocker:CharacterBody3D=m.players[17 if attack==0 else 6]
	var cover:CharacterBody3D=m.players[18 if attack==0 else 7]
	var other:CharacterBody3D=m.players[19 if attack==0 else 8]
	m.user=attacker
	m.on_field=true
	m.restart=""
	m.finished=false
	m.goal_side_plan.clear()
	m.ai_targets.clear()
	m.tactical_marks.clear()
	m.set_piece_runs.clear()
	for p in m.active_roster:
		var slot:int=m.players.find(p)
		p.position=Vector3(-27.0+float(slot%3)*1.5,0.02,(-1.0 if slot%2 else 1.0)*(30.0+float(slot%5)*2.0))
		p.clear_tackle()
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.header_lock=0
		p.header_time=0
	var start:=Vector3(flank*1.0,0.02,side*13.0)
	var direction:=Vector3(0,0,side)
	attacker.position=start
	attacker.facing=direction
	attacker.rig.rotation.y=0.0 if attack==0 else PI
	attacker.velocity=direction*6.0
	chaser.position=start-direction*1.40
	chaser.velocity=direction*5.6
	chaser.facing=direction
	chaser.rig.rotation.y=attacker.rig.rotation.y
	blocker.position=start+direction*5.2+Vector3(flank*2.9,0,0)
	blocker.velocity=Vector3.ZERO
	blocker.rig.rotation.y=0.0 if attack==1 else PI
	cover.position=start+direction*9.0+Vector3(-flank*4.0,0,0)
	cover.velocity=Vector3.ZERO
	other.position=start+direction*8.0+Vector3(flank*12.0,0,0)
	m.reset_ball(start+direction*0.60+Vector3.UP*0.10)
	m.ball.freeze=false
	m.ball.linear_velocity=direction*6.0
	m.carrier=attacker
	m.held_by=attacker
	m.held_time=0.65
	m.cooldown=2.0
	m.claim_lock=0.0
	m.touch_delay=0.0
	var ball_before:Vector3=m.ball.position
	var blocker_before:Vector3=blocker.position
	var user_before:Vector3=attacker.position
	var user_v_before:Vector3=attacker.velocity
	check(m.nearest(1-attack)==chaser,"fixture nearest defender trails runner team="+str(attack))
	m.team_step(1.0/60.0)
	var point:Vector3=m.goal_side_plan.get("point",Vector3.INF)
	check(m.tactical_presser==blocker and m.goal_side_plan.get("defender")==blocker and point.is_finite() and (point-start).dot(direction)>1.0,"reachable goal-side defender replaces rear chase team="+str(attack))
	check(m.goal_side_plan.get("cover")==cover and m.tactical_screen==cover and Vector3(m.goal_side_plan.cover_point).distance_to(point)>2.8,"one distinct lateral cover assignment team="+str(attack))
	check(m.ball.position==ball_before and attacker.position==user_before and attacker.velocity==user_v_before and blocker.position.distance_to(blocker_before)<0.25,"assignment alone does not move ball/user or teleport defender team="+str(attack))
	check(m.ai_targets[m.players.find(blocker)]==point,"real defender drive uses planned station")
	var closest_ball:=INF
	var nearest_line:=INF
	var moved:=0.0
	var contacted:=false
	var station_gap:=INF
	var min_body:=INF
	var min_attacker_speed:=INF
	var max_depth:=0.0
	var initial_center:Vector3=m.flat(blocker.position)
	for tick in range(105):
		await physics_frame
		m.clock+=1.0/60.0
		attacker.drive(direction,true,1.0/60.0)
		m.update_carrier(1.0/60.0)
		m.team_step(1.0/60.0)
		var distance:float=m.flat(blocker.position-m.ball.position).length()
		closest_ball=minf(closest_ball,distance)
		min_body=minf(min_body,m.flat(attacker.position-blocker.position).length())
		if tick>25: min_attacker_speed=minf(min_attacker_speed,m.flat(attacker.velocity).length())
		max_depth=maxf(max_depth,(attacker.position-start).dot(direction))
		nearest_line=minf(nearest_line,absf(blocker.position.x-start.x))
		station_gap=minf(station_gap,m.flat(blocker.position-point).length())
		moved=maxf(moved,m.flat(blocker.position-initial_center).length())
		if m.carrier==blocker or distance<0.46:
			contacted=true
		if m.carrier==blocker: break
		if m.carrier!=attacker: break
	print("GOAL_SIDE_ACTUAL team=",attack," travel=",moved," line_gap=",nearest_line," station_gap=",station_gap," ball_gap=",closest_ball," body=",min_body," attacker_speed=",min_attacker_speed," progress=",max_depth," carrier=",m.carrier.jersey_number if is_instance_valid(m.carrier) else -1)
	check(moved>1.0 and nearest_line<0.85 and (station_gap<0.85 or contacted),"defender physically arrives into forward path or closes the ball before the planned station team="+str(attack))
	check(contacted,"real contested ball contact without fabricated claim team="+str(attack))
	check(m.carrier==blocker and min_attacker_speed<4.5,"existing physical possession logic wins the ball and stops uninterrupted sprint team="+str(attack))
	# No goal-side change when the only candidate is manually controlled/absent.
	m.user=blocker
	var no_manual:Dictionary=m.defensive_intercept_plan(attacker,chaser)
	check(no_manual.get("defender")!=blocker,"planning never selects user for automatic drive team="+str(attack))
	m.user=attacker
	attacker.velocity=Vector3(-side*6.0,0,0)
	m.defensive_intercept_plan(attacker,chaser)
	check(m.goal_side_plan.is_empty(),"turned runner releases station rather than forcing stale pursuit team="+str(attack))

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	await fixture(m,0,1.0)
	await fixture(m,1,-1.0)
	m.queue_free()
	await process_frame
	print("GOAL_SIDE_DEFENSE_0149 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
