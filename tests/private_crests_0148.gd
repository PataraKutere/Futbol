extends SceneTree
const Identity=preload("res://scripts/club_identity.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const ClubKits=preload("res://scripts/club_kits.gd")
const Player=preload("res://scripts/player.gd")
var total:=0
var fails:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,message:String)->void:
	total+=1
	if ok: print("PASS EDO_PERSONAL ",message)
	else:
		fails+=1
		push_error("FAIL EDO_PERSONAL "+message)
func write_payload(path:String,data:Dictionary)->void:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
func career_kit(p:CharacterBody3D)->ShaderMaterial:
	for j in p.athlete_mesh.mesh.get_surface_count():
		if p.athlete_mesh.mesh.surface_get_material(j).resource_name=="shirt":
			return p.athlete_mesh.get_surface_override_material(j)
	return null
func run()->void:
	# Synthetic fixture data, not actual copyrighted badges or user saves.
	var fixture_path:="user://edo_private_test_pack.json"
	var img:=Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	img.fill(Color("#36a5bc"))
	var png:=img.save_png_to_buffer()
	var row:={"png_base64":Marshalls.raw_to_base64(png),"sha256":Identity.sha256(png)}
	var payload:={"version":1,"crests":{"yildirim":row,"kayisdagi":row,"Türkiye":row}}
	write_payload(fixture_path,payload)
	var result:=Identity.import_private_pack(fixture_path)
	check(result.get("ok",false) and result.get("count",0)==3,"private PNG pack imported atomically")
	check(Identity.texture_for("yildirim")!=null and Identity.artwork_kind("yildirim")=="personal_crest","private Fenerbahçe slot overrides missing art")
	check(Identity.texture_for("marmara")==Identity.TEXTURES.marmara,"public built-ins preserved")
	check(Identity.artwork_kind("Türkiye")=="personal_crest","personal national artwork overrides flag")
	var private_player:=Player.new()
	root.add_child(private_player)
	var private_color:=Identity.color_for("yildirim")
	private_player.setup(0,Vector3.ZERO,false,9,{},private_color,ClubKits.profile("yildirim",private_color))
	var private_material:=career_kit(private_player)
	check(private_material.get_shader_parameter("has_badge") and private_material.get_shader_parameter("club_badge_tex")==Identity.texture_for("yildirim"),"personal mark uses actual cached shirt shader")
	private_player.queue_free()
	await process_frame
	var original:=FileAccess.get_sha256(Identity.PRIVATE_PACK)
	payload.crests.yildirim={"png_base64":Marshalls.raw_to_base64(png),"sha256":"deadbeef"}
	write_payload(fixture_path,payload)
	check(not Identity.import_private_pack(fixture_path).ok and FileAccess.get_sha256(Identity.PRIVATE_PACK)==original,"invalid digest retains prior pack")
	payload.crests={"../bad":row}
	write_payload(fixture_path,payload)
	check(not Identity.import_private_pack(fixture_path).ok,"unknown/path-traversal ID rejected")
	var big:=png.duplicate()
	big[16]=0x7f
	payload.crests={"yildirim":{"png_base64":Marshalls.raw_to_base64(big),"sha256":Identity.sha256(big)}}
	write_payload(fixture_path,payload)
	check(not Identity.import_private_pack(fixture_path).ok,"oversized PNG header rejected before decode")
	Identity.private_loaded=false
	Identity.private_textures.clear()
	check(Identity.texture_for("kayisdagi")!=null,"saved private pack reloads offline")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Identity.PRIVATE_PACK))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture_path))
	Identity.private_loaded=false
	Identity.private_textures.clear()
	check(Identity.texture_for("yildirim")==null,"removing optional private pack leaves no fabricated badge")
	# Original seven opponents and stable existing three academy choices remain.
	check(Career.CLUBS.size()==3 and League.OPPONENTS.size()==7 and League.WEEKS==14,"original league and progression cardinality preserved")
	var career_path:="user://edo_extra_clubs_fixture.json"
	var old_career_path:=Career.save_path
	Career.save_path=career_path
	Profile.current=Profile.defaults()
	Career.session={}
	Career.current=Career.fresh()
	for id in ["kayisdagi","atasehir","giresun"]:
		check(Career.academy(id) and not Identity.name_for(id).is_empty(),"new selectable club "+id)
		check(Career.choose(id) and Career.load_saved(career_path).club==id,"actual selection and save "+id)
		check(Career.begin() and Career.session.club==id and Career.session.kind=="trial","actual career trial entry "+id)
		Career.session={}
		var league:=League.fresh(id)
		check(league.table.size()==8 and League.next_fixture(league,id).week==1,"new club fixture retains eight-team schedule "+id)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(career_path))
	Career.save_path=old_career_path
	Career.session={}
	Career.current={}
	var kit_cases:=[["yildirim",1],["zirve",2],["birlik",1],["hisar",1],["kayisdagi",4],["giresun",1]]
	for case in kit_cases:
		var id:String=case[0]
		var c:=Identity.color_for(id)
		var profile:=ClubKits.profile(id,c)
		var p:=Player.new()
		root.add_child(p)
		p.setup(0,Vector3.ZERO,false,9,{},c,profile)
		var mat:=career_kit(p)
		check(mat!=null and int(mat.get_shader_parameter("kit_pattern"))==case[1] and mat.get_shader_parameter("second_color")==profile.secondary,"distinct real palette/pattern "+id)
		check(p.shorts==profile.shorts,"coordinated shorts "+id)
		check(bool(mat.get_shader_parameter("has_badge"))==(Identity.texture_for(id)!=null),"only available actual emblem on shirt "+id)
		p.set_match_keeper(true)
		check(int(career_kit(p).get_shader_parameter("kit_pattern"))==0,"goalkeeper has distinct solid strip "+id)
		p.set_match_keeper(false)
		check(p.shirt==c and career_kit(p)==mat,"outfield kit restored/shared "+id)
		p.queue_free()
		await process_frame
	check(ClubKits.profile("yildirim",Color.WHITE,true).pattern==4,"conflicting kit uses alternative solid trim")
	# Real pack verification is opt-in, local only: no private data in CI.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--private-pack="):
			var actual:=Identity.validated_pack(Identity.read_pack(arg.trim_prefix("--private-pack=")))
			check(actual.get("ok",false) and actual.get("textures",{}).size()>=13,"actual private TFF pack decodes without publishing it")
	print("EDO_PERSONAL_0148 ",total-fails,"/",total)
	quit(1 if fails else 0)
