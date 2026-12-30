extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failed:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,message:String)->void:
	checks+=1
	if ok: print("PASS PRESENTATION_POLISH ",message)
	else:
		failed+=1
		push_error("FAIL PRESENTATION_POLISH "+message)
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.controls.mode=0
	m.stop_play("Serbest vuruş",0,Vector3(1,0,-24))
	m.resume_play(0.01)
	check(m.camera.v_offset==0 and m.camera.is_position_in_frustum(m.spot),"clean immediately responsive restart framing")
	m.user.position=m.taker.position
	m.set_piece_aim(Vector2(1,0))
	m.set_piece_fire()
	m.resume_play(0.3)
	check(m.restart=="" and not m.ball.freeze and m.camera_recovery_remaining>0,"accepted set piece captures actual view and instant live ball")
	var before:Vector3=m.camera.position
	var rng_before:int=m.match_rng.state
	var ball_velocity:Vector3=m.ball.linear_velocity
	m.camera_step(1.0/60)
	check(m.camera_recovery_remaining>0 and m.camera.position.distance_to(before)<1.0,"near recovery eases without first-frame snap")
	for i in range(20):
		m.camera_step(1.0/60)
	check(m.camera_recovery_remaining==0 and m.camera.is_position_in_frustum(m.user.position+Vector3.UP),"near recovery always completes and tracks player")
	check(m.match_rng.state==rng_before and m.ball.linear_velocity.is_equal_approx(ball_velocity),"presentation does not write RNG or ball physics")
	m.camera_recovery_remaining=m.CAMERA_RECOVERY_TIME
	m.camera_recovery_mode=0
	m.controls.mode=1
	m.camera_step(1.0/60)
	check(m.camera_recovery_remaining==0 and m.camera.is_position_in_frustum(m.user.position+Vector3.UP),"explicit side camera change immediately usable")
	m.camera_recovery_remaining=m.CAMERA_RECOVERY_TIME
	m.camera_recovery_mode=1
	m.camera_recovery_from=Transform3D(Basis.IDENTITY,Vector3(0,10,150))
	m.camera_step(1.0/60)
	check(m.camera_recovery_remaining==0 and m.camera.is_position_in_frustum(m.user.position+Vector3.UP),"remote restart cuts to playable framing")
	m.camera_recovery_remaining=m.CAMERA_RECOVERY_TIME
	m.stop_play("Taç",1,Vector3(34,0,0))
	check(m.camera_recovery_remaining==0,"new whistle clears stale recovery")
	var s=m.sounds
	s.set_stoppage(false)
	s._process(2.0)
	var gasps:int=s.cue_count.get("gasp",0)
	s.ball_contact("shot",Vector3(0,0,0),0)
	check(int(s.cue_count.get("gasp",0))==gasps,"midfield shot doesn't fake dangerous crowd reaction")
	s._process(1.0)
	s.ball_contact("shot",Vector3(4,0,-42),0)
	check(int(s.cue_count.get("gasp",0))==gasps+1,"genuine near-goal shot generates crowd reaction")
	s._process(1.0)
	s.ball_contact("shot",Vector3(-4,0,42),1)
	check(int(s.cue_count.get("gasp",0))==gasps+2,"opposition shot respects attacking direction")
	s._process(1.0)
	s.ball_contact("pass",Vector3(0,0,-45),0)
	check(int(s.cue_count.get("gasp",0))==gasps+2,"ordinary passing doesn't generate gasp")
	s.play("whistle")
	s.ball_contact("shot",Vector3(0,0,-45),0)
	check(int(s.cue_count.get("gasp",0))==gasps+2 and s.duck_hold>0,"whistle has priority over secondary crowd reaction")
	check(s.voices.gasp.max_polyphony==1 and not s.voices.gasp.stream.loop,"no additional crowd voices or loops")
	m.queue_free()
	await process_frame
	print("PRESENTATION_POLISH: %d/%d" % [checks-failed,checks])
	quit(1 if failed else 0)
