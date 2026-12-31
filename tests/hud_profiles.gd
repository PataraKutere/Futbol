extends SceneTree

const Preferences=preload("res://scripts/control_preferences.gd")
## Presentation fixture with the exact match-facing contract, no physics.
class BroadcastData extends Node3D:
	var shot_summary:Dictionary={}
	var critical_atmosphere:=0.0
	var finished:=false
	var clock:=0.0
	var score:=[0,0]
	var carrier:Node3D
	var user:=Node3D.new()
	func defense_active()->bool:
		return false
	func _ready()->void:
		add_child(user)

var failures:=0
func check(ok:bool,label:String)->void:
	if ok: print("PASS ",label)
	else:
		push_error("FAIL "+label)
		failures+=1

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var fixture:="user://preset_fixture.cfg"
	DirAccess.remove_absolute(fixture)
	check(Preferences.get_preset(fixture)=="Dengeli" and Preferences.camera_response()==7.0,"default exact camera response")
	check(Preferences.press_scale()==0.94,"default exact press feedback")
	check(Preferences.set_preset("Akıcı",fixture)==OK and Preferences.get_preset(fixture)=="Akıcı","preset persisted")
	check(Preferences.set_percent(115,fixture)==OK and Preferences.get_preset(fixture)=="Akıcı","button sizing preserves feel")
	check(Preferences.set_preset("Sert",fixture)==OK and Preferences.get_percent(fixture)==115,"feel preserves button sizing")
	check(Preferences.set_preset("Other",fixture)==ERR_INVALID_PARAMETER and Preferences.get_preset(fixture)=="Sert","invalid preset rejects write")
	check(Preferences.camera_response("Akıcı")<7.0 and Preferences.camera_response("Sert")>7.0,"three camera response modes")
	DirAccess.remove_absolute(fixture)
	var previous:=Preferences.get_preset()
	var main=load("res://entry.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.open_settings()
	await process_frame
	await process_frame
	var select:OptionButton=main.find_child("FeelPreset",true,false)
	check(select!=null and select.is_visible_in_tree() and select.item_count==3,"actual main menu three choices")
	select.select(2)
	select.item_selected.emit(2)
	check(Preferences.get_preset()=="Sert","menu preset choice persists")
	main.queue_free()
	await process_frame
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	var h=m.controls
	check(h.feel_preset=="Sert" and is_equal_approx(h.camera_response_rate,9.4),"new HUD loads chosen camera profile")
	var summary={"serial":1,"result":"GOL","speed_kmh":90.0,"distance_m":16.5,"spin":2.4,"style":"PLASE","quality":0.27,"team":0}
	var lines:PackedStringArray=h.summary_lines(summary)
	check(lines[0].contains("90 km/sa") and lines[0].contains("56 mph") and lines[0].contains("16.5 m"),"summary speed units and distance")
	check(lines[1].contains("PLASE") and lines[1].contains("2.4"),"summary actual curve and technique")
	check(lines[2].contains("xG benzeri tahmin") and lines[2].contains("0.27"),"approximate non-calibrated model labeled")
	check(h.shot_result_title("GOL").begins_with("GOL") and h.shot_result_title("KURTARIŞ").contains("KURTARIŞ"),"goal and keeper title")
	var model:=BroadcastData.new()
	root.add_child(model)
	# Actual HUD with only the match-facing data supplied independently.
	h.game=model
	model.shot_summary=summary
	model.clock=199.9
	model.critical_atmosphere=0.9
	model.score=[0,0]
	h._process(0.1)
	check(h.critical_tint_strength()==0.0,"no edge tint before minute 75")
	model.clock=200.0
	check(is_equal_approx(h.critical_tint_strength(),0.9),"equal score 75 min edge tint")
	model.score=[2,0]
	check(h.critical_tint_strength()==0.0,"no tint outside one goal")
	model.score=[1,0]
	check(h.critical_tint_strength()>0.0,"one goal after minute 75")
	model.shot_summary.result="KURTARIŞ"
	h._process(0.1)
	check(h.summary_title.begins_with("KURTARIŞ") and h.summary_age==0.0,"same shot result updates broadcast")
	model.shot_summary.serial=2
	model.shot_summary.result="GOL"
	h._process(0.1)
	check(h.summary_title.begins_with("GOL") and h.summary_age==0.0,"new serial refreshes broadcast")
	check(h.summary_visible() and h.compact_shot().contains("90 km/sa"),"compact goal strip")
	h.update_presentation(1.81)
	check(not h.summary_visible(),"goal expires in 1.8 seconds")
	model.shot_summary.serial=3
	model.shot_summary.result="save"
	h.update_presentation(0.01)
	h.update_presentation(1.1)
	check(h.summary_visible(),"save readable before deadline")
	model.shot_summary.result="corner"
	h.update_presentation(0.11)
	check(not h.summary_visible(),"same shot does not restart deadline")
	h.game=m
	model.queue_free()
	m.queue_free()
	await process_frame
	Preferences.set_preset(previous)
	print("HUD_PROFILES failures=",failures)
	quit(failures)
