extends SceneTree
var passed:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	if ok:
		passed+=1
		print("PASS LOOSE_GROUND_271 ",label)
	else:
		failed+=1
		push_error("FAIL LOOSE_GROUND_271 "+label)
func run()->void:
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.set_process(false)
	m.restart=""
	m.carrier=null
	m.intended_receiver=null
	m.pass_awaited=false
	m.ground_pass_active=false
	m.ball.freeze=false
	m.ball.position=Vector3(0,0.11,0)
	m.ball.linear_velocity=Vector3(0,0,-0.85)
	var a:CharacterBody3D
	for p in m.active_roster:
		if p.team==0 and p!=m.user and not p.is_keeper:
			a=p
			break
	a.position=Vector3(0,0,-4)
	a.velocity=Vector3.ZERO
	var slow:Dictionary=m.loose_ground_plan(a)
	var stop:float=m.GroundPass.travel(0.85,20.0)
	check(-Vector3(slow.point).z<=stop+0.001,"slow rolling prediction never extends beyond physical stop")
	check(m.receive_target(a).is_equal_approx(slow.point),"live receiver uses reachable loose rolling plan")
	# Nearest athlete is recovering from a slide and cannot contest. A
	# teammate is already moving along the actual trajectory.
	var b:CharacterBody3D
	for p in m.side_roster(0):
		if p!=a and p!=m.user and not p.is_keeper:
			b=p
			break
	for p in m.side_roster(0):
		if not p.is_keeper: p.position=Vector3(30,0,30)
	a.position=Vector3(0,0,-1.8)
	a.slide_time=0.35
	b.position=Vector3(0,0,-4.0)
	b.velocity=Vector3(0,0,-4.0)
	m.ball.linear_velocity=Vector3(0,0,-7.0)
	check(m.nearest(0)==a and m.loose_ground_runner(0,a)==b,"eligible moving teammate recovers when nearest athlete is sliding")
	m.user.position=Vector3(0,0,-0.8)
	check(m.loose_ground_runner(0,m.user)==m.user,"manual player keeps priority within reach")
	check(m.carrier==null and m.ball.position.is_equal_approx(Vector3(0,0.11,0)),"planning cannot grant possession or move the ball")
	m.intended_receiver=b
	m.pass_awaited=true
	m.ground_pass_active=true
	check(not m.rolling_free_ball() and m.receive_target(b).is_equal_approx(m.ground_receive_plan(b).point),"named pass route remains authoritative")
	m.intended_receiver=null
	m.pass_awaited=false
	m.ground_pass_active=false
	m.ball.position=Vector3(0,1.5,0)
	check(not m.rolling_free_ball(),"airborne ball excluded from rolling plan")
	m.ball.position=Vector3(0,0.11,0)
	m.ball.linear_velocity=Vector3(0,0,-7.0)
	m.user.position=Vector3(25,0,20)
	for p in m.active_roster:
		if p!=a and p!=b and p!=m.user and not p.is_keeper:
			p.position=Vector3(20+float(p.jersey_number%4),0,15.0+float(p.jersey_number)*1.5)
	a.clear_tackle()
	a.position=Vector3(0,0,-1.8)
	a.velocity=Vector3.ZERO
	a.begin_tackle(Vector3.RIGHT,true)
	b.position=Vector3(0,0,-2.8)
	b.velocity=Vector3.ZERO
	m.touch_delay=0
	m.release_player=null
	m.claim_lock=0
	m.loose_ground_picks.clear()
	m.loose_ground_pick_tick=-100
	var biggest_step:=0.0
	var previous:Vector3=m.ball.position
	for i in 90:
		m.team_step(1.0/60.0)
		m.update_carrier(1.0/60.0)
		if m.carrier!=null: break
		await physics_frame
		biggest_step=maxf(biggest_step,m.ball.position.distance_to(previous))
		previous=m.ball.position
	print("LIVE_RESULT carrier=",m.carrier.jersey_number if is_instance_valid(m.carrier) else -1," expected=",b.jersey_number," a=",a.jersey_number," ball=",m.ball.position," b=",b.position," peak_step=",biggest_step)
	check(m.carrier==b and biggest_step<0.36,"actual AI motion reaches and collects rolling ball without teleport")
	m.free()
	print("LOOSE_GROUND_271 %d/%d passed"%[passed,passed+failed])
	quit(1 if failed else 0)
