extends SceneTree
const Identity=preload("res://scripts/club_identity.gd")
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
var failures:=0
func _initialize()->void: run.call_deferred()
func run()->void:
	var all_ids:=Career.all_clubs().map(func(c):return c.id)+League.OPPONENTS.map(func(c):return c.id)+["Türkiye"]
	for id in all_ids:
		var art:=Identity.texture_for(id)
		if art==null:
			failures+=1
			push_error("Missing embedded crest "+str(id))
	if Identity.artwork_kind("atasehir")!="custom_crest":
		failures+=1
		push_error("Ataşehir original artwork must be clearly labeled")
	if Identity.artwork_kind("Türkiye")!="personal_crest":
		failures+=1
		push_error("Türkiye original federation artwork did not load")
	print("EDO_EMBEDDED_CRESTS ",all_ids.size()-failures,"/",all_ids.size())
	quit(0 if failures==0 else 1)
