extends SceneTree

const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var failures:=0

func check(ok:bool, label:String) -> void:
	if ok:
		print("PASS LIVE ",label)
	else:
		failures+=1
		push_error("FAIL LIVE "+label)

func _initialize() -> void:
	call_deferred("run")

func ticks(n:int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame

func run() -> void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await ticks(3)
	for i in range(m.players.size()):
		var p=m.players[i]
		p.position=Vector3(-26.0+float(i%11)*5.2,0.02,30.0 if i<11 else -30.0)
		p.velocity=Vector3.ZERO
	var enemy=m.players[11]
	m.user.position=Vector3(0,0.02,0)
	m.user.velocity=Vector3.ZERO
	m.user.facing=Vector3.FORWARD
	enemy.position=Vector3(0,0.02,-1.25)
	enemy.facing=Vector3.BACK
	m.ball.position=Vector3(0,0.12,-0.65)
	m.ball.linear_velocity=Vector3.ZERO
	m.carrier=enemy
	m.cooldown=0
	m.touch_delay=0
	var h=m.controls
	check(h.action_for("ŞUT")=="MÜDAHALE","context before input")
	h.touch(25,h.btns["ŞUT"]*h.size,true)
	await ticks(2)
	h.touch(25,Vector2.ZERO,false)
	check(m.carrier==m.user,"touch action reaches active match")
	check(h.action_for("ŞUT")=="ŞUT","context returns to attack")
	m.reset_ball(Vector3(25,0.12,30))
	m.user.position=Vector3(0,0.02,5)
	m.user.velocity=Vector3.ZERO
	h.touch(30,Vector2(120,440),true)
	h.axis=Vector2(0,-1)
	h.touch(31,h.btns["DEPAR"]*h.size,true)
	var start:Vector3=m.user.position
	var time_before:float=m.clock
	await ticks(60)
	h.touch(31,Vector2.ZERO,false)
	h.touch(30,Vector2.ZERO,false)
	check(m.user.position.distance_to(start)>2.0,"simultaneous joystick and sprint move real player")
	check(m.user.stamina<0.99,"sprint consumes stamina")
	check(m.clock>time_before+0.8,"live match clock advances")
	check(m.players.size()==22 and m.camera.position.is_finite() and m.ball.position.is_finite(),"live world remains valid")
	# Real shot from the edge of the area with the goalkeeper wrong-footed.
	for i in range(m.players.size()):
		var p=m.players[i]
		p.position=Vector3(22 if i%2==0 else -22,0.02,10+float(i%5)*4)
		p.velocity=Vector3.ZERO
	var defending_keeper=m.players[21]
	defending_keeper.position=Vector3(-3.1,0.02,-50.5)
	m.user.position=Vector3(0,0.02,-40)
	m.user.velocity=Vector3.ZERO
	m.user.facing=Vector3.FORWARD
	m.ball.position=Vector3(0,0.12,-40.8)
	m.ball.linear_velocity=Vector3.ZERO
	m.carrier=m.user
	m.cooldown=0
	m.touch_delay=0
	var before_goal:int=m.score[0]
	var before_shots:int=m.match_shots[0]
	# Buffered control uses the same path as the phone's shot button.
	m.queue_user_kick("ŞUT",Vector3.RIGHT,0.92)
	await ticks(100)
	check(m.match_shots[0]==before_shots+1,"shot button launches physical shot")
	check(m.score[0]==before_goal+1,"physical aimed shot can score against goalkeeper")
	m.queue_free()
	await process_frame
	print("Live match failures: ",failures)
	quit(1 if failures else 0)
