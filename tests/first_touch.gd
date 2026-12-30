extends SceneTree
const FirstTouch=preload("res://scripts/first_touch_balance.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Ball=preload("res://scripts/football.gd")
const Lab=preload("res://scripts/first_touch_lab.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS FIRST_TOUCH ",label)
	else:
		failures+=1
		push_error("FAIL FIRST_TOUCH "+label)
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var clean:=FirstTouch.contested_residual(Vector3(0,0,-23),Vector3.LEFT,6.0)
	var pressure:=FirstTouch.contested_residual(Vector3(0,0,-23),Vector3.LEFT,0.85)
	check(clean==Vector3.ZERO and pressure.dot(Vector3.FORWARD)>0.0,"only genuinely contested fast contact retains extra incoming momentum")
	check(pressure.length()<=0.55 and FirstTouch.contested_residual(Vector3(0,0,-12),Vector3.LEFT,0.85)==Vector3.ZERO,"pressure impulse bounded and no slow-ball effect")
	check(FirstTouch.reach_gap(Vector3.ZERO,Vector3(0,0.12,1.6),Vector3(0,0,24),1.0/60.0,FirstTouch.MAX_REACH_INTENDED)<=FirstTouch.MAX_REACH_INTENDED,"swept contact reaches only physically crossed path this tick")
	check(is_inf(FirstTouch.reach_gap(Vector3.ZERO,Vector3(0,0.12,3.3),Vector3(0,0,24),1.0/60.0,FirstTouch.MAX_REACH_INTENDED)),"distant ball never acquired")
	check(is_equal_approx(FirstTouch.rolling_travel(2.7,Ball.GROUND_DRAG,8.0),2.7),"rolling prediction stops after drag brings it to rest")
	check(FirstTouch.travel_distance(18,5.0,0.12,0.5,Ball.GROUND_DRAG,Ball.AIR_DRAG,Ball.RADIUS)<9.0,"airborne prediction respects drag rather than inventing speed")
	Career.session={}
	Profile.current={}
	Lab.arm()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	for p in m.players:
		p.position=Vector3(25 if p.team==0 else -25,0.02,40)
		p.velocity=Vector3.ZERO
	var receiver=m.players[1] if m.players[1]!=m.user else m.players[2]
	var defender=m.players[11]
	var passer=m.user
	receiver.position=Vector3(6,0.02,-8)
	receiver.facing=Vector3.BACK
	defender.position=Vector3(20,0.02,-8)
	m.restart=""
	m.reset_ball(Vector3(6,0.12,0))
	m.ball.freeze=false
	m.ball.linear_velocity=Vector3(0,0,-13)
	var target:Vector3=m.intended_receive_target(receiver)
	check(target.is_equal_approx(m.receive_target(receiver)),"ground reception retains baseline prediction exactly")
	check(m.ball.position.is_equal_approx(Vector3(6,0.12,0)),"prediction never changes actual ball position")
	m.reset_ball(Vector3(6,1.65,0))
	m.restart=""
	m.ball.freeze=false
	m.ball.linear_velocity=Vector3(0,2.4,-17)
	var airborne_target:Vector3=m.intended_receive_target(receiver)
	check(absf(airborne_target.x-6.0)<0.01 and airborne_target.z<-0.5 and airborne_target.z>-25.0 and m.diagnostic_counts.aerial_receive_frames>0,"airborne approach predicts actual in-pitch flight")
	var flight_origin:Vector3=m.ball.position
	var expected_travel:=FirstTouch.travel_distance(17.0,2.4,flight_origin.y,0.2,Ball.GROUND_DRAG,Ball.AIR_DRAG,Ball.RADIUS)
	for i in range(12): await physics_frame
	check(absf((flight_origin.z-m.ball.position.z)-expected_travel)<0.9 and m.ball.position.y>0.55,"predicted aerial path agrees with actual rigid-body flight")
	m.reset_ball(Vector3(6,0.12,-7.2))
	m.restart=""
	m.ball.freeze=false
	m.ball.linear_velocity=Vector3(0,0,-23)
	m.intended_receiver=receiver
	m.receive_window=1.0
	m.release_player=passer
	m.last_pass_side=0
	m.pass_awaited=true
	m.touch_delay=0.0
	var original:Vector3=m.ball.position
	var completed:int=m.match_pass_completed[0]
	m.update_carrier(1.0/60.0)
	check(m.carrier==receiver and m.match_pass_completed[0]==completed+1,"clean actual intended contact records completion")
	check(m.ball.position.is_equal_approx(original) and m.diagnostic_counts.first_touch_clean[0]==1,"clean contact impulse without teleport")
	await physics_frame
	var clean_along:float=m.ball.linear_velocity.dot(Vector3.FORWARD)
	m.reset_ball(Vector3(6,0.12,-7.2))
	m.restart=""
	m.ball.freeze=false
	receiver.position=Vector3(6,0.02,-8)
	receiver.velocity=Vector3.ZERO
	receiver.facing=Vector3.BACK
	defender.position=Vector3(6.85,0.02,-8)
	defender.velocity=Vector3.ZERO
	m.ball.linear_velocity=Vector3(0,0,-23)
	m.intended_receiver=receiver
	m.receive_window=1.0
	m.release_player=passer
	m.last_pass_side=0
	m.pass_awaited=true
	m.touch_delay=0.0
	var press_origin:Vector3=m.ball.position
	m.update_carrier(1.0/60.0)
	check(m.carrier==receiver and m.diagnostic_counts.first_touch_pressured[0]==1 and m.diagnostic_counts.first_touch_contested_fast[0]==1,"pressured fast actual contact recorded separately")
	check(m.ball.position.is_equal_approx(press_origin),"pressure contact never relocates ball")
	await physics_frame
	check(m.ball.linear_velocity.dot(Vector3.FORWARD)>clean_along+0.05,"pressure touch retains more incoming-directed ball momentum")
	m.reset_ball(Vector3(6,0.12,-3.5))
	m.restart=""
	m.ball.freeze=false
	m.intended_receiver=receiver
	m.receive_window=1.0
	m.release_player=passer
	m.last_pass_side=0
	m.pass_awaited=true
	m.ball.linear_velocity=Vector3(0,0,-12)
	m.update_carrier(1.0/60.0)
	check(m.carrier==null and m.pass_awaited,"unreached pass stays loose")
	check(m.diagnostic_counts.first_touch_contested_fast[0]==1,"no added pressure impulse on distant ball")
	m.queue_free()
	await process_frame
	print("FIRST_TOUCH ",checks-failures,"/",checks)
	quit(1 if failures else 0)
