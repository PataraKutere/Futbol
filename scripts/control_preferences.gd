extends RefCounted
## Local control, presentation and next-match preferences. No profile/career data is read or written.
const MatchDuration=preload("res://scripts/match_duration.gd")
const FILE:="user://control_preferences.cfg"
const MIN_PERCENT:=85
const MAX_PERCENT:=115
const DEFAULT_PERCENT:=100
const PRESETS:Array[String]=["Akıcı","Dengeli","Sert"]
const DEFAULT_PRESET:="Dengeli"
const ATMOSPHERE_MODES:Array[String]=["day","sunset","night"]
const ATMOSPHERE_LABELS:Array[String]=["Gündüz","Gün batımı","Gece"]
const DEFAULT_ATMOSPHERE:="day"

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
	options.load(path)
	options.set_value("touch","button_size_percent",clampi(value,MIN_PERCENT,MAX_PERCENT))
	return options.save(path)

static func button_scale(path:String=FILE)->float:
	return float(get_percent(path))/100.0

static func get_preset(path:String=FILE)->String:
	var options:=ConfigFile.new()
	if options.load(path)!=OK:
		return DEFAULT_PRESET
	var candidate:=str(options.get_value("presentation","feel",DEFAULT_PRESET))
	return candidate if candidate in PRESETS else DEFAULT_PRESET

static func set_preset(preset:String,path:String=FILE)->Error:
	if preset not in PRESETS:
		return ERR_INVALID_PARAMETER
	var options:=ConfigFile.new()
	options.load(path)
	options.set_value("presentation","feel",preset)
	return options.save(path)

## Camera response only. Values intentionally do not touch any football physics.
static func camera_response(preset:String=DEFAULT_PRESET)->float:
	match preset:
		"Akıcı": return 5.4
		"Sert": return 9.4
	return 7.0

static func press_scale(preset:String=DEFAULT_PRESET)->float:
	match preset:
		"Akıcı": return 0.97
		"Sert": return 0.91
	return 0.94

static func get_match_minutes(path:String=FILE)->int:
	var options:=ConfigFile.new()
	if options.load(path)!=OK:
		return 4
	return MatchDuration.valid_minutes(options.get_value("match","duration_minutes",4))

static func set_match_minutes(minutes:int,path:String=FILE)->Error:
	if minutes not in MatchDuration.OPTIONS_MINUTES:
		return ERR_INVALID_PARAMETER
	var options:=ConfigFile.new()
	options.load(path)
	options.set_value("match","duration_minutes",minutes)
	return options.save(path)

static func version_label()->String:
	return "Sürüm "+str(ProjectSettings.get_setting("application/config/version",""))


## Local visual preference, not a career field. Missing/invalid legacy values
## preserve the former daylight appearance; all existing config keys survive.
static func get_atmosphere(path:String=FILE) -> String:
	var options:=ConfigFile.new()
	if options.load(path)!=OK:
		return DEFAULT_ATMOSPHERE
	var candidate:=str(options.get_value("presentation","stadium_atmosphere",DEFAULT_ATMOSPHERE))
	return candidate if candidate in ATMOSPHERE_MODES else DEFAULT_ATMOSPHERE

static func set_atmosphere(mode:String,path:String=FILE) -> Error:
	if mode not in ATMOSPHERE_MODES:
		return ERR_INVALID_PARAMETER
	var options:=ConfigFile.new()
	options.load(path)
	options.set_value("presentation","stadium_atmosphere",mode)
	return options.save(path)

## Optional graphics quality, independent of the career file. The default
## remains FXAA-only; 2x MSAA is expressly opt-in until mobile testing.
static func get_msaa_2x(path:String=FILE)->bool:
	var options:=ConfigFile.new()
	if options.load(path)!=OK:
		return false
	var value:Variant=options.get_value("presentation","msaa_2x",false)
	return value if value is bool else false

static func set_msaa_2x(enabled:bool,path:String=FILE)->Error:
	var options:=ConfigFile.new()
	options.load(path)
	options.set_value("presentation","msaa_2x",enabled)
	return options.save(path)

static func apply_msaa(viewport:Viewport,enabled:bool)->void:
	viewport.msaa_3d=Viewport.MSAA_2X if enabled else Viewport.MSAA_DISABLED

## Render cap only, never changes a match's fixed physics step, time_scale,
## gameplay tuning or career data. Existing saves/configs default to 60.
const RENDER_FPS_OPTIONS:Array[int]=[60,90,120]
const DEFAULT_RENDER_FPS:=60

static func get_render_fps(path:String=FILE)->int:
	var options:=ConfigFile.new()
	if options.load(path)!=OK: return DEFAULT_RENDER_FPS
	var value:Variant=options.get_value("presentation","render_fps",DEFAULT_RENDER_FPS)
	# ConfigFile maintains typed values; malformed/fractional values are
	# rejected rather than silently promoting old devices to a higher cap.
	return int(value) if value is int and value in RENDER_FPS_OPTIONS else DEFAULT_RENDER_FPS

static func set_render_fps(value:int,path:String=FILE)->Error:
	if value not in RENDER_FPS_OPTIONS: return ERR_INVALID_PARAMETER
	var options:=ConfigFile.new()
	options.load(path)
	options.set_value("presentation","render_fps",value)
	return options.save(path)

static func apply_render_fps(value:int)->void:
	Engine.max_fps=value if value in RENDER_FPS_OPTIONS else DEFAULT_RENDER_FPS

# Independent versioned touchscreen profile. Contextual defensive actions may
# override their attacking slot, but an absent profile keeps the old layout.
const LAYOUT_KEYS:Array[String]=["ANALOG","ORTA","PAS","ARA PAS","DEPAR","ŞUT","TOPA KOŞ","ÇALIM","BASKI","KAY","MÜDAHALE","KURTAR"]
const LAYOUT_MIN_SIZE:=70
const LAYOUT_MAX_SIZE:=130
const LAYOUT_MIN_ALPHA:=35
const LAYOUT_MAX_ALPHA:=100

static func clean_layout(value:Variant)->Dictionary:
	var result:Dictionary={"handed":"right","items":{}}
	if not value is Dictionary: return result
	if value.get("handed")=="left": result.handed="left"
	var items:Variant=value.get("items",{})
	if not items is Dictionary: return result
	for key in LAYOUT_KEYS:
		var item:Variant=items.get(key,{})
		if not item is Dictionary: continue
		var clean:Dictionary={}
		var position:Variant=item.get("position")
		if position is Vector2 and position.is_finite(): clean.position=position.clamp(Vector2.ZERO,Vector2.ONE)
		var extent:Variant=item.get("size")
		if extent is int or (extent is float and is_finite(extent)): clean.size=clampi(roundi(float(extent)),LAYOUT_MIN_SIZE,LAYOUT_MAX_SIZE)
		var alpha:Variant=item.get("alpha")
		if alpha is int or (alpha is float and is_finite(alpha)): clean.alpha=clampi(roundi(float(alpha)),LAYOUT_MIN_ALPHA,LAYOUT_MAX_ALPHA)
		if not clean.is_empty(): result.items[key]=clean
	return result

static func get_touch_layout(path:String=FILE)->Dictionary:
	var options:=ConfigFile.new()
	if options.load(path)!=OK: return clean_layout({})
	return clean_layout(options.get_value("touch","layout_v1",{}))

static func set_touch_layout(layout:Dictionary,path:String=FILE)->Error:
	var options:=ConfigFile.new()
	options.load(path)
	options.set_value("touch","layout_v1",clean_layout(layout))
	return options.save(path)

static func reset_touch_layout(path:String=FILE)->Error:
	var options:=ConfigFile.new()
	options.load(path)
	if options.has_section_key("touch","layout_v1"): options.erase_section_key("touch","layout_v1")
	return options.save(path)


# Default live camera selection is local presentation only. The HUD camera
# pill cycles the current match; this setting defines the next match default.
const CAMERA_MODES:Array[String]=["Takip","Yayın","Omuz","Taktik"]
const CAMERA_LABELS:Array[String]=["TAKİP","YAYIN","OMUZ","TAKTİK"]
const DEFAULT_CAMERA_MODE:=0

static func get_camera_mode(path:String=FILE)->int:
	var options:=ConfigFile.new()
	if options.load(path)!=OK: return DEFAULT_CAMERA_MODE
	var mode:Variant=options.get_value("presentation","camera_mode",DEFAULT_CAMERA_MODE)
	return int(mode) if mode is int and mode>=0 and mode<CAMERA_MODES.size() else DEFAULT_CAMERA_MODE

static func set_camera_mode(mode:int,path:String=FILE)->Error:
	if mode<0 or mode>=CAMERA_MODES.size(): return ERR_INVALID_PARAMETER
	var options:=ConfigFile.new()
	options.load(path)
	options.set_value("presentation","camera_mode",mode)
	return options.save(path)

## Assist settings remain independent from profile/career and default to off
## so an existing installation retains its exact manual control behavior.
const ASSIST_KEYS:Array[String]=["pass","cross","shot"]
const ASSIST_LABELS:Array[String]=["Kapalı","Az","Normal","Otomatik"]
const ASSIST_OFF:=0
const ASSIST_LOW:=1
const ASSIST_NORMAL:=2
const ASSIST_AUTO:=3
## The full automatic mode is a shooting option only. Other actions must
## never display or accept a setting which their physical solver cannot honor.
static func assist_max(kind:String)->int:
	return ASSIST_AUTO if kind=="shot" else ASSIST_NORMAL

static func get_assist(kind:String,path:String=FILE)->int:
	if kind not in ASSIST_KEYS: return ASSIST_OFF
	var options:=ConfigFile.new()
	if options.load(path)!=OK: return ASSIST_OFF
	var value:Variant=options.get_value("assist",kind,ASSIST_OFF)
	return int(value) if value is int and value>=ASSIST_OFF and value<=assist_max(kind) else ASSIST_OFF

static func set_assist(kind:String,value:int,path:String=FILE)->Error:
	if kind not in ASSIST_KEYS or value<ASSIST_OFF or value>assist_max(kind): return ERR_INVALID_PARAMETER
	var options:=ConfigFile.new()
	options.load(path)
	options.set_value("assist",kind,value)
	return options.save(path)

static func get_assists(path:String=FILE)->Dictionary:
	var result:Dictionary={}
	for key in ASSIST_KEYS: result[key]=get_assist(key,path)
	return result

## Explicit opt-in: only 3D presentation quality may change, never the FPS cap.
static func get_adaptive_graphics(path:String=FILE)->bool:
	var options:=ConfigFile.new()
	if options.load(path)!=OK: return false
	var value:Variant=options.get_value("presentation","adaptive_graphics",false)
	return value if value is bool else false

static func set_adaptive_graphics(enabled:bool,path:String=FILE)->Error:
	var options:=ConfigFile.new()
	options.load(path)
	options.set_value("presentation","adaptive_graphics",enabled)
	return options.save(path)
