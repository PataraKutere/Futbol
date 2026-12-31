extends SceneTree
const Identity=preload("res://scripts/club_identity.gd")
const FIXTURE:="user://edo_lazy_crest_fixture.json"
var total:=0
var fails:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,message:String)->void:
	total+=1
	if ok: print("PASS RESOURCE_CLEANUP ",message)
	else:
		fails+=1
		push_error("RESOURCE_CLEANUP "+message)
func run()->void:
	# Isolated CI user storage. Test real pack validation and lazy texture identity.
	var image:=Image.create_empty(256,128,false,Image.FORMAT_RGBA8)
	image.fill(Color("#36a5bc"))
	var png:=image.save_png_to_buffer()
	var row:={"png_base64":Marshalls.raw_to_base64(png),"sha256":Identity.sha256(png)}
	var f:=FileAccess.open(FIXTURE,FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":1,"crests":{"yildirim":row,"kayisdagi":row,"Türkiye":row}}))
	f.close()
	var result:=Identity.import_private_pack(FIXTURE)
	check(result.get("ok",false) and result.get("count",0)==3,"all three PNGs validated and saved")
	check(Identity.private_pngs.size()==3 and Identity.private_textures.is_empty(),"no unused crest uploaded after import")
	check(Identity.artwork_kind("Türkiye")=="personal_crest" and Identity.private_textures.is_empty(),"metadata query allocates no texture")
	var first:=Identity.texture_for("yildirim")
	check(first!=null and first.get_width()==256 and first.get_height()==128,"on-demand texture preserves native dimensions")
	check(Identity.private_textures.size()==1 and Identity.texture_for("yildirim")==first,"repeated request shares one cached texture")
	check(Identity.texture_for("marmara")==Identity.TEXTURES.marmara and Identity.private_textures.size()==1,"built-in badge uses same preloaded art")
	var second:=Identity.texture_for("kayisdagi")
	check(second!=null and Identity.private_textures.size()==2 and not Identity.private_textures.has("Türkiye"),"unused third badge remains compressed")
	Identity.private_loaded=false
	Identity.load_private()
	check(Identity.private_pngs.size()>=3 and Identity.private_textures.is_empty(),"offline pack reload clears decoded cache")
	check(Identity.texture_for("Türkiye")!=null and Identity.private_textures.size()==1,"reload decodes only requested art")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Identity.PRIVATE_PACK))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FIXTURE))
	Identity.private_loaded=false
	Identity.load_private()
	if FileAccess.file_exists(Identity.EMBEDDED_PACK):
		check(Identity.private_pngs.size()==13 and Identity.private_textures.is_empty(),"embedded 13 badge pack fully verified without texture allocation")
		var a:=Identity.texture_for("bogaz")
		check(a!=null and Identity.private_textures.size()==1,"embedded actual large badge loads on demand")
	else:
		check(Identity.private_pngs.is_empty() and Identity.private_textures.is_empty(),"no stale private badges after reset")
	print("RESOURCE_CLEANUP_0180 ",total-fails,"/",total)
	quit(1 if fails else 0)
