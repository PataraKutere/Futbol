extends SceneTree
const Boundary=preload("res://scripts/boundary_balance.gd")
const Football=preload("res://scripts/football.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const XL:=34.0+Football.RADIUS
const ZL:=52.5+Football.RADIUS
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("LINE_CROSSING_100 "+label)
func run()->void:
	# Mirrors both ends of the pitch and demonstrates endpoint error near
	# either upright / crossbar without forcing a trajectory through solid posts.
	for side in [-1.0,1.0]:
		var inside:=Vector3(3.42,2.20,side*(ZL-0.08))
		var outside:=Vector3(3.68,2.48,side*(ZL+0.25))
		var q:=Boundary.first_line_exit(inside,outside,XL,ZL,0.75)
		check(not q.is_empty() and q.goal_line and absf(q.point.z-side*ZL)<0.0001,"precise goal-plane intersection")
		check(q.point.x<3.55 and q.point.y<2.33 and outside.x>3.55 and outside.y>2.33,"goal eligibility at crossing, not later endpoint")
		var q2:=Boundary.first_line_exit(Vector3(3.75,2.42,side*(ZL-0.09)),Vector3(3.45,2.23,side*(ZL+0.32)),XL,ZL,0.75)
		check(q2.point.x>3.55 and q2.point.y>2.33,"later inward endpoint cannot create a goal")
		var xhit:=Boundary.first_line_exit(Vector3(side*(XL-0.06),0.12,10),Vector3(side*(XL+0.20),0.1,10.40),XL,ZL,0.75)
		check(not xhit.goal_line and absf(xhit.point.x-side*XL)<0.0001 and absf(xhit.point.z-10.0923)<0.002,"exact side-line position")
	check(Boundary.first_line_exit(Vector3.INF,Vector3(XL+0.12,0.12,0),XL,ZL,0.8).is_empty(),"missing sample cannot manufacture trajectory")
	check(Boundary.first_line_exit(Vector3.ZERO,Vector3(XL+0.12,0.12,0),XL,ZL,0.8).is_empty(),"teleport cannot manufacture trajectory")
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	# Real rigid-body diagonal exits at both sidelines. Establish the
	# sample during active play and compare the actual restart against the
	# interpolated intersection of successive engine positions.
	for side in [-1.0,1.0]:
		for p in m.players:
			p.position=Vector3(0,0.02,25.0)
			p.velocity=Vector3.ZERO
		m.restart=""
		var start:=Vector3(side*(XL-0.15),0.13,-9.0)
		m.reset_ball(start)
		m.restart=""
		m.ball.freeze=false
		m.last_touch=0
		m.boundary()
		var before:int=m.diagnostic_counts.throw_awarded[1]
		var previous:Vector3=start
		var endpoint:Vector3=Vector3.INF
		m.ball.strike(Vector3(side*0.65,0,0.76).normalized(),22.0,0.0)
		for i in 15:
			await physics_frame
			var now:Vector3=m.ball.position
			if absf(now.x)>XL:
				endpoint=now
				break
			previous=now
			m.boundary()
		var crossing:=Boundary.first_line_exit(previous,endpoint,XL,ZL,0.8)
		check(not crossing.is_empty() and not crossing.goal_line,"real diagonal solver segment")
		if not crossing.is_empty():
			m.boundary()
			check(m.restart=="Taç" and m.taker.team==1 and m.diagnostic_counts.throw_awarded[1]==before+1,"one real correctly attributed throw")
			check(absf(m.spot.z-crossing.point.z)<0.002 and absf(m.spot.z-endpoint.z)>0.02,"throw placed at swept exit not frame endpoint")
			print("LINE_CROSSING physical side=",side," z_exit=",crossing.point.z," z_end=",endpoint.z," throw=",m.spot.z)
	m.queue_free()
	await process_frame
	print("LINE_CROSSING_100 ",checks-failures,"/",checks)
	quit(failures)
