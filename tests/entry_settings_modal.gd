extends SceneTree
const Pref=preload("res://scripts/control_preferences.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const PATH="user://entry_settings_modal_test.cfg"
var checks:=0
var failures:=0
var render_proof:=false
func capture(extent:Vector2i)->void:
	if not render_proof: return
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var folder:="user://visual_entry_settings/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var valid:=image!=null and not image.is_empty() and image.get_width()>=extent.x and image.get_height()>=extent.y
	check(valid and image.save_png(folder+"settings_%dx%d.png"%[extent.x,extent.y])==OK,"actual Mobile Vulkan settings capture "+str(extent))
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS ENTRY_SETTINGS ",label)
	else:
		failures+=1
		push_error("FAIL ENTRY_SETTINGS "+label)

func click(button:Control)->void:
	var pos:=button.get_global_rect().get_center()
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=pos
		event.global_position=pos
		root.push_input(event,true)
		await process_frame

func settle()->void:
	for i in range(4): await process_frame

func run()->void:
	render_proof="--render-proof" in OS.get_cmdline_user_args()
	if render_proof and RenderingServer.get_rendering_device()==null:
		push_error("ENTRY_SETTINGS_VULKAN rendering device missing")
		quit(1)
		return
	var previous_fps:=Engine.max_fps
	var previous_msaa:=root.msaa_3d
	var previous_ticks:=Engine.physics_ticks_per_second
	var previous_profile:=Profile.current.duplicate(true)
	var previous_career:=Career.current.duplicate(true)
	var previous_session:=Career.session.duplicate(true)
	var previous_p_path:=Profile.save_path
	var previous_c_path:=Career.save_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	Pref.set_render_fps(60,PATH)
	var menu=load("res://entry.tscn").instantiate()
	menu.preference_path=PATH
	root.add_child(menu)
	var bg:Control=menu.get_child(0)
	var open:Button=menu.find_child("MenuSettings",true,false)
	var close:Button=menu.find_child("CloseSettings",true,false)
	var fps:OptionButton=menu.find_child("RenderFPSLimit",true,false)
	var slider:HSlider=menu.find_child("TouchButtonSize",true,false)
	var feel:OptionButton=menu.find_child("FeelPreset",true,false)
	var duration:OptionButton=menu.find_child("MatchDuration",true,false)
	var atmosphere:OptionButton=menu.find_child("MatchAtmosphere",true,false)
	var msaa:CheckButton=menu.find_child("GraphicsMSAA2x",true,false)
	var names:=["RenderFPSLimit","TouchButtonSize","FeelPreset","MatchDuration","MatchAtmosphere","GraphicsMSAA2x"]
	for extent in [Vector2i(1280,576),Vector2i(1280,720),Vector2i(900,460),Vector2i(700,400)]:
		root.size=extent
		bg.size=Vector2(extent)
		await settle()
		check(not menu.settings_open and not menu.settings_overlay.visible,"closed initial "+str(extent))
		await click(open)
		await settle()
		check(menu.settings_open and menu.settings_overlay.is_visible_in_tree() and menu.settings_window.is_visible_in_tree(),"actual header button click opens visible modal "+str(extent))
		check(Rect2(Vector2.ZERO,bg.size).encloses(menu.settings_window.get_global_rect()) and menu.settings_window.get_global_rect().encloses(close.get_global_rect()),"safe window and close fit "+str(extent))
		check(menu.menu_margin.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_DISABLED and menu.menu_margin.focus_behavior_recursive==Control.FOCUS_BEHAVIOR_DISABLED,"background input blocked")
		check(root.gui_get_focus_owner()==close,"modal focus acquired")
		var one_widget_each:=true
		for n in names:
			var widgets:Array=menu.find_children(n,"",true,false)
			one_widget_each=one_widget_each and widgets.size()==1 and menu.settings_window.is_ancestor_of(widgets[0]) and widgets[0].is_visible_in_tree()
		check(one_widget_each,"one persistent widget each, all inside modal")
		if extent.x==1280: await capture(extent)
		# At reduced heights the scroll can bring any control into view.
		var scroll:ScrollContainer=menu.find_child("SettingsModalScroll",true,false)
		scroll.ensure_control_visible(msaa)
		await settle()
		check(scroll.get_global_rect().encloses(msaa.get_global_rect()),"last setting scrolls into view")
		if extent.x==1280 and extent.y==576:
			fps.select(2)
			fps.item_selected.emit(2)
			slider.value=115
			feel.select(0)
			feel.item_selected.emit(0)
			duration.select(2)
			duration.item_selected.emit(2)
			atmosphere.select(2)
			atmosphere.item_selected.emit(2)
			msaa.button_pressed=true
			check(Pref.get_render_fps(PATH)==120 and Engine.max_fps==120 and Pref.get_percent(PATH)==115 and Pref.get_preset(PATH)=="Akıcı" and Pref.get_match_minutes(PATH)==8 and Pref.get_atmosphere(PATH)=="night" and Pref.get_msaa_2x(PATH),"all actual controls persist and FPS applied")
			check(root.msaa_3d==Viewport.MSAA_2X and Engine.physics_ticks_per_second==previous_ticks,"instant MSAA and fixed physics retained")
		if extent.x==900:
			menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		elif extent.x==700:
			var back:=InputEventKey.new()
			back.keycode=KEY_ESCAPE
			back.pressed=true
			root.push_input(back,true)
		else: await click(close)
		await settle()
		check(not menu.settings_open and not menu.settings_overlay.is_visible_in_tree() and root.gui_get_focus_owner()==open,"close/back restores menu focus "+str(extent))
		check(menu.menu_header_row.is_ancestor_of(fps) and menu.list.is_ancestor_of(slider) and menu.menu_margin.mouse_behavior_recursive==Control.MOUSE_BEHAVIOR_INHERITED,"same controls restored without duplicate")
	menu.queue_free()
	await settle()
	var reopened=load("res://entry.tscn").instantiate()
	reopened.preference_path=PATH
	root.add_child(reopened)
	await settle()
	check(reopened.find_child("RenderFPSLimit",true,false).selected==2 and reopened.find_child("TouchButtonSize",true,false).value==115 and reopened.find_child("FeelPreset",true,false).selected==0 and reopened.find_child("MatchDuration",true,false).selected==2 and reopened.find_child("MatchAtmosphere",true,false).selected==2 and reopened.find_child("GraphicsMSAA2x",true,false).button_pressed,"reloaded real entry restores all values")
	check(Profile.current==previous_profile and Career.current==previous_career and Career.session==previous_session and Profile.save_path==previous_p_path and Career.save_path==previous_c_path,"no active career/profile mutation")
	reopened.queue_free()
	await settle()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	Engine.max_fps=previous_fps
	root.msaa_3d=previous_msaa
	print("ENTRY_SETTINGS %d/%d passed"%[checks-failures,checks])
	quit(failures)
