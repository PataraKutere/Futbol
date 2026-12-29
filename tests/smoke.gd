extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ",label)
	else:
		failures += 1
		push_error("FAIL "+label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var match_scene = load("res://main.tscn").instantiate()
	root.add_child(match_scene)
	await physics_frame
	match_scene.set_physics_process(false)
	check(match_scene.players.size()==22,"11v11 roster")
	check(match_scene.user.team==0,"single controlled player")
	check(match_scene.ball.mass==0.43 or absf(match_scene.ball.mass-0.43)<0.001,"ball mass")
	check(match_scene.camera.current,"follow camera")
	check(is_equal_approx(match_scene.ball.get_child(0).shape.radius,0.11),"regulation ball radius")
	check(match_scene.user.knees.size()==2 and match_scene.user.ankles.size()==2 and match_scene.user.elbows.size()==2,"articulated rig")
	var other = match_scene.players[1]
	check(match_scene.user.mesh_cache["jersey"]==other.mesh_cache["jersey"],"shared garment mesh")
	match_scene.user.pose_leg(0,0.22,0.08)
	check(match_scene.user.knees[0].rotation.x<0,"knee flexion")
	match_scene.user.animate(0.1,0)
	check(match_scene.user.gait==0,"idle pose")
	var hud = match_scene.controls
	hud.touch(0,hud.size*Vector2(0.15,0.77),true)
	hud.touch(1,hud.btns["DEPAR"]*hud.size,true)
	check(hud.stick_id==0 and hud.sprint,"simultaneous sprint and movement")
	hud.touch(1,Vector2.ZERO,false)
	check(hud.stick_id==0 and not hud.sprint,"independent touch release")
	hud.touch(0,Vector2.ZERO,false)
	check(hud.stick_id==-1,"joystick released")
	hud.touch(2,hud.btns["ŞUT"]*hud.size,true)
	hud._process(0.4)
	check(hud.shot_finger==2 and hud.shot_hold>0.4,"shot charge")
	hud.touch(2,Vector2.ZERO,false)
	check(hud.actions.has("ŞUT") and hud.shot_power>0.4,"shot release")
	hud.actions.clear()
	var target: Vector3 = match_scene.pass_target(match_scene.user,true)
	check(absf(target.x)<=34 and absf(target.z)<=52.5,"through pass stays in pitch")
	match_scene.ball.position = match_scene.user.position+Vector3(0,0.25,-0.8)
	match_scene.cooldown = 0.0
	check(match_scene.kick(match_scene.user,Vector3(0,0,-31),19,2.6),"shot accepted")
	check(not match_scene.kick(match_scene.user,Vector3(0,0,-31),19,2.6),"kick cooldown")
	check(match_scene.user.kick_time>0.0,"kick animation")
	check(match_scene.carrier==null,"release possession on shot")
	match_scene.cooldown=0
	match_scene.ball.position = match_scene.user.position+Vector3(0,1.5,-0.5)
	check(not match_scene.kick(match_scene.user,Vector3(0,0,-31),19,2.6),"reject unreachable high ball")
	match_scene.ball.position = match_scene.user.position+Vector3(0,0.12,-0.5)
	match_scene.ball.linear_velocity = Vector3.ZERO
	match_scene.touch_delay=0
	match_scene.update_carrier(0.016)
	check(match_scene.carrier==match_scene.user,"near-ball possession")
	match_scene.ball.position = match_scene.user.position+Vector3(0,0.12,-4)
	match_scene.update_carrier(0.016)
	check(match_scene.carrier==null,"possession breaks beyond reach")
	match_scene.ball.position = Vector3(0,0.25,-53)
	match_scene._physics_process(0.016)
	check(match_scene.score[0]==1,"goal counted")
	var m=match_scene
	m.resume_play(7)
	m.ball.position=Vector3(0,0.12,0)
	m.players[11].position=Vector3(4,0,0)
	check(not m.safe_lane(m.user,Vector3(8,0,0)),"blocked pass")
	m.players[11].position=Vector3(4,0,-6)
	check(m.safe_lane(m.user,Vector3(8,0,0)),"open pass")
	var keeper=m.players[10]
	keeper.position=Vector3(0,0,29)
	m.ball.position=Vector3(0.4,1.2,28.8)
	m.ball.linear_velocity=Vector3(0,0,19)
	m.touch_delay=0
	m.keeper_step(keeper,-1,0.016)
	check(m.saves==1 and keeper.save_time>0,"keeper parry")
	m.reset_ball(Vector3(0,0.12,0))
	m.carrier=m.players[1]
	m.controls.actions.append("PAS")
	m.players[1].position=Vector3(0,0,0.3)
	m._physics_process(0.016)
	check(m.request>0,"delayed pass request")
	m.reset_ball(Vector3(0,0.12,0))
	check(m.request==0,"cancel on restart")
	check(m.referee!=null and not m.players.has(m.referee),"neutral referee")
	m.players[1].position=Vector3(0,0,-48)
	m.snapshot(m.user)
	check(m.flagged.has(m.players[1]),"beyond second last defender")
	m.players[1].position.z=3
	check(m.flagged.has(m.players[1]),"snapshot retained")
	m.snapshot(m.user)
	check(not m.flagged.has(m.players[1]),"own half exempt")
	for test in [[Vector3(34.3,0.12,2),0,"Taç",1],[Vector3(6,0.12,-53),1,"Korner",0],[Vector3(6,0.12,-53),0,"Aut",1],[Vector3(0,3,53),0,"Korner",1]]:
		m.last_touch=test[1]
		m.ball.position=test[0]
		m.boundary()
		check(m.restart==test[2] and m.taker.team==test[3],test[2]+" ownership")
		m.resume_play(7.0)
		check(not m.ball.freeze and m.cooldown>0,"restart released")
	m.user.position=Vector3(0,0,-36.1)
	m.foul(m.user)
	check(m.restart=="Penaltı" and m.spot.z==-41.5,"penalty spot")
	m.resume_play(7)
	m.user.position=Vector3(0,0,-35.9)
	m.foul(m.user)
	check(m.restart=="Serbest vuruş","outside box")
	m.resume_play(7)
	m.clock=120
	m._physics_process(0.016)
	check(m.half and m.restart=="Santra" and m.taker.team==1,"second half")
	hud.size=Vector2(1280,576)
	hud.layout()
	for k in hud.btns:
		var center:Vector2=hud.btns[k]*hud.size
		check(Rect2(Vector2(56,56),hud.size-Vector2(112,112)).has_point(center),"20:9 "+k)
	hud.touch(7,Vector2(120,420),true)
	hud.touch(8,hud.btns["DEPAR"]*hud.size,true)
	hud.touch(9,hud.camera_button().get_center(),true)
	check(hud.mode==1 and hud.sprint and hud.stick_id==7,"camera during sprint")
	hud.clear_input()
	check(not hud.sprint and hud.stick_id==-1,"focus loss")
	for mode in range(3):
		hud.mode=mode
		m.camera_step(0.016)
		check(m.camera.is_position_in_frustum(m.user.position+Vector3.UP),"camera framing "+str(mode))
		check(hud.radar_point(Vector3.ZERO)==Vector2(640,502),"radar center "+str(mode))
	check(m.find_children("*","MultiMeshInstance3D",false,false).size()>=4,"pitch batches")
	match_scene.queue_free()
	await process_frame
	print("Failures: ",failures)
	quit(1 if failures else 0)
