extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const TestMatchSetup=preload("res://scripts/test_match_setup.gd")
const Link=preload("res://scripts/lan_link.gd")
const PATH:="user://match_pause_230.json"
const PROFILE_PATH:="user://match_pause_230_profile.json"
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MATCH_PAUSE_230 ",label)
	else: failures+=1; push_error("MATCH_PAUSE_230 "+label)
func settle(n:int=8)->void:
	for i in n: await process_frame
func ticks(n:int)->void:
	for i in n:
		await physics_frame
		OS.delay_msec(2)
func tap_hud(game:Node)->void:
	var pos:Vector2=game.controls.career_button().get_center()
	for press in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=3
		ev.position=pos
		ev.pressed=press
		root.push_input(ev,true)
		await process_frame
	await settle()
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
func pro()->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"
	d.club="anadolu"
	d.trust=55
	d.contract={"club":d.club,"salary":45000,"seasons":2}
	d.league=League.fresh(d.club)
	d.skill_points=5
	d.xp=24
	d.season_journey=Career.SeasonJourney.new_tracker(d.club,1,"ST")
	Career.normalize_competitions(d)
	return d
func capture(name:String)->void:
	if "--render-proof" not in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	var directory:="user://visual_match_pause_230/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var img:=root.get_texture().get_image()
	check(RenderingServer.get_rendering_device()!=null and not img.is_empty() and img.save_png(directory+name+".png")==OK,"actual Vulkan pause screen "+name)
func run()->void:
	Profile.current=Profile.defaults()
	Profile.current.merge({"first":"Berat","last":"Test","role":"ST"},true)
	Career.save_path=PATH
	Profile.save_path=PROFILE_PATH
	Career.current=pro()
	Career.session={}
	Career.clear_resume()
	check(Career.persist(Career.current) and Profile.save(Profile.current,PROFILE_PATH),"isolated slot before kickoff")
	var original:=Career.current.duplicate(true)
	var original_saved:=Career.load_saved(PATH)
	check(Career.begin() and Career.session.kind=="bench","actual league fixture starts on bench")
	var fixture:=Career.session.duplicate(true)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await ticks(6)
	game.restart=""
	game.ball.freeze=false
	game.bench_speed(4)
	check(game.rate==4 and Engine.time_scale==4.0,"real 4x bench rate")
	await tap_hud(game)
	check(paused and game.pause_owns_tree and game.pause_menu_open() and Engine.time_scale==1.0,"actual HUD touch pauses scene and normalizes modal speed")
	var menu:Node=game.exit_dialog
	check(root.get_visible_rect().encloses(menu.find_child("PauseCard",true,false).get_global_rect()) and menu.main_action.size.y>=48 and menu.second_action.size.y>=48,"native modal and touch targets fit viewport")
	await capture("01_duraklat")
	var frozen:Dictionary={"clock":game.clock,"position":game.ball.position,"velocity":game.ball.linear_velocity,"player":game.players[1].position,"phase":game.players[1].phase,"stamina":game.players[1].stamina,"stats":game.career_stats.duplicate(true),"restart":game.wait_time}
	var all_audio:=true
	var active_voices:=0
	for voice in game.pause_audio_states:
		if voice.playing:
			active_voices+=1
			all_audio=all_audio and voice.voice.stream_paused
	check(all_audio and game.pause_audio_states.size()>4 and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) and AudioServer.is_bus_mute(AudioServer.get_bus_index("Crowd")),"actual audio voices paused and both match buses muted (dummy active streams %d)"%active_voices)
	var wall:=Time.get_ticks_msec()
	await create_timer(0.24,true,false,true).timeout
	check(Time.get_ticks_msec()-wall>=180 and game.clock==frozen.clock and game.ball.position==frozen.position and game.ball.linear_velocity==frozen.velocity and game.players[1].position==frozen.player and game.players[1].phase==frozen.phase and game.players[1].stamina==frozen.stamina and game.career_stats==frozen.stats and game.wait_time==frozen.restart,"wall time passes without physics, animation, stamina or counters changing")
	check(FileAccess.file_exists(PATH+".match"),"paused career has real recoverable checkpoint")
	check(not Career.train(Profile.current,"speed") and Career.begin_weekly_drill("pass").is_empty() and not Career.set_agent_priority("earnings") and not Career.begin(),"all active career mutation routes blocked")
	var live:=Career.session.duplicate(true)
	Career.session={}
	check(not Career.train(Profile.current,"pass") and Career.session.has("resume") and Career.session.resume.clock==frozen.clock,"disk checkpoint rehydrates lock after session loss, cannot spend points")
	Career.session=live
	await click(menu.second_action)
	check(menu.confirming and menu.detail.text.contains("0-3") and paused,"exit requires explicit disclosed forfeit confirmation")
	await capture("02_ayrilma_onayi")
	await click(menu.main_action)
	check(not menu.confirming and paused and Career.current==original and Career.session==live,"cancel confirmation stays paused with exact unmodified career")
	await click(menu.main_action)
	check(not paused and not game.pause_menu_open() and game.rate==4 and game.bench_effective_rate==4 and Engine.time_scale==4.0,"continue restores actual requested bench speed")
	for i in 4: await physics_frame
	check(game.clock>frozen.clock and game.pause_audio_states.is_empty() and game.pause_bus_states.is_empty() and not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Crowd")),"simulation and audio resume")
	# Android back opens same native pause menu; second back resumes.
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()
	check(paused and game.pause_menu_open(),"Android back pause")
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()
	check(not paused and not game.pause_menu_open(),"Android second back continues")
	game.bench_speed(2)
	game.back_request()
	check(paused and Engine.time_scale==1.0,"2x bench uses normal-speed modal")
	game.back_request()
	check(not paused and Engine.time_scale==2.0 and game.rate==2,"2x bench pace restored exactly")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await settle()
	check(paused and game.pause_menu_open() and FileAccess.file_exists(PATH+".match"),"application background pauses and checkpoints")
	var resumed_snapshot:Dictionary=game.match_resume_snapshot()
	# Show a legacy/resume career dashboard in an independent viewport while
	# the match is frozen; actual previously saved fixture remains locked.
	var view:=SubViewport.new()
	view.size=Vector2i(1280,576)
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.process_mode=Node.PROCESS_MODE_ALWAYS
	root.add_child(view)
	Career.session["resume"]=resumed_snapshot
	var hub=load("res://career.tscn").instantiate()
	view.add_child(hub)
	await settle()
	var upgrade:=hub.find_child("CareerSkillUpgrade_speed",true,false) as Button
	var edit:=hub.find_child("CareerEditProfile",true,false) as Button
	var weekly:=hub.find_child("WeeklyDrillButtonPractice",true,false) as Button
	check(upgrade!=null and upgrade.disabled and edit.disabled and weekly!=null and weekly.disabled and hub.find_child("CareerResumeLocked",true,false)!=null,"real suspended career hub allows resume, not player edits/training/point spend")
	var profile_sha:=FileAccess.get_sha256(PROFILE_PATH)
	var creator=load("res://creator.tscn").instantiate()
	view.add_child(creator)
	await settle()
	creator.data.speed=75
	creator.save_and_continue()
	check(FileAccess.get_sha256(PROFILE_PATH)==profile_sha and creator.info.text.contains("Devam eden maç"),"direct creator entry cannot bypass active-fixture profile lock")
	view.queue_free()
	await settle()
	Career.session.erase("resume")
	menu=game.exit_dialog
	await click(menu.second_action)
	await click(menu.second_action)
	await settle()
	var result:=Career.load_saved(PATH)
	var own_match:Dictionary={}
	for row in result.league.history[-1]:
		if original.club in [row.home,row.away]: own_match=row
	var actual_score:=Vector2i(int(own_match.get("hs",-1)),int(own_match.get("as",-1))) if own_match.get("home","")==original.club else Vector2i(int(own_match.get("as",-1)),int(own_match.get("hs",-1)))
	check(result.league.round==1 and actual_score==Vector2i(0,3) and result.season_journey.entries[-1].kind=="forfeit","confirmed exit consumes actual league slot once as administrative result")
	check(result.matches==original.matches and result.xp==original.xp and result.skill_points==original.skill_points and result.last==original.last and result.training==original_saved.training,"forfeit no fictional personal result/XP/development award")
	check(Career.session.is_empty() and not FileAccess.file_exists(PATH+".match") and not paused and Engine.time_scale==1.0,"exit clears checkpoint, tree and bench rate")
	for i in 600:
		if current_scene!=null and current_scene.scene_file_path=="res://career.tscn" and get_first_node_in_group("scene_loading_overlay")==null: break
		await process_frame
		OS.delay_msec(2)
	check(current_scene!=null and current_scene.scene_file_path=="res://career.tscn","confirmed exit routes to actual career scene")
	check(Career.begin() and Career.session.get("week",0)==int(fixture.week)+1 and Career.session.get("opponent","")!=fixture.opponent,"cannot restart abandoned fixture")
	Career.session={}
	if current_scene!=null:
		current_scene.queue_free()
		await settle()
		current_scene=null
	# Legacy tryout fixture consumed without fake grades or rewards.
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.persist(Career.current)
	check(Career.begin() and Career.forfeit_active_match() and Career.current.trial_count==1 and Career.current.trial_engaged==0 and Career.current.xp==0,"tryout abandonment consumes one attempt, no stats or reward")
	check(Career.begin() and Career.forfeit_active_match() and Career.current.trial_count==0 and Career.current.academy_matches==2 and Career.current.xp==0,"second abandoned tryout fails selection without free progression")
	# Real cup fixtures consume the round on confirmed forfeit, not a fictional
	# played personal match/cap and never a free retry.
	Career.current=pro()
	for i in 4: Career.current.league=League.advance(Career.current.league,Career.current.club,[1,0])
	Career.current.national.country="Türkiye"
	Career.persist(Career.current)
	var cup_round:int=Career.current.league.round
	check(Career.begin_competition("club_cup",Profile.current) and Career.forfeit_active_match() and Career.current.club_cup.status=="eliminated" and Career.current.club_cup.history[-1].score==[0,3] and Career.current.xp==24 and Career.current.league.round==cup_round,"club cup forfeiture eliminates actual round only")
	check(Career.begin_competition("national",Profile.current) and Career.forfeit_active_match() and Career.current.national.status=="eliminated" and Career.current.national.history[-1].score==[0,3] and Career.current.national_caps==0 and Career.current.xp==24,"national forfeiture records no cap, prevents retry")
	# Test match has no career result or lock; existing profile/career saved
	# bytes survive real pause and confirmed return to main menu.
	var before_test:=FileAccess.get_sha256(PATH)
	TestMatchSetup.arm(TestMatchSetup.defaults())
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await ticks(5)
	check(not game.career_match and not game.test_match_config.is_empty(),"actual special test match scene")
	await tap_hud(game)
	check(paused and game.pause_menu_open() and Engine.time_scale==1.0,"1x test match pauses via HUD")
	menu=game.exit_dialog
	await click(menu.second_action)
	check(menu.detail.text.contains("test maçı"),"test exit explicitly discloses no career result")
	await click(menu.second_action)
	for i in 600:
		if current_scene!=null and current_scene.scene_file_path=="res://entry.tscn" and get_first_node_in_group("scene_loading_overlay")==null: break
		await process_frame
		OS.delay_msec(2)
	check(current_scene!=null and current_scene.scene_file_path=="res://entry.tscn" and not paused and FileAccess.get_sha256(PATH)==before_test and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Crowd")),"confirmed test exit returns actual main menu, saved career/audio restored")
	if current_scene!=null:
		current_scene.queue_free()
		await settle()
		current_scene=null
	# LAN: real independent loopback peers and production scene trees.
	var host=Link.new()
	var guest=Link.new()
	check(host.listen("127.0.0.1",240,38336,true) and guest.join("127.0.0.1",38336,true),"actual local TCP test peers")
	for i in 180:
		host.poll()
		guest.poll()
		if host.phase=="start" and guest.phase=="start": break
		await process_frame
		OS.delay_msec(2)
	if host.phase!="start" or guest.phase!="start":
		check(false,"LAN handshake")
		quit(1)
		return
	var views:Array=[]
	var peers:Array=[]
	for net in [host,guest]:
		var viewport:=SubViewport.new()
		viewport.size=Vector2i(1280,576)
		viewport.world_3d=World3D.new()
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		root.add_child(viewport)
		views.append(viewport)
		var peer=load("res://lan_match.tscn").instantiate()
		peer.link=net
		viewport.add_child(peer)
		peers.append(peer)
	await ticks(30)
	var h=peers[0]
	var g=peers[1]
	h.controls.axis=Vector2(0,0.9)
	h.controls.actions.append("PAS")
	await ticks(110)
	check(h.clock>0 and g.clock>0,"actual LAN live clocks")
	var start_clock:float=h.clock
	var before_save:=FileAccess.get_sha256(PATH)
	g.back_request()
	check(g.pause_menu_open() and not paused and not g.pause_owns_tree,"LAN local menu does not pause global simulation")
	g.controls.axis=Vector2(1,0)
	g.controls.actions.append("ŞUT")
	await ticks(20)
	check(h.clock>start_clock and h.current_input[1].get("axis",Vector3.ZERO)==Vector3.ZERO and h.current_input[1].get("action","")=="","remote clock advances and menu suppresses actual local input packet")
	g.exit_dialog.second_pressed()
	check(g.exit_dialog.confirming and guest.phase=="match","disconnect confirmation explicit, connection intact")
	g.exit_dialog.main_pressed()
	g.exit_dialog.main_pressed()
	check(not g.pause_menu_open() and guest.phase=="match" and FileAccess.get_sha256(PATH)==before_save,"LAN cancel/continue stays connected without career mutation")
	g.back_request()
	g.exit_dialog.second_pressed()
	g.exit_dialog.second_pressed()
	await ticks(24)
	check(host.phase=="lost" and guest.phase=="idle" and FileAccess.get_sha256(PATH)==before_save,"confirmed LAN disconnect closes true TCP peers, career unchanged")
	for v in views: v.queue_free()
	await settle()
	host.close()
	guest.close()
	Career.current={}
	Career.session={}
	for file in [PATH,PROFILE_PATH,PATH+".match"]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MATCH_PAUSE_230 ",checks-failures,"/",checks)
	quit(failures)
