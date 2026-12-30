extends SceneTree
## Integration of the real match event path with broadcast metadata. No
## synthetic score increments, synthetic xG probabilities or physics changes.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Preferences=preload("res://scripts/control_preferences.gd")
var checks:=0
var failures:=0

func _initialize()->void:
	call_deferred("run")

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MATCH_PRESENTATION ",label)
	else:
		failures+=1
		push_error("FAIL MATCH_PRESENTATION "+label)

func prepare(m,at:Vector3,p) -> void:
	m.restart=""
	m.reset_ball(at)
	m.ball.freeze=false
	p.position=Vector3(at.x,0.02,at.z+0.45)
	p.velocity=Vector3.ZERO
	m.cooldown=0.0
	m.touch_delay=0.0
	m.carrier=p

func run()->void:
	Career.session={}
	Profile.current={}
	var previous:=Preferences.get_preset()
	Preferences.set_preset("Sert")
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var shooter=m.user
	var keeper=m.players[21]
	m.clock=100.0
	prepare(m,Vector3(0,0.14,-47.0),shooter)
	m.queued_action="ŞUT"
	m.queued_style="GÜÇ"
	check(m.kick(shooter,Vector3(0,0,-52.5),24.0,0.55,0.0,"shot"),"real accepted shot")
	check(m.shot_summary.is_empty() and not m.active_shot.is_empty(),"no fake result before ball event")
	var first:Dictionary=m.active_shot.duplicate(true)
	check(is_equal_approx(float(first.distance_m),5.5) and absf(float(first.speed_kmh)-86.42)<0.12 and first.style=="GÜÇ","measured origin and physical impulse metadata")
	check(float(first.quality)>0.0 and float(first.quality)<=0.70,"bounded geometric indicator")
	var initial_score:int=m.score[0]
	for frame in range(40):
		await physics_frame
		m.boundary()
		if m.score[0]>initial_score: break
	check(m.score[0]==initial_score+1 and m.shot_summary.get("result")=="goal" and m.shot_summary.get("serial")==first.serial,"physical goal-line crossing publishes actual goal")
	check(m.active_shot.is_empty(),"goal closes pending event")
	m.controls.update_presentation(0.1)
	check(m.controls.summary_title.begins_with("GOL"),"actual HUD consumes goal metadata")
	# Actual accepted shot near keeper then physical central glove/body save.
	m.clock=110.0
	prepare(m,Vector3(0,0.16,-50.05),shooter)
	keeper.position=Vector3(0,0.02,-50.5)
	keeper.velocity=Vector3.ZERO
	keeper.save_time=0
	keeper.dive_time=0
	m.queued_style="NORMAL"
	check(m.kick(shooter,Vector3(0,0,-52.5),18.0,0.2,0.0,"shot"),"second accepted shot")
	var second_serial:int=m.active_shot.serial
	var prior_saves:int=m.saves
	await physics_frame
	m.keeper_step(keeper,1.0,1.0/60.0)
	check(m.saves==prior_saves+1 and m.shot_summary.get("result")=="save" and m.shot_summary.get("serial")==second_serial,"keeper actual contact publishes save")
	check(m.score[0]==initial_score+1 and m.active_shot.is_empty(),"save does not invent score or stale event")
	m.controls.update_presentation(0.1)
	check(m.controls.summary_title.begins_with("KURTARIŞ"),"HUD consumes new save")
	# Team directions and ball origin, not fixed blue-team geometry.
	var rival=m.players[11]
	prepare(m,Vector3(0,0.14,47.0),rival)
	check(m.kick(rival,Vector3(0,0,52.5),20.0,0.1,0.0,"shot"),"opposing shot accepted")
	check(int(m.active_shot.team)==1 and is_equal_approx(float(m.active_shot.distance_m),5.5),"opposite goal center used")
	m.stop_play("Serbest vuruş",0,Vector3.ZERO)
	check(m.shot_summary.get("result")=="interrupted","whistle does not pretend shot went wide")
	# Real match clock and mix use same existing crowd voice. No new emitters.
	m.clock=199.9
	m.score.assign([0,0])
	m.update_match_atmosphere()
	check(m.critical_atmosphere==0.0 and m.sounds.critical_level==0.0,"no critical mix before minute 75")
	m.clock=232.0
	m.score.assign([1,0])
	m.sounds.set_stoppage(false)
	m.sounds.pressure(false)
	m.sounds.update_mix(2.0)
	var crowd_before:float=m.sounds.crowd_level
	m.update_match_atmosphere()
	m.sounds.update_mix(2.0)
	check(m.critical_atmosphere>0.0 and is_equal_approx(m.critical_atmosphere,m.sounds.critical_level) and m.sounds.crowd_level>crowd_before,"close late match gently increases real crowd gain")
	m.sounds.set_stoppage(true)
	m.sounds.update_mix(3.0)
	check(is_equal_approx(m.sounds.crowd_level,m.sounds.CROWD_STOPPED),"stoppage still overrides late crowd")
	m.score.assign([2,0])
	m.update_match_atmosphere()
	check(m.critical_atmosphere==0.0,"large lead removes edge atmosphere")
	# Press preset reaches actual camera interpolation and kit wear comes
	# from simulated elapsed time/stamina, not a separate fabricated clock.
	check(is_equal_approx(m.controls.camera_response_rate,9.4),"real match selected camera profile")
	m.previous_mode=m.controls.mode
	m.focus=Vector3.ZERO
	var p0:Vector3=m.camera.position
	m.camera_step(0.1)
	check(m.camera.position!=p0,"actual camera advances using profile")
	shooter.stamina=0.25
	rival.stamina=0.90
	m.update_kit_wear()
	check(shooter.match_wear>rival.match_wear and shooter.match_wear>0.5,"real clock/stamina produce independent fabric moisture")
	check(is_equal_approx(shooter.stamina,0.25) and is_equal_approx(rival.stamina,0.90),"presentation leaves physics stamina unchanged")
	m.queue_free()
	await process_frame
	Preferences.set_preset(previous)
	print("MATCH_PRESENTATION %d/%d passed"%[checks-failures,checks])
	quit(failures)
