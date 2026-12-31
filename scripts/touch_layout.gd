extends RefCounted
## Shared, deterministic geometry: match drawing/hit tests and layout editor
## resolve the same normalized safe coordinates and individual preferences.
const Pref=preload("res://scripts/control_preferences.gd")
const SLOTS:Array[String]=["ANALOG","ORTA","PAS","ARA PAS","DEPAR","ŞUT","TOPA KOŞ","ÇALIM"]
const RADII={"ANALOG":110.0,"ORTA":48.0,"PAS":56.0,"ARA PAS":54.0,"DEPAR":72.0,"ŞUT":61.0,"TOPA KOŞ":61.0,"ÇALIM":46.0}
const OFFSET={"ORTA":Vector2(359,82),"PAS":Vector2(226,86),"ARA PAS":Vector2(185,216),"DEPAR":Vector2(74,105),"ŞUT":Vector2(61,263)}

static func action_key(slot:String,mode:String)->String:
	if mode in ["defense","keeper"]:
		match slot:
			"PAS": return "BASKI"
			"ARA PAS": return "KAY"
			"ŞUT": return "KURTAR" if mode=="keeper" else "MÜDAHALE"
	return slot

static func item_for(profile:Dictionary,slot:String,mode:String)->Dictionary:
	var items:Dictionary=profile.get("items",{})
	var item:Dictionary=items.get(slot,{}).duplicate()
	var key:=action_key(slot,mode)
	if key!=slot and items.has(key): item.merge(items[key],true)
	return item

static func outer(slot:String,radius:float)->float:
	if slot=="ANALOG": return radius*1.04
	return radius*(1.07 if slot=="ŞUT" else 1.01)+2.5

static func circle_rect(center:Vector2,radius:float,rect:Rect2)->bool:
	return center.distance_to(center.clamp(rect.position,rect.end))<radius+1.0

static func valid(center:Vector2,radius:float,bounds:Rect2,placed:Dictionary,reserve:Rect2)->bool:
	if center.x-radius<bounds.position.x-0.1 or center.x+radius>bounds.end.x+0.1 or center.y-radius<bounds.position.y-0.1 or center.y+radius>bounds.end.y+0.1: return false
	if reserve.size.x>0.0 and circle_rect(center,radius,reserve): return false
	for entry in placed.values():
		if center.distance_to(entry.center)<radius+float(entry.radius)+2.0: return false
	return true

static func clamp_center(point:Vector2,radius:float,bounds:Rect2)->Vector2:
	var low:=bounds.position+Vector2.ONE*radius
	var high:=bounds.end-Vector2.ONE*radius
	return point.clamp(low,high.max(low))

static func place(wanted:Vector2,radius:float,bounds:Rect2,placed:Dictionary,reserve:Rect2,scale:float)->Vector2:
	var point:=clamp_center(wanted,radius,bounds)
	if valid(point,radius,bounds,placed,reserve): return point
	var step:=maxf(8.0,15.0*scale)
	var max_rings:=ceili(maxf(bounds.size.x,bounds.size.y)/step)
	for ring in range(1,max_rings+1):
		for k in range(16):
			var candidate:=clamp_center(point+Vector2.from_angle(float(k)*TAU/16.0)*step*ring,radius,bounds)
			if valid(candidate,radius,bounds,placed,reserve): return candidate
	return point

static func normalized(point:Vector2,safe:Rect2)->Vector2:
	return ((point-safe.position)/safe.size.max(Vector2.ONE)).clamp(Vector2.ZERO,Vector2.ONE)

static func resolve(safe:Rect2,hud_scale:float,top_scale:float,global_scale:float,profile:Dictionary,mode:String="attack")->Dictionary:
	var clean:=Pref.clean_layout(profile)
	var mirrored:bool=clean.handed=="left"
	var custom:bool=mirrored or not clean.items.is_empty()
	var centers:Dictionary={}
	var radii:Dictionary={}
	var alpha:Dictionary={}
	var items:Dictionary={}
	var preferred:Dictionary={}
	var warnings:=PackedStringArray()
	var baseline:Dictionary={}
	for slot in SLOTS:
		var item:=item_for(clean,slot,mode)
		items[slot]=item
		var individual:=float(item.get("size",100))/100.0
		radii[slot]=float(RADII[slot])*hud_scale*individual*(1.0 if slot=="ANALOG" else global_scale)
		alpha[slot]=float(item.get("alpha",100))/100.0
	baseline["ANALOG"]=Vector2(safe.position.x+141.0*hud_scale,safe.end.y-170.0*hud_scale)
	for slot in OFFSET:
		var offset:Vector2=OFFSET[slot]*hud_scale
		var outer_radius:=outer(slot,float(radii[slot]))
		offset=offset.max(Vector2.ONE*outer_radius)
		baseline[slot]=safe.end-offset
	baseline["TOPA KOŞ"]=Vector2(baseline["ARA PAS"])-Vector2((float(radii["ARA PAS"])+float(radii["TOPA KOŞ"]))*1.16+9.0*hud_scale,38.0*hud_scale)
	baseline["ÇALIM"]=safe.end-Vector2(450,215)*hud_scale
	var radar_extent:=Vector2(270,158)*hud_scale
	var radar:=Rect2(Vector2(safe.get_center().x,safe.end.y-113.0*hud_scale)-radar_extent*0.5,radar_extent)
	# Reserve the broadcast cards/scoreboard and the center minimap in edit
	# mode. Defaults are retained exactly for the legacy five + chase.
	var edit_bounds:=Rect2(safe.position+Vector2(0,135.0*top_scale),Vector2(safe.size.x,maxf(1.0,safe.size.y-135.0*top_scale)))
	var placed:Dictionary={}
	for slot in SLOTS:
		var item:Dictionary=items[slot]
		var wanted:Vector2=baseline[slot]
		if mirrored: wanted.x=safe.position.x+safe.end.x-wanted.x
		if item.has("position"):
			wanted=safe.position+Vector2(item.position)*safe.size
		preferred[slot]=wanted
		var radius:=outer(slot,float(radii[slot]))
		if custom or slot=="ÇALIM":
			# Skill is independently placed; reserve the legacy shot cancel
			# location before placing its new default circle.
			if slot=="ÇALIM" and mode!="attack":
				centers[slot]=wanted
				continue
			var occupied:=placed.duplicate()
			if slot=="ÇALIM" and not custom:
				var old_cancel:=Vector2(baseline["ŞUT"])-Vector2(228,156)*hud_scale
				var cr:=36.0*hud_scale*global_scale
				old_cancel=Vector2(clampf(old_cancel.x,safe.position.x+cr,safe.end.x-cr),clampf(old_cancel.y,safe.position.y+cr+10*hud_scale,safe.end.y-cr-18*hud_scale))
				occupied["cancel"]={"center":old_cancel,"radius":cr}
			var resolved:=place(wanted,radius,edit_bounds,occupied,radar,hud_scale)
			centers[slot]=resolved
			if custom and resolved.distance_to(wanted)>2.5: warnings.append(action_key(slot,mode)+" güvenli alana taşındı")
			if not valid(resolved,radius,edit_bounds,occupied,radar): warnings.append(action_key(slot,mode)+" için alan dar")
		else:
			centers[slot]=wanted
		placed[slot]={"center":centers[slot],"radius":radius}
	var shot:Vector2=centers["ŞUT"]
	var cancel_radius:=36.0*hud_scale*global_scale
	var wanted_cancel:=shot-Vector2(228,156)*hud_scale
	if mirrored: wanted_cancel.x=shot.x+228*hud_scale
	var cancel:=Vector2(clampf(wanted_cancel.x,safe.position.x+cancel_radius,safe.end.x-cancel_radius),clampf(wanted_cancel.y,safe.position.y+cancel_radius+10*hud_scale,safe.end.y-cancel_radius-18*hud_scale))
	if custom:
		var cancel_bounds:=Rect2(safe.position+Vector2(0,100*top_scale),Vector2(safe.size.x,maxf(1,safe.size.y-100*top_scale)))
		var avoid:=placed.duplicate()
		avoid["ŞUT"]={"center":shot,"radius":maxf(float(placed["ŞUT"].radius),100.0*hud_scale-cancel_radius)}
		cancel=place(wanted_cancel,cancel_radius,cancel_bounds,avoid,radar,hud_scale)
	var analog_item:Dictionary=items["ANALOG"]
	return {"centers":centers,"radii":radii,"alpha":alpha,"warnings":warnings,"safe":safe,"radar":radar,"cancel":cancel,"cancel_radius":cancel_radius,"custom":custom,"analog_fixed":mirrored or analog_item.has("position") or analog_item.has("size"),"preferred":preferred}
