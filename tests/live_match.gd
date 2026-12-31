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
	for cue in ["pass","shot","whistle","post","crowd"]:
		check(m.sounds.voices[cue].stream.get_length()>0.1,"generated sound "+cue)
	check(h.action_for("ŞUT")=="MÜDAHALE","context before input")
	h.touch(25,h.btns["ŞUT"]*h.size,true)
	await ticks(2)
	h.touch(25,Vector2.ZERO,false)
	check(m.carrier==m.user,"touch action reaches active match")
	check(h.action_for("ŞUT")=="ŞUT","context returns to attack")
	m.reset_ball(Vector3(0,0.12,4.4))
	m.carrier=m.user
	enemy.position=Vector3(20,0,20)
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
	check(m.carrier==m.user and m.flat(m.ball.position-m.user.position).length()<1.4,"sprint keeps ball in striking range")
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
	h.axis=Vector2(0.21,-1).normalized()
	h.touch(70,h.btns["ŞUT"]*h.size,true)
	h._process(0.74)
	h.touch(70,h.btns["ŞUT"]*h.size,false)
	var peak:=0.0
	for i in range(100):
		await physics_frame
		if m.restart=="":
			peak=maxf(peak,m.ball.position.y)
		h.axis=Vector2.ZERO
	print("SHOT peak=",peak)
	check(peak>1.2,"charged touch shot rises")
	check(m.match_shots[0]==before_shots+1,"shot button launches physical shot")
	check(m.score[0]==before_goal+1,"physical aimed shot can score against goalkeeper")
	m.set_physics_process(false)
	m.restart=""
	m.ball.freeze=false
	var receiver=m.players[2] if m.players[2]!=m.user else m.players[3]
	for action in ["PAS","LOB","ŞUT"]:
		for i in range(m.players.size()):
			m.players[i].position=Vector3(26,0,i*2)
			m.players[i].velocity=Vector3.ZERO
		# Legal 16m passing reception: two defenders goal-side but away
		# from the actual trajectory. Keep every original physical assertion.
		m.players[11].position=Vector3(26,0,-27)
		m.players[21].position=Vector3(-26,0,-49)
		m.user.position=Vector3(0,0,0.6)
		m.user.facing=Vector3.FORWARD
		receiver.position=Vector3(0,0,-16)
		m.reset_ball(Vector3(0,0.12,0))
		m.cooldown=0
		m.carrier=m.user
		h.clear_input()
		if action=="LOB":
			var lob_key:=InputEventKey.new()
			lob_key.keycode=KEY_L
			lob_key.pressed=true
			h._input(lob_key)
		else:
			var press_at:Vector2=h.btns[action]*h.size
			h.touch(43,press_at,true)
			if action=="PAS": check(h.actions.is_empty(),"PAS waits for release")
			h.touch(43,press_at,false)
		check(h.actions.has(action),"input "+action)
		m.queue_user_kick(action,Vector3.FORWARD,h.shot_power)
		for frame in range(6): m.advance_kick_windup()
		peak=0
		for j in range(150):
			await physics_frame
			peak=maxf(peak,m.ball.position.y)
			if action=="ŞUT":
				if j>=20: break
			else:
				m.update_carrier(1.0/60.0)
				if m.carrier!=null: break
		print(action," peak=",peak," z=",m.ball.position.z)
		if action=="ŞUT":
			check(peak<0.4 and m.ball.position.z< -3 and absf(m.ball.position.x)<0.2,"low shot follows manual forward direction")
		else:
			check(m.carrier==receiver and (peak>1.4 if action=="LOB" else peak<0.45),"16m controlled "+action)
	for point in [Vector3(3.66,1.1,-50),Vector3(0,2.44,-50)]:
		m.reset_ball(point)
		m.ball.strike(Vector3.FORWARD,29,0.42)
		await ticks(10)
		check(m.ball.linear_velocity.z>0,"frame stops fast shot "+str(point))
	defending_keeper.position=Vector3(0,0,-50.5)
	defending_keeper.velocity=Vector3.ZERO
	defending_keeper.save_time=0
	m.reset_ball(Vector3(0,1.2,-44.5))
	m.ball.strike(Vector3.FORWARD,23,4.85)
	var saves_before:int=m.saves
	for i in range(24):
		await physics_frame
		m.keeper_step(defending_keeper,1.0,1.0/60)
		if m.saves>saves_before: break
	check(m.saves==saves_before+1 and m.ball.position.y>1.96,"keeper reaches high shot")
	m.reset_ball(Vector3(0,0.12,0))
	for p in m.players: p.position=Vector3(22,0,22)
	check(not m.check_jam(0.6),"isolated ball stays still")
	m.user.position=Vector3(-0.36,0,0)
	enemy.position=Vector3(0.36,0,0)
	check(not m.check_jam(0.2) and m.check_jam(0.26),"opposing players release jam after delay")
	m.reset_ball(Vector3(22,0.12,-30))
	m.carrier=m.user
	m.user.position=Vector3(22,0,-29.5)
	check(h.action_for("ARA PAS")=="ARA PAS" and h.action_for("ORTA")=="ORTA" and m.claim_lock>0.25,"separate wing through pass, cross and claim protection")
	var paths:Dictionary={}
	for variant in ["PLASE","GÜÇ","DIŞ","SERT","YÜKSEK","NORMAL"]:
		var cross:bool=variant in ["SERT","YÜKSEK","NORMAL"]
		var origin:=Vector3(22,0.12,-30) if cross else Vector3(0,0.12,0)
		m.reset_ball(origin)
		m.user.position=origin+Vector3(0,-0.1,0.6)
		m.carrier=m.user
		m.cooldown=0
		h.clear_input()
		var pos:Vector2=h.btns["ORTA" if cross else "ŞUT"]*h.size
		h.touch(7,pos,true)
		var drag:=InputEventScreenDrag.new()
		drag.index=7
		drag.position=pos+Vector2(0,70)
		if variant in ["GÜÇ","YÜKSEK"]: drag.position=pos+Vector2(0,-70)
		if variant=="DIŞ": drag.position=pos+Vector2(70,0)
		if variant!="NORMAL": h._input(drag)
		h.touch(7,drag.position,false)
		m.queue_user_kick(h.actions[0],Vector3.FORWARD,0.72)
		for frame in range(6): m.advance_kick_windup()
		await ticks(30)
		paths[variant]=m.ball.position-origin
	print("TRAJECTORIES ",paths)
	check(paths["PLASE"].x*paths["DIŞ"].x<0 and absf(paths["PLASE"].x-paths["DIŞ"].x)>1,"swipe produces opposite curves")
	check(paths["GÜÇ"].z<paths["PLASE"].z-2,"power travels faster")
	check(paths["SERT"].y<0.4 and paths["YÜKSEK"].y>paths["NORMAL"].y+0.5,"three cross heights")
	m.queue_free()
	await process_frame
	print("Live match failures: ",failures)
	quit(1 if failures else 0)
