extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Setup=preload("res://scripts/test_match_setup.gd")
var checks:=0
var failures:=0
var m
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("AUTO_RECEIVE_201 "+label)
func reset(at:Vector3,receiver_at:Vector3)->CharacterBody3D:
	m.set_physics_process(false)
	m.reset_ball(at)
	m.restart=""
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.on_field=true
	m.finished=false
	m.controls.clear_input()
	for i in m.players.size():
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(23.0 if i%2==0 else -23.0,0.02,18.0+float(i%10)*2.2 if p.team==0 else -18.0-float(i%10)*2.2)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.user.position=receiver_at
	m.user.velocity=Vector3.ZERO
	m.user.stamina=1.0
	m.user.facing=Vector3.BACK
	var mate:CharacterBody3D=m.players[3]
	mate.position=at+Vector3(0,-at.y+0.02,0.64)
	mate.facing=Vector3.FORWARD
	m.carrier=mate
	await physics_frame
	return mate
func live_pass(distance:float,lateral:float,named:bool)->void:
	var mate:CharacterBody3D=await reset(Vector3(0,0.12,0),Vector3(lateral,0.02,-distance))
	var origin:Vector3=m.user.position
	var recipient:CharacterBody3D=m.user if named else null
	if not named: m.active_pass_intent={"manual":true,"no_auto_receiver":true,"heading":Vector3.FORWARD,"reason":"manual_space","action":"PAS"}
	check(m.kick(mate,Vector3(0,0,-distance),m.ground_pass_speed(distance),0.0,0.0,"pass",recipient,false,true),"actual teammate impulse")
	m.active_pass_intent={}
	await physics_frame
	check(m.intended_receiver==recipient,"actual pass target classification")
	m.set_physics_process(true)
	var moved:=0.0
	var peak_speed:=0.0
	var received:=false
	for i in range(180):
		await physics_frame
		await process_frame
		moved=maxf(moved,m.flat(m.user.position-origin).length())
		peak_speed=maxf(peak_speed,m.flat(m.user.velocity).length())
		if m.carrier==m.user:
			received=true
			break
		if m.carrier!=null and m.carrier!=mate: break
	m.set_physics_process(false)
	print("AUTO_LIVE distance=",distance," lateral=",lateral," named=",named," moved=",moved," peak=",peak_speed," received=",received)
	check(moved>1.0 and peak_speed>2.0,"neutral touch input yields real automatic movement")
	check(received,"normal contact actually receives pass without joystick")
func airborne_pass()->void:
	var mate:CharacterBody3D=await reset(Vector3(0,0.12,0),Vector3(4.0,0.02,-20.0))
	var origin:Vector3=m.user.position
	var target:=Vector3(0,0,-20)
	var launch:Dictionary=m.lob_launch(mate,target)
	check(m.kick(mate,target,launch.speed,launch.lift,0,"pass",m.user,false,false,false,"",true),"actual lofted teammate delivery")
	await physics_frame
	check(m.aerial_route_active and m.intended_receiver==m.user,"forecast named aerial receiver")
	m.set_physics_process(true)
	var moved:=0.0
	var nearest:=INF
	var received:=false
	for i in range(240):
		await physics_frame
		await process_frame
		moved=maxf(moved,m.flat(m.user.position-origin).length())
		if m.ball.position.y<1.0: nearest=minf(nearest,m.flat(m.user.position-m.ball.position).length())
		if m.carrier==m.user:
			received=true
			break
		if m.carrier!=null and m.carrier!=mate: break
	m.set_physics_process(false)
	print("AUTO_AIR moved=",moved," playable_gap=",nearest," received=",received)
	check(moved>2.0 and nearest<1.25,"neutral receiver moves to playable airborne landing")
func run()->void:
	Setup.arm({"role":"RW","ovr":59,"own_formation":"4-3-3","enemy_formation":"4-4-2","minutes":4})
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	check(Profile.rating(m.user.identity)==59 and m.user.identity.role=="RW","real 59 OVR right winger setup")
	await live_pass(12.0,0.0,true)
	await live_pass(20.0,3.0,true)
	await live_pass(12.0,0.5,false)
	await airborne_pass()
	var mate:CharacterBody3D=await reset(Vector3(0,0.12,0),Vector3(2.0,0.02,-18.0))
	check(m.kick(mate,Vector3(0,0,-18),16.0,0,0,"pass",m.user,false,true),"manual override test actual pass")
	await physics_frame
	var axis:Vector2=m.controls.analog_center()
	var finger:=InputEventScreenTouch.new()
	finger.index=5
	finger.position=axis
	finger.pressed=true
	m.controls._input(finger)
	var drag:=InputEventScreenDrag.new()
	drag.index=5
	drag.position=axis+Vector2(75,0)
	drag.relative=Vector2(75,0)
	m.controls._input(drag)
	var manual:Vector3=m.controls.camera_pitch_axis(m.controls.movement())
	check(manual.length()>0.12 and m.reception_direction(manual).is_equal_approx(manual) and not m.reception_sprint(manual,manual),"real touchscreen joystick overrides automatic run")
	finger.pressed=false
	finger.position=drag.position
	m.controls._input(finger)
	check(m.controls.movement().length()<0.01 and m.reception_direction(Vector3.ZERO).length()>0.0,"release joystick immediately restores receiving assist")
	m.last_touch=1
	check(m.reception_direction(Vector3.ZERO)==Vector3.ZERO,"opponent touch cancels friendly auto run")
	m.queue_free()
	await process_frame
	print("AUTO_RECEIVE_201 %d/%d passed"%[checks-failures,checks])
	quit(failures)
