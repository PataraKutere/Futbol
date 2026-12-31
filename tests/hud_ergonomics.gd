extends SceneTree
const Preferences=preload("res://scripts/control_preferences.gd")
var failures:=0
func check(ok:bool,label:String)->void:
	if ok:
		print("PASS ",label)
	else:
		push_error("FAIL "+label)
		failures+=1

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var isolated:="user://ergonomics_fixture.cfg"
	DirAccess.remove_absolute(isolated)
	check(Preferences.get_percent(isolated)==100,"missing preferences use 100 percent")
	check(Preferences.set_percent(300,isolated)==OK and Preferences.get_percent(isolated)==115,"persistent upper clamp")
	check(Preferences.set_percent(-20,isolated)==OK and Preferences.get_percent(isolated)==85,"persistent lower clamp")
	DirAccess.remove_absolute(isolated)
	var previous:=Preferences.get_percent()
	var entry=load("res://entry.tscn").instantiate()
	root.add_child(entry)
	await process_frame
	var version:Label=entry.find_child("GameVersion",true,false)
	entry.open_settings()
	await process_frame
	await process_frame
	var slider:HSlider=entry.find_child("TouchButtonSize",true,false)
	check(version!=null and version.text=="Sürüm "+str(ProjectSettings.get_setting("application/config/version","")),"main menu version matches actual project metadata")
	check(slider!=null and slider.is_visible_in_tree() and slider.min_value==85 and slider.max_value==115,"main menu thumb slider bounds")
	slider.value=115
	check(Preferences.get_percent()==115,"slider persists selection")
	check(entry.find_child("TouchButtonPercent",true,false).text=="%115","slider label shows saved percent")
	entry.queue_free()
	await process_frame

	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	var h=m.controls
	m.restart=""
	m.carrier=m.user
	h._process(0.01)
	check(is_equal_approx(h.button_scale,1.15) and is_equal_approx(h.button_radius("PAS"),56.0*h.hud_scale*1.15),"new HUD loads saved size and matching hitbox")
	check(is_equal_approx(h.swipe_cancel_radius,155.0) and is_equal_approx(h.touch_deadzone,0.1),"button size leaves gesture thresholds unchanged")
	var shoot:Vector2=h.btns["ŞUT"]*h.size
	var sprint_button:Vector2=h.btns["DEPAR"]*h.size
	h.touch(10,Vector2(h.inset+100,h.size.y-120),true)
	h.touch(11,sprint_button,true)
	h.touch(12,shoot,true)
	h._process(0.1)
	check(h.stick_id==10 and h.sprint and h.shot_finger==12,"three simultaneous normal mode pointers")
	m.stop_play("Korner",0,Vector3(33.4,0,-51.5))
	# Input arrives before the next process() call -- transition must synchronize now.
	var fire:Vector2=h.piece_fire_rect().get_center()
	h.touch(12,fire,true)
	check(h.piece_active_last and h.piece_fire_id==-1 and h.stick_id==-1 and not h.sprint and h.shot_finger==-1,"held normal inputs quarantined when piece opens")
	var drag:=InputEventScreenDrag.new()
	drag.index=10
	drag.position=Vector2(650,240)
	drag.relative=Vector2(80,20)
	h._input(drag)
	check(h.piece_aim_id==-1 and h.axis.is_zero_approx(),"held joystick drag cannot become camera aim")
	for id in [10,11,12]:
		h.touch(id,fire,false)
	check(h.actions.is_empty() and not m.piece_fire and h.blocked_touch_ids.is_empty(),"old releases never kick or fire")
	var key:=InputEventKey.new()
	key.keycode=KEY_E
	key.pressed=true
	h._input(key)
	check(h.actions.is_empty(),"normal keyboard actions locked in set piece")
	h.touch(13,fire,true)
	h._process(0.2)
	h.cancel_finger(13)
	h.touch(13,fire,false)
	check(not m.piece_fire,"canceled set-piece release never fires")
	h.touch(14,fire,true)
	check(h.piece_fire_id==14,"fresh set-piece touch works")
	m.restart=""
	h.touch(14,shoot,true)
	check(not h.piece_active_last and h.piece_fire_id==-1 and h.shot_finger==-1,"held VUR quarantined on mode exit")
	h.touch(14,shoot,false)
	check(h.actions.is_empty(),"old piece release never creates normal shot")
	h.touch(14,shoot,true)
	h._process(0.3)
	h.touch(14,shoot,false)
	check(h.actions.has("ŞUT"),"fresh normal pointer restored after exit")
	m.queue_free()
	await process_frame
	Preferences.set_percent(previous)
	print("HUD_ERGONOMICS failures=",failures)
	quit(failures)
