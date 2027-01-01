extends SceneTree
const Duration=preload("res://scripts/match_duration.gd")
const Preferences=preload("res://scripts/control_preferences.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Player=preload("res://scripts/player.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MATCH_DURATION ",label)
	else:
		failures+=1
		push_error("FAIL MATCH_DURATION "+label)
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var old_minutes:=Preferences.get_match_minutes()
	var path:="user://duration_test_preferences.cfg"
	DirAccess.remove_absolute(path)
	check(Preferences.get_match_minutes(path)==4 and Duration.DEFAULT_SECONDS==240,"missing preference retains original 240 active seconds")
	check(Preferences.set_match_minutes(6,path)==OK and Preferences.get_match_minutes(path)==6,"six minute preference persists")
	check(Preferences.set_percent(110,path)==OK and Preferences.set_preset("Sert",path)==OK and Preferences.get_match_minutes(path)==6,"other controls do not overwrite duration")
	check(Preferences.set_match_minutes(8,path)==OK and Preferences.get_percent(path)==110 and Preferences.get_preset(path)=="Sert","duration does not overwrite existing control preferences")
	check(Preferences.set_match_minutes(5,path)==ERR_INVALID_PARAMETER and Preferences.get_match_minutes(path)==8,"unsupported value rejects writes")
	var config:=ConfigFile.new()
	config.load(path)
	config.set_value("match","duration_minutes",6.25)
	config.save(path)
	check(Preferences.get_match_minutes(path)==4 and Duration.valid_seconds(900)==240,"invalid persisted duration falls back safely")
	DirAccess.remove_absolute(path)
	check(Duration.lock_seconds(8,{},true)==240 and Duration.lock_seconds(8,{"match_duration_seconds":360},true)==360,"old resume ignores menu and new resume locks selected duration")
	check(Duration.reference_clock(360.0,360)==240.0 and Duration.reference_clock(480.0,480)==240.0 and Duration.reference_clock(123.456,240)==123.456,"90 displayed minutes equivalent across modes")
	root.size=Vector2i(1280,576)
	var menu=load("res://entry.tscn").instantiate()
	root.add_child(menu)
	for i in range(3): await process_frame
	var visible_slots:bool=menu.find_child("MainMenuScroll",true,false).get_global_rect().encloses(menu.list.get_global_rect())
	menu.open_settings()
	for i in range(3): await process_frame
	var choice:OptionButton=menu.find_child("MatchDuration",true,false)
	check(choice!=null and choice.item_count==3 and choice.get_item_id(0)==4 and choice.get_item_id(1)==6 and choice.get_item_id(2)==8,"actual main menu exposes 4/6/8 minutes")
	var lab:Control=menu.find_child("FirstTouchLab",true,false)
	var modal_scroll:ScrollContainer=menu.find_child("SettingsModalScroll",true,false)
	modal_scroll.ensure_control_visible(choice)
	for i in range(3): await process_frame
	var choice_fits:=modal_scroll.get_global_rect().encloses(choice.get_global_rect())
	modal_scroll.ensure_control_visible(lab)
	for i in range(3): await process_frame
	check(visible_slots and choice_fits and modal_scroll.get_global_rect().encloses(lab.get_global_rect()) and root.get_visible_rect().encloses(menu.settings_window.get_global_rect()),"all career slots and both scrollable settings controls fit actual 20:9 viewport")
	choice.select(1)
	choice.item_selected.emit(1)
	check(Preferences.get_match_minutes()==6,"menu choice persists for next match")
	menu.queue_free()
	await process_frame
	# A real career match at 360 active seconds, isolated save fixture.
	var previous_save_path:=Career.save_path
	Career.save_path="user://duration_test_career.json"
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.session={"kind":"trial","club":"marmara","serial":1}
	Profile.current=Profile.defaults()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	check(m.match_duration_seconds==360 and is_equal_approx(m.user.stamina_clock_scale,2.0/3.0),"new six minute career locks duration and athlete fatigue rate")
	Preferences.set_match_minutes(8)
	check(m.match_duration_seconds==360,"menu changes cannot alter active match")
	m.clock=299.9
	m.score.assign([0,0])
	m.update_match_atmosphere()
	check(m.critical_atmosphere==0.0,"minute 75 atmosphere not triggered prematurely")
	m.clock=300.1
	m.update_match_atmosphere()
	check(m.critical_atmosphere>0.29 and m.controls.critical_tint_strength()>0.0,"75th minute atmosphere reaches true duration-scaled clock")
	m.clock=180.0
	m.user.stamina=0.5
	m.update_kit_wear()
	check(absf(m.user.match_wear-Player.wear_amount(120.0,0.5))<0.007,"wear uses display-equivalent elapsed time")
	var role_load:=0.78 if m.user.identity.get("role","ST")=="GK" else (1.06 if m.user.identity.get("role","ST") in ["LW","RW","LB","RB","CM"] else 0.96)
	var expected_stamina:float=m.user.stamina-0.0155*role_load/60.0/clampf(m.user.skill("stamina"),0.7,1.4)*(2.0/3.0)
	m.user.drive(Vector3.FORWARD,true,1.0/60.0)
	check(is_equal_approx(m.user.stamina,expected_stamina),"actual athlete sprint drains scaled fatigue only")
	m.clock=179.995
	m.half=false
	m.restart=""
	m.ball.freeze=false
	var old_stats:float=m.career_stats.seconds
	var old_real:float=m.career_stats.real_seconds
	m._physics_process(1.0/60.0)
	check(m.half and m.restart=="Santra","real halftime occurs at 180 seconds in six minute mode")
	check(is_equal_approx(m.career_stats.seconds-old_stats,(1.0/60.0)*(2.0/3.0)) and is_equal_approx(m.career_stats.real_seconds-old_real,1.0/60.0),"career legacy-equivalent minutes and actual active time tracked separately")
	m.user.stamina=0.15
	m.user.sprint_recovery_locked=true
	var snapshot:Dictionary=m.match_resume_snapshot()
	check(bool(snapshot.athletes[m.players.find(m.user)].get("sprint_recovery_locked",false)),"exhaustion latch serialized only while active")
	check(snapshot.get("match_duration_seconds")==360 and snapshot.stats.get("match_duration_seconds")==360,"suspension stores optional duration and actual career time")
	Career.session["resume"]=snapshot
	check(Career.save_resume(),"long match resume serialized to isolated disk")
	var saved_clock:float=m.clock
	m.queue_free()
	await process_frame
	Career.session={}
	Career.load_resume()
	check(Career.session.has("resume") and Career.session.resume.get("match_duration_seconds")==360,"duration survives actual suspended match reload")
	var resumed=load("res://main.tscn").instantiate()
	root.add_child(resumed)
	await physics_frame
	resumed.set_physics_process(false)
	check(resumed.match_duration_seconds==360 and is_equal_approx(resumed.user.stamina_clock_scale,2.0/3.0) and absf(resumed.clock-saved_clock)<0.034,"resumed match retains duration despite eight-minute preference")
	check(resumed.user.sprint_recovery_locked and not resumed.user.sprint_available() and is_equal_approx(resumed.user.stamina,0.15),"actual resume preserves exhausted recovery window")
	var legacy:Dictionary=resumed.match_resume_snapshot()
	legacy.erase("match_duration_seconds")
	legacy.stats.erase("match_duration_seconds")
	legacy.stats.erase("real_seconds")
	resumed.queue_free()
	await process_frame
	Career.session["resume"]=legacy
	var old=load("res://main.tscn").instantiate()
	root.add_child(old)
	await physics_frame
	old.set_physics_process(false)
	check(old.match_duration_seconds==240 and old.user.stamina_clock_scale==1.0,"legacy resume missing duration defaults original")
	check(not old.match_resume_snapshot().has("match_duration_seconds") and not old.career_stats.has("real_seconds"),"default save does not gain optional longer-match fields")
	old.queue_free()
	await process_frame
	Career.clear_resume()
	Career.save_path=previous_save_path
	Career.session={}
	Career.current={}
	Profile.current={}
	var eight=load("res://main.tscn").instantiate()
	root.add_child(eight)
	await physics_frame
	eight.set_physics_process(false)
	check(eight.match_duration_seconds==480 and eight.user.stamina_clock_scale==0.5,"new eight-minute match uses selected duration")
	eight.clock=479.995
	eight.half=true
	eight.restart=""
	eight.ball.freeze=false
	eight._physics_process(1.0/60.0)
	check(eight.finished and eight.clock>=480.0 and eight.controls.hud.begins_with("90:00"),"actual eight-minute finish at 90 displayed minutes")
	eight.queue_free()
	await process_frame
	# Same seeded substitution decision must occur at the same displayed minute.
	var had_seed:=OS.has_environment("FUTBOL_MATCH_SEED")
	var prior_seed:=OS.get_environment("FUTBOL_MATCH_SEED")
	OS.set_environment("FUTBOL_MATCH_SEED","2290")
	Preferences.set_match_minutes(4)
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.session={"kind":"bench","club":"marmara","serial":1}
	Profile.current=Profile.defaults()
	var four_bench=load("res://main.tscn").instantiate()
	root.add_child(four_bench)
	await physics_frame
	four_bench.set_physics_process(false)
	var original_sub:float=four_bench.sub_at
	four_bench.queue_free()
	await process_frame
	Preferences.set_match_minutes(8)
	Career.session={"kind":"bench","club":"marmara","serial":1}
	var long_bench=load("res://main.tscn").instantiate()
	root.add_child(long_bench)
	await physics_frame
	long_bench.set_physics_process(false)
	check(not long_bench.on_field and is_equal_approx(long_bench.sub_at,original_sub*2.0) and long_bench.substitute.stamina_clock_scale==0.5,"same seeded bench choice scales to same visible minute")
	long_bench.half=true
	long_bench.score.assign([1,0])
	long_bench.clock=long_bench.sub_at+15.9
	long_bench.restart=""
	long_bench.ball.freeze=false
	long_bench._physics_process(1.0/60.0)
	check(not long_bench.on_field,"score-dependent substitution delay scales in longer match")
	long_bench.clock=long_bench.sub_at+16.0
	long_bench.restart=""
	long_bench.ball.freeze=false
	long_bench._physics_process(1.0/60.0)
	check(long_bench.on_field and long_bench.user.stamina_clock_scale==0.5,"actual substitution at scaled delay preserves fatigue profile")
	long_bench.queue_free()
	await process_frame
	if had_seed: OS.set_environment("FUTBOL_MATCH_SEED",prior_seed)
	else: OS.unset_environment("FUTBOL_MATCH_SEED")
	Career.session={}
	Career.current={}
	Profile.current={}
	Preferences.set_match_minutes(old_minutes)
	print("MATCH_DURATION ",checks-failures,"/",checks)
	quit(1 if failures else 0)
