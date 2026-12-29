extends RefCounted
## Only control ergonomics lives here. No profile/career data is read or written.
const FILE:="user://control_preferences.cfg"
const MIN_PERCENT:=85
const MAX_PERCENT:=115
const DEFAULT_PERCENT:=100

static func get_percent(path:String=FILE)->int:
	var options:=ConfigFile.new()
	if options.load(path)!=OK:
		return DEFAULT_PERCENT
	var raw:Variant=options.get_value("touch","button_size_percent",DEFAULT_PERCENT)
	if not (raw is int or raw is float):
		return DEFAULT_PERCENT
	return clampi(roundi(float(raw)),MIN_PERCENT,MAX_PERCENT)

static func set_percent(value:int,path:String=FILE)->Error:
	var options:=ConfigFile.new()
	options.set_value("touch","button_size_percent",clampi(value,MIN_PERCENT,MAX_PERCENT))
	return options.save(path)

static func button_scale(path:String=FILE)->float:
	return float(get_percent(path))/100.0

static func version_label()->String:
	return "Sürüm "+str(ProjectSettings.get_setting("application/config/version",""))
