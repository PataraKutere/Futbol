extends SceneTree
const Pref=preload("res://scripts/control_preferences.gd")
var checks:=0
var failures:=0
func check(ok:bool, label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var path:="user://graphics_preference_test.cfg"
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(not Pref.get_msaa_2x(path),"legacy or missing config defaults to FXAA only")
	check(Pref.set_percent(105,path)==OK and Pref.set_atmosphere("night",path)==OK,"existing preferences written")
	check(Pref.set_msaa_2x(true,path)==OK and Pref.get_msaa_2x(path),"opt-in persists")
	check(Pref.get_percent(path)==105 and Pref.get_atmosphere(path)=="night","graphics preference preserves other settings")
	check(Pref.set_msaa_2x(false,path)==OK and not Pref.get_msaa_2x(path),"opt-out persists")
	var original:=root.msaa_3d
	Pref.apply_msaa(root,true)
	check(root.msaa_3d==Viewport.MSAA_2X,"runtime viewport 2x applied")
	Pref.apply_msaa(root,false)
	check(root.msaa_3d==Viewport.MSAA_DISABLED,"runtime viewport off restored")
	check(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")==Viewport.MSAA_DISABLED,"project default unchanged")
	var menu=load("res://entry.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.open_settings()
	await process_frame
	await process_frame
	var toggle=menu.find_child("GraphicsMSAA2x",true,false)
	check(toggle is CheckButton and toggle.is_visible_in_tree() and toggle.button_pressed==Pref.get_msaa_2x(),"actual menu option reflects preference")
	var saved:=Pref.get_msaa_2x()
	toggle.button_pressed=not saved
	check(Pref.get_msaa_2x()!=saved and root.msaa_3d==(Viewport.MSAA_DISABLED if saved else Viewport.MSAA_2X),"real UI toggle persists and applies")
	toggle.button_pressed=saved
	check(Pref.get_msaa_2x()==saved,"real UI can restore graphics preference")
	var bg:ColorRect=menu.get_child(0)
	bg.size=Vector2(900,460)
	await process_frame
	await process_frame
	var menu_scroll:ScrollContainer=menu.find_child("SettingsModalScroll",true,false)
	menu_scroll.ensure_control_visible(toggle)
	await process_frame
	await process_frame
	check(toggle.get_global_rect().end.x<=menu_scroll.get_global_rect().end.x,"narrow landscape keeps graphics control horizontally visible")
	menu.queue_free()
	await process_frame
	root.msaa_3d=original
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("GRAPHICS_PREF ",checks-failures,"/",checks)
	quit(failures)
