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
	check(match_scene.players.size()==10,"5v5 roster")
	check(match_scene.user.team==0,"single controlled player")
	check(match_scene.ball.mass==0.43 or absf(match_scene.ball.mass-0.43)<0.001,"ball mass")
	check(match_scene.camera.current,"follow camera")
	var hud = match_scene.controls
	hud.touch(0,hud.size*Vector2(0.15,0.77),true)
	hud.touch(1,hud.btns["DEPAR"]*hud.size,true)
	check(hud.stick_id==0 and hud.sprint,"simultaneous sprint and movement")
	hud.touch(1,Vector2.ZERO,false)
	check(hud.stick_id==0 and not hud.sprint,"independent touch release")
	hud.touch(0,Vector2.ZERO,false)
	check(hud.stick_id==-1,"joystick released")
	match_scene.ball.position = match_scene.user.position+Vector3(0,0.25,-0.8)
	match_scene.cooldown = 0.0
	check(match_scene.kick(match_scene.user,Vector3(0,0,-31),19,2.6),"shot accepted")
	check(not match_scene.kick(match_scene.user,Vector3(0,0,-31),19,2.6),"kick cooldown")
	match_scene.ball.position = Vector3(0,0.25,-31.5)
	match_scene._physics_process(0.016)
	check(match_scene.score[0]==1,"goal counted")
	match_scene.queue_free()
	await process_frame
	print("Failures: ",failures)
	quit(1 if failures else 0)
