extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Balance=preload("res://scripts/match_balance.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS EDGE_CORRIDOR ",label)
	else:
		failures+=1
		push_error("FAIL EDGE_CORRIDOR "+label)
func arrange(m:Node3D)->void:
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-29 if i%2==0 else 29,0.02,25)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.cooldown=0.0
	m.touch_delay=0.0
func goal_for(p:CharacterBody3D,side:float)->Vector3:
	var depth:=p.position.z*side
	var width:=lerpf(Balance.WING_MIN_X,Balance.WING_MAX_X,smoothstep(4.0,36.0,depth))
	return Vector3(signf(p.position.x)*width if depth<42.0 else p.position.x*0.78,0,side*50.0)
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	m.edge_probe_enabled=true
	arrange(m)
	var winger=m.players[2]
	var defender=m.players[12]
	winger.position=Vector3(27.4,0.02,-26.0)
	winger.facing=Vector3.FORWARD
	m.reset_ball(Vector3(27.4,0.12,-26.6))
	m.carrier=winger
	m.cooldown=5.0
	m.ball.freeze=false
	var original_goal:=goal_for(winger,-1.0)
	var original:Vector3=m.choose_dribble_lane(winger,original_goal)
	check(original.x-winger.position.x<1.0,"actual existing far goal gives shallow outward local target")
	var near:Vector3=m.edge_corridor_goal(winger,-1.0,original_goal)
	check(near.is_finite() and near.x==original_goal.x and near.z>original_goal.z,"nearer lookahead uses SAME existing wide goal width")
	var chosen:Vector3=m.dribble_lane(winger,-1.0)
	check(chosen.x-winger.position.x>=1.0 and chosen.z<winger.position.z and chosen.x<32.6,"safe shallow lane selects real forward+outward local path")
	check(m.clearance(chosen,winger.team)>=2.0 and m.edge_probe_counts.get("corridor_goal_used",0)==1,"actual chosen route safe and only one measured corridor decision")
	var initial_x:float=winger.position.x
	for i in range(35):
		await physics_frame
		m._physics_process(1.0/60.0)
		if m.restart!="": break
	check(winger.position.x>initial_x+0.5,"actual carrier body advances toward flank through normal drive")
	check(m.ball.position.x<34.15 and m.restart=="" and m.score==[0,0],"no forced out-of-play, goal or restart")
	arrange(m)
	winger.position=Vector3(27.4,0.02,-26.0)
	defender.position=Vector3(28.2,0.02,-27.0)
	original_goal=goal_for(winger,-1.0)
	check(not m.edge_corridor_goal(winger,-1.0,original_goal).is_finite(),"blocked outside grass route never reserved")
	check(m.dribble_lane(winger,-1.0).is_equal_approx(m.choose_dribble_lane(winger,original_goal)),"ordinary obstacle route exact fallback under pressure")
	defender.position=Vector3(0,0.02,12)
	winger.position=Vector3(30.1,0.02,-26)
	check(not m.edge_corridor_goal(winger,-1.0,goal_for(winger,-1.0)).is_finite(),"last-four-meter arrival returns to ordinary in-play behavior")
	winger.position=Vector3(27.4,0.02,-39.0)
	check(not m.edge_corridor_goal(winger,-1.0,goal_for(winger,-1.0)).is_finite(),"byline depth retains normal cross/cut decision")
	m.user.position=Vector3(27.4,0.02,-26.0)
	var user_goal:=goal_for(m.user,-1.0)
	check(m.dribble_lane(m.user,-1.0).is_equal_approx(m.choose_dribble_lane(m.user,user_goal)),"manual player excluded even in synthetic lane query")
	m.queue_free()
	await process_frame
	print("EDGE_CORRIDOR ",checks-failures,"/",checks)
	quit(1 if failures else 0)
