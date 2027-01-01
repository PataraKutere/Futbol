extends RefCounted

const FILE := "user://footballer_v1.json"
# Append only: old role indices and saved profile spellings remain stable.
const ROLES := ["ST","LW","RW","CM","DM","LB","CB","RB","GK","CAM","SS","LCM","RCM","LM","RM","LWB","RWB"]
const EXTENDED_ROLES := ["CAM","SS","LCM","RCM","LM","RM","LWB","RWB"]
const ROLE_NAMES := {"ST":"Santrafor","LW":"Sol kanat","RW":"Sağ kanat","CM":"Orta saha","DM":"Ön libero","LB":"Sol bek","CB":"Stoper","RB":"Sağ bek","GK":"Kaleci","CAM":"10 numara","SS":"İkinci forvet","LCM":"Sol iç","RCM":"Sağ iç","LM":"Sol açık","RM":"Sağ açık","LWB":"Sol kanat bek","RWB":"Sağ kanat bek"}
const DEFENSIVE_ROLES := ["GK","CB","LB","RB","DM","LWB","RWB"]
static func role_label(role:String)->String:
	return str(ROLE_NAMES.get(role,role))
static func role_labels()->Array:
	var labels:Array=[]
	for role in ROLES: labels.append(role_label(role))
	return labels
const COUNTRIES := ["Türkiye","Almanya","Fransa","İngiltere","İspanya","İtalya","Portekiz","Hollanda","Brezilya","Arjantin","Diğer","Nijerya"]
const STATS := ["speed","shot","pass","dribble","defense","stamina","physical"]
static var current: Dictionary = {}
static var save_path:=FILE

static func defaults() -> Dictionary:
	return {"first":"", "last":"", "country":"Türkiye", "age":16, "height":178, "weight":70,
		"foot":"Sağ", "role":"ST", "number":9, "face":0,"hair":0,"skin":0,"hair_color":0,"beard":0,
		"speed":64,"shot":62,"pass":55,"dribble":61,"defense":42,"stamina":62,"physical":58}

static func clean(raw: Dictionary) -> Dictionary:
	var result := defaults()
	for key in ["first","last"]:
		result[key]=str(raw.get(key,"")).strip_edges().left(24)
	for key in ["country","role","foot"]:
		var options := COUNTRIES if key=="country" else (ROLES if key=="role" else ["Sağ","Sol"])
		if raw.get(key) in options:
			result[key]=raw[key]
	var ranges := {"age":[16,19],"height":[155,200],"weight":[48,100],"number":[1,99],"face":[0,7],"hair":[0,7],"skin":[0,3],"hair_color":[0,3],"beard":[0,3]}
	for key in STATS:
		ranges[key]=[35,75]
	for key in ranges:
		var value=raw.get(key,result[key])
		if value is float or value is int:
			result[key]=clampi(int(value),ranges[key][0],ranges[key][1])
	# Optional schema-1 extension; old profiles remain byte-compatible on load.
	if raw.has("weak_foot") and (raw.weak_foot is int or raw.weak_foot is float):
		result["weak_foot"]=clampi(int(raw.weak_foot),1,5)
	return result

static func save(raw: Dictionary, path: String=FILE) -> bool:
	var value := clean(raw)
	if value.first.is_empty() or value.last.is_empty():
		return false
	var temp := path+".tmp"
	var f := FileAccess.open(temp,FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify({"schema":1,"profile":value}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))==OK

static func load_saved(path: String=FILE) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f:
		return {}
	var data=JSON.parse_string(f.get_as_text())
	if not data is Dictionary or data.get("schema")!=1 or not data.get("profile") is Dictionary:
		return {}
	var p:=clean(data.profile)
	return p if not p.first.is_empty() and not p.last.is_empty() else {}

static func slot(role: String) -> int:
	return {"ST":0,"LW":1,"RW":2,"CM":3,"DM":5,"LB":6,"CB":7,"RB":9,"GK":10,"CAM":4,"SS":4,"LCM":3,"RCM":4,"LM":1,"RM":2,"LWB":6,"RWB":9}.get(role,0)

static func rating(p:Dictionary) -> int:
	var weights: Array = {
		"ST":[2,4,1,2,0,1,2],"LW":[4,2,1,3,0,1,1],"RW":[4,2,1,3,0,1,1],
		"CM":[1,1,4,2,1,2,1],"DM":[1,0,3,1,4,2,1],"CB":[1,0,1,0,5,2,3],
		"LB":[3,0,2,1,3,2,1],"RB":[3,0,2,1,3,2,1],"GK":[0,0,1,0,6,2,3],
		"CAM":[1,2,4,3,0,1,1],"SS":[2,3,2,3,0,1,1],"LCM":[1,1,3,2,2,2,1],"RCM":[1,1,3,2,2,2,1],
		"LM":[3,1,3,2,1,2,0],"RM":[3,1,3,2,1,2,0],"LWB":[3,0,2,1,2,3,1],"RWB":[3,0,2,1,2,3,1]
	}.get(p.get("role","ST"),[2,2,2,2,2,1,1])
	var sum:=0.0
	for i in STATS.size():
		sum+=float(p.get(STATS[i],60))*weights[i]
	return roundi(sum/12.0)
