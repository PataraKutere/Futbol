extends SceneTree
const Preferences=preload("res://scripts/control_preferences.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS ASSIST_PREFERENCES ",label)
	else:
		failures+=1
		push_error("ASSIST_PREFERENCES "+label)
func _initialize()->void:
	var path:="user://assist_preferences_test.cfg"
	DirAccess.remove_absolute(path)
	check(Preferences.get_assists(path)=={"pass":3,"cross":3,"shot":3},"missing settings use automatic target locks")
	check(Preferences.set_percent(110,path)==OK and Preferences.set_match_minutes(6,path)==OK and Preferences.set_msaa_2x(true,path)==OK,"legacy settings written")
	check(Preferences.set_assist("pass",2,path)==OK and Preferences.set_assist("cross",1,path)==OK and Preferences.set_assist("shot",0,path)==OK,"three distinct levels saved")
	check(Preferences.get_assists(path)=={"pass":2,"cross":1,"shot":0},"three independent levels load")
	check(Preferences.set_assist("shot",2,path)==OK and Preferences.get_assists(path)=={"pass":2,"cross":1,"shot":2},"changing shot does not overwrite pass/cross")
	check(Preferences.set_assist("shot",3,path)==OK and Preferences.get_assists(path)=={"pass":2,"cross":1,"shot":3},"explicit automatic shot only persists without changing manual pass/cross")
	check(Preferences.set_assist("shot",2,path)==OK,"restore existing normal shot mode")
	check(Preferences.get_percent(path)==110 and Preferences.get_match_minutes(path)==6 and Preferences.get_msaa_2x(path),"assist settings do not erase existing controls")
	var before:=FileAccess.get_sha256(path)
	check(Preferences.set_assist("unknown",1,path)==ERR_INVALID_PARAMETER and Preferences.set_assist("pass",4,path)==ERR_INVALID_PARAMETER and Preferences.set_assist("cross",4,path)==ERR_INVALID_PARAMETER and FileAccess.get_sha256(path)==before,"invalid setters reject without altering saved config")
	var config:=ConfigFile.new()
	config.load(path)
	config.set_value("assist","cross","normal")
	config.set_value("assist","pass",2.2)
	config.save(path)
	check(Preferences.get_assist("cross",path)==0 and Preferences.get_assist("pass",path)==0 and Preferences.get_assist("shot",path)==2,"malformed values fail closed individually")
	config.set_value("assist","shot",99)
	config.save(path)
	check(Preferences.get_assist("shot",path)==0,"invalid shot mode never silently activates automatic assistance")
	DirAccess.remove_absolute(path)
	Preferences.set_percent(105,path)
	check(Preferences.get_assists(path)=={"pass":3,"cross":3,"shot":3},"legacy file without assist keys uses automatic target locks")
	DirAccess.remove_absolute(path)
	print("ASSIST_PREFERENCES ",checks-failures,"/",checks)
	quit(1 if failures else 0)
