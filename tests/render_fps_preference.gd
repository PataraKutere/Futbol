extends SceneTree
const Pref=preload("res://scripts/control_preferences.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const SceneLoading=preload("res://scripts/scene_loading.gd")
# Keep deterministic test resources cached; this test exercises the real
# scene-change path, not cold threaded resource compilation.
const MatchScene=preload("res://main.tscn")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS RENDER_FPS_PREF ",label)
	else:
		failures+=1
		push_error("FAIL RENDER_FPS_PREF "+label)
func run()->void:
	var fixture:="user://render_fps_preference_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture))
	check(Pref.get_render_fps(fixture)==60,"missing or old config preserves 60 FPS cap")
	check(Pref.set_percent(105,fixture)==OK and Pref.set_preset("Akıcı",fixture)==OK and Pref.set_atmosphere("night",fixture)==OK and Pref.set_match_minutes(8,fixture)==OK and Pref.set_msaa_2x(true,fixture)==OK,"existing preference keys seeded")
	for fps in [60,90,120]:
		check(Pref.set_render_fps(fps,fixture)==OK and Pref.get_render_fps(fixture)==fps,"typed cap %d persists"%fps)
	check(Pref.set_render_fps(144,fixture)==ERR_INVALID_PARAMETER and Pref.get_render_fps(fixture)==120,"unsupported cap rejected without overwrite")
	check(Pref.get_percent(fixture)==105 and Pref.get_preset(fixture)=="Akıcı" and Pref.get_atmosphere(fixture)=="night" and Pref.get_match_minutes(fixture)==8 and Pref.get_msaa_2x(fixture),"FPS writes preserve every previous setting")
	var config:=ConfigFile.new()
	config.load(fixture)
	config.set_value("presentation","render_fps",90.5)
	config.save(fixture)
	check(Pref.get_render_fps(fixture)==60,"malformed fractional value safely defaults")
	var original_limit:=Engine.max_fps
	var physics_ticks:=Engine.physics_ticks_per_second
	var time_scale:=Engine.time_scale
	var original_saved:=Pref.get_render_fps()
	Pref.set_render_fps(60)
	Career.session={}
	Profile.current={}
	var menu=load("res://entry.tscn").instantiate()
	root.add_child(menu)
	current_scene=menu
	for i in range(3): await process_frame
	menu.open_settings()
	for i in range(3): await process_frame
	var choice:OptionButton=menu.find_child("RenderFPSLimit",true,false)
	check(choice!=null and choice.item_count==3 and choice.get_item_id(0)==60 and choice.get_item_id(1)==90 and choice.get_item_id(2)==120 and Engine.max_fps==60,"actual entry menu defaults and exposes 60/90/120")
	check(choice.get_item_id(choice.selected)==60 and choice.custom_minimum_size.y>=40,"real selector reflects cap and touch target")
	for i in [1,2]:
		choice.select(i)
		choice.item_selected.emit(i)
		check(Pref.get_render_fps()==choice.get_item_id(i) and Engine.max_fps==choice.get_item_id(i),"menu choice applies real Engine.max_fps %d"%choice.get_item_id(i))
	check(Engine.physics_ticks_per_second==physics_ticks and Engine.time_scale==time_scale and ProjectSettings.get_setting("application/run/max_fps")==60,"physics step/time scale and project default unchanged")
	var bg:ColorRect=menu.get_child(0)
	var scroller:ScrollContainer=menu.find_child("SettingsModalScroll",true,false)
	for extent in [Vector2(1280,576),Vector2(1280,500),Vector2(900,460)]:
		bg.size=extent
		await process_frame
		await process_frame
		scroller.ensure_control_visible(choice)
		await process_frame
		await process_frame
		check(choice.is_visible_in_tree() and scroller.get_global_rect().encloses(choice.get_global_rect()),"FPS selector fully visible in actual settings at "+str(extent))
	# Use real first-touch laboratory button and threaded loader, not a
	# mocked scene change. The lab does not write a career save.
	var lab:Button=menu.find_child("FirstTouchLab",true,false)
	scroller.ensure_control_visible(lab)
	await process_frame
	await process_frame
	lab.pressed.emit()
	for i in range(600):
		await process_frame
		if get_first_node_in_group("scene_loading_overlay")==null: break
	var entered_match:=current_scene!=null and current_scene.scene_file_path=="res://main.tscn"
	check(entered_match and Engine.max_fps==120 and Engine.physics_ticks_per_second==physics_ticks,"actual laboratory menu-to-match transition retains 120 cap and same physics ticks")
	# Simulate reset engine cap, then use the production loading path to
	# re-enter entry. The persisted preference must restore it.
	Engine.max_fps=60
	check(SceneLoading.open(self,"res://entry.tscn")==OK,"real return-menu load requested")
	for i in range(600):
		await process_frame
		if get_first_node_in_group("scene_loading_overlay")==null: break
	var reopened=current_scene
	check(reopened!=null and reopened.scene_file_path=="res://entry.tscn","actual threaded loader returns to menu")
	var reopened_choice:OptionButton=reopened.find_child("RenderFPSLimit",true,false)
	check(Engine.max_fps==120 and reopened_choice.get_item_id(reopened_choice.selected)==120,"real menu re-entry reapplies persisted cap")
	reopened.open_settings()
	await process_frame
	reopened_choice.select(0)
	reopened_choice.item_selected.emit(0)
	check(Engine.max_fps==60 and Pref.get_render_fps()==60,"returning to 60 restores cap")
	reopened.queue_free()
	await process_frame
	Pref.set_render_fps(original_saved)
	Engine.max_fps=original_limit
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture))
	print("RENDER_FPS_PREF %d/%d passed"%[checks-failures,checks])
	quit(failures)
