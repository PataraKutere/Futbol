extends SceneTree
## Native screen acceptance. All production views; isolated fixture saves.
## Optional renderer captures use actual Vulkan frames, not mockup bitmaps.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const WeeklyDriver=preload("res://tests/weekly_230_driver.gd")
const PATH:="user://career_ui_220.json"
const PROFILE_PATH:="user://career_ui_220_profile.json"
var checks:=0
var failures:=0
var render_proof:=false
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CAREER_UI_220 ",label)
	else:
		failures+=1
		push_error("CAREER_UI_220 "+label)
func settle()->void:
	for i in 12: await process_frame
func screenshot(name:String)->void:
	if not render_proof: return
	for i in 15: await process_frame
	await RenderingServer.frame_post_draw
	var directory:="user://visual_career_ui_220/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var img:=root.get_texture().get_image()
	check(not img.is_empty() and img.get_size()==Vector2i(1280,576) and img.save_png(directory+name+".png")==OK,"actual Mobile Vulkan capture "+name)
func pro()->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"
	d.club="anadolu"
	d.trust=78
	d.contract={"club":d.club,"salary":Career.club(d.club).salary,"seasons":1}
	d.league=League.fresh(d.club)
	d.season_objective=Career.Depth.new_objective(d.club,1)
	d.season_journey=Career.SeasonJourney.new_tracker(d.club,1,"ST")
	Career.normalize_competitions(d)
	return d
func game()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":216.0,"pass_attempts":9,"pass_completed":8,"shots":3,"on_target":2,"goals":1,"assists":1,"recoveries":2},true)
	return e
func click(button:Button)->void:
	var pos:=button.get_global_rect().get_center()
	for press in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=press
		ev.position=pos
		ev.global_position=pos
		root.push_input(ev,true)
		await process_frame
	await settle()
func set_career(state:Dictionary)->void:
	Career.current=state.duplicate(true)
	Career.session={}
	Career.weekly_drill_ticket={}
	check(Career.persist(Career.current),"isolated career fixture")
func run()->void:
	render_proof="--render-proof" in OS.get_cmdline_user_args()
	if render_proof: check(RenderingServer.get_rendering_device()!=null and RenderingServer.get_current_rendering_driver_name()=="vulkan","real Mobile Vulkan")
	Career.save_path=PATH
	Profile.save_path=PROFILE_PATH
	Profile.current=Profile.defaults()
	Profile.current.merge({"first":"Berat","last":"Demir","age":19,"height":178,"weight":72,"role":"ST"},true)
	for stat in Profile.STATS: Profile.current[stat]=78
	var played:=pro()
	for i in 4: played=Career.apply_result(played,"starter",game(),"ST",[2,0])
	var season:=played.duplicate(true)
	for i in range(4,League.WEEKS): season=Career.apply_result(season,"starter",game(),"ST",[2,0])
	# The root window is the production viewport and remains resizeable.
	for extent in [Vector2i(1280,576),Vector2i(1280,720),Vector2i(1024,576)]:
		root.size=extent
		set_career(season)
		var old:=FileAccess.get_sha256(PATH)
		var hub=load("res://career.tscn").instantiate()
		root.add_child(hub)
		await settle()
		hub.jump_to("market")
		await settle()
		var layout:=hub.find_child("CareerTransferLayout",true,false) as Control
		var chart:Control=hub.find_child("CareerTransferFormChart",true,false)
		var avg:=hub.find_child("CareerTransferFormAverage",true,false) as Label
		check(layout!=null and chart!=null and chart.tracker.entries==Career.SeasonJourney.tracker_for(Career.current,"ST").entries and avg.text=="%.1f / 10"%Career.season_average(season),"actual completed-season form values "+str(extent))
		check(layout.get_global_rect().position.x>=hub.scroll.get_global_rect().position.x and layout.get_global_rect().end.x<=hub.scroll.get_global_rect().end.x+1.0,"responsive transfer rails width "+str(extent))
		for offer in Career.offers(Profile.current,Career.current):
			var key:=str(offer.id).replace(":","_")
			var salary:=hub.find_child("OfferSalary_"+key,true,false) as Label
			var action:=hub.find_child("ContractReview_"+key,true,false) as Button
			hub.scroll.ensure_control_visible(action)
			await settle()
			check(salary!=null and salary.text=="₺%d"%offer.salary and action.size.y>=48 and hub.scroll.get_global_rect().encloses(action.get_global_rect()),"truthful offer and accessible review "+key+" "+str(extent))
		check(FileAccess.get_sha256(PATH)==old,"transfer view never mutates save "+str(extent))
		if extent==Vector2i(1280,576):
			hub.jump_to("market")
			await settle()
			await screenshot("01_transfer_merkezi")
		hub.queue_free()
		await settle()
		set_career(played)
		old=FileAccess.get_sha256(PATH)
		set_meta("edo_home_section","training")
		hub=load("res://career.tscn").instantiate()
		root.add_child(hub)
		await settle()
		var reward:=hub.find_child("WeeklyMaximumReward",true,false) as Label
		check(hub.scroll.scroll_vertical>0 and not has_meta("edo_home_section") and hub.active_navigation=="training","entry route lands on weekly training once "+str(extent))
		check(reward!=null and reward.text=="+30 XP","real unused reward cap "+str(extent))
		for names in ["WeeklyDrillButton","WeeklyShotButton","WeeklySprintButton","WeeklyDribbleButton"]:
			var action:=hub.find_child(names,true,false) as Button
			hub.scroll.ensure_control_visible(action)
			await settle()
			check(action!=null and not action.disabled and action.size.y>=48 and hub.scroll.get_global_rect().encloses(action.get_global_rect()),"actual weekly action accessible "+names+" "+str(extent))
		check(FileAccess.get_sha256(PATH)==old,"weekly selector read-only "+str(extent))
		if extent==Vector2i(1280,576):
			hub.jump_to("training")
			await settle()
			await screenshot("02_haftalik_secim")
		hub.queue_free()
		await settle()
	# Actual redesigned weekly scene, real touch/charge, visual numbered result badges.
	root.size=Vector2i(1280,576)
	set_career(played)
	var before:=FileAccess.get_sha256(PATH)
	check(not Career.begin_weekly_drill("pass",true).is_empty(),"actual practice ticket")
	var training=load("res://training.tscn").instantiate()
	root.add_child(training)
	await settle()
	check(training.state_label.text=="HAZIR" and training.attempt_badges.size()==6,"real ready state and six available numbered attempts")
	var driver=WeeklyDriver.new(self)
	var attempt:Dictionary=await driver.delivery(training,true)
	check(attempt.launched and attempt.launch_state=="TOP OYUNDA" and attempt.independent and attempt.charge>0.8 and attempt.aim_error<0.16,"actual field tap + independent charge release changes state")
	check(training.attempts==1 and (training.attempt_badges[0].text.contains("✓") or training.attempt_badges[0].text.contains("×")),"actual physical result updates first attempt badge")
	check(FileAccess.get_sha256(PATH)==before,"practice still no XP/save mutation")
	await screenshot("03_haftalik_saha")
	training.queue_free()
	await settle()
	# Deterministic measurement fixture routed through actual production
	# finishing functions; separate creator_onboarding suite drives all input.
	if FileAccess.file_exists(PROFILE_PATH): DirAccess.remove_absolute(ProjectSettings.globalize_path(PROFILE_PATH))
	for extent in [Vector2i(1280,576),Vector2i(1280,720),Vector2i(1024,576)]:
		root.size=extent
		var creator=load("res://creator.tscn").instantiate()
		root.add_child(creator)
		await settle()
		creator.data.merge({"first":"Berat","last":"Demir","role":"ST","height":178,"weight":72},true)
		creator.show_training()
		creator.hits=8
		creator.finish_juggling(false)
		creator.accuracy=[4,4]
		creator.finish_ball_test(false)
		creator.finish_ball_test(false)
		creator.sprint_taps=40
		creator.finish_sprint(false)
		creator.slalom_hits=6
		creator.finish_slalom(false)
		await settle()
		check(creator.results_panel.visible and creator.result_stats_box.visible and creator.test_status.text=="56 GEN","actual final calculation 56 GEN "+str(extent))
		var expected:Dictionary={"dribble":58,"pass":62,"shot":58,"speed":54,"stamina":53,"physical":51,"defense":49}
		var exact:=true
		for stat in expected:
			var stat_label:=creator.find_child("CreatorFinalStat_"+stat,true,false) as Label
			var bar:=creator.find_child("CreatorFinalBar_"+stat,true,false) as ProgressBar
			exact=exact and stat_label!=null and stat_label.text==str(expected[stat]) and bar.value==float(expected[stat]) and creator.data[stat]==expected[stat]
		check(exact,"all seven displayed values match production formula "+str(extent))
		var screen:=root.get_visible_rect()
		print("CREATOR FINAL LAYOUT ",extent," screen=",screen," results=",creator.results_panel.get_global_rect()," stats=",creator.result_stats_box.get_global_rect()," action=",creator.start.get_global_rect()," guide=",creator.test_panel.get_global_rect())

		check(screen.encloses(creator.results_panel.get_global_rect()) and screen.encloses(creator.result_stats_box.get_global_rect()) and screen.encloses(creator.start.get_global_rect()) and not creator.results_panel.get_global_rect().intersects(creator.test_panel.get_global_rect()),"all three final panels/CTA visible without clipping "+str(extent))
		check(not FileAccess.file_exists(PROFILE_PATH),"review never saves without explicit press")
		if extent==Vector2i(1280,576): await screenshot("04_futbolcu_sonuclari")
		creator.queue_free()
		await settle()
	for path in [PATH,PROFILE_PATH]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("CAREER_UI_220 ",checks-failures,"/",checks)
	quit(failures)
