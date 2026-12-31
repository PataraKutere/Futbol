extends SceneTree

const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Entry=preload("res://scripts/entry.gd")
const Pref=preload("res://scripts/control_preferences.gd")
const PBASE:="user://entry_0146_test_profile.json"
const CBASE:="user://entry_0146_test_career.json"
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS ENTRY_CARDS_0146 ",label)
	else:
		failures+=1
		push_error("ENTRY_CARDS_0146 "+label)
func clear_fixtures()->void:
	for i in range(1,4):
		for path in [Entry.slot_path(PBASE,i),Entry.slot_path(CBASE,i),Entry.slot_path(CBASE,i)+".match"]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)

func make_menu()->Node:
	var menu=load("res://entry.tscn").instantiate()
	menu.profile_slot_base=PBASE
	menu.career_slot_base=CBASE
	root.add_child(menu)
	current_scene=menu
	return menu

func wait_scene(path:String)->bool:
	# The headless fixed-FPS loop can consume 600 simulated frames in a few
	# real milliseconds. Give the actual threaded loader CPU time, retaining
	# the same frame count and requiring the exact destination and no overlay.
	for i in range(600):
		await process_frame
		if get_first_node_in_group("scene_loading_overlay")==null and current_scene!=null and current_scene.scene_file_path==path: return true
		OS.delay_msec(2)
	return false

func write_fixture(i:int,first:String,last:String,club:String,level:int,xp:int,role:String)->Dictionary:
	var p:=Profile.defaults()
	p.first=first
	p.last=last
	p.role=role
	var state:=Career.fresh()
	state.club=club
	state.level=level
	state.xp=xp
	state.training={"pass":12,"speed":3}
	check(Profile.save(p,Entry.slot_path(PBASE,i)) and Career.save(state,Entry.slot_path(CBASE,i)),"write isolated real slot "+str(i))
	return {"profile":p,"career":Career.load_saved(Entry.slot_path(CBASE,i))}

func run()->void:
	clear_fixtures()
	var old_profile_path:=Profile.save_path
	var old_career_path:=Career.save_path
	var old_profile:=Profile.current.duplicate(true)
	var old_career:=Career.current.duplicate(true)
	var old_session:=Career.session.duplicate(true)
	var fixture1:=write_fixture(1,"Berat","Demir","marmara",4,95,"CM")
	var fixture2:=write_fixture(2,"Uzun Türkçe Oyuncu Adı","Bir Diğer Uzun Soyadı","liman",8,205,"ST")
	# Sidecar allows reset to verify an in-progress match is removed only for that slot.
	var resume:=FileAccess.open(Entry.slot_path(CBASE,1)+".match",FileAccess.WRITE)
	resume.store_var({"fixture":true})
	resume.close()
	Profile.current={"unrelated":true}
	Career.current={"unrelated":true}
	Career.session={"unrelated":true}
	root.size=Vector2i(1280,576)
	var menu:=make_menu()
	for i in range(3): await process_frame
	check(Profile.current=={"unrelated":true} and Career.current=={"unrelated":true} and Career.session=={"unrelated":true},"rendering slot cards is read-only for current career/profile")
	check(Profile.save_path==old_profile_path and Career.save_path==old_career_path,"opening career selector does not change active save paths")
	for slot in range(1,3):
		var fixture:Dictionary=fixture1 if slot==1 else fixture2
		var name_line:=menu.find_child("SlotName%d"%slot,true,false) as Label
		var role:=menu.find_child("SlotRole%d"%slot,true,false) as Label
		var club:=menu.find_child("SlotClub%d"%slot,true,false) as Label
		var xp:=menu.find_child("SlotXP%d"%slot,true,false) as ProgressBar
		var xp_text:=menu.find_child("SlotXPText%d"%slot,true,false) as Label
		var expect_gen:=Profile.rating(Career.effective_profile(fixture.profile,fixture.career))
		check(name_line.text==fixture.profile.first+" "+fixture.profile.last and role.text.contains("%d GEN"%expect_gen) and role.text.contains("Seviye %d"%fixture.career.level),"slot "+str(slot)+" real saved name, role, effective rating and level")
		check(club.text==Career.club(fixture.career.club).name and xp.value==float(fixture.career.xp) and xp.max_value==float(Career.xp_goal(fixture.career.level)) and xp_text.text.contains("%d / %d"%[fixture.career.xp,Career.xp_goal(fixture.career.level)]),"slot "+str(slot)+" real club and XP progress")
		var reset_button:=menu.find_child("CareerSlotReset%d"%slot,true,false) as Button
		var play_button:=menu.find_child("CareerSlotPlay%d"%slot,true,false) as Button
		check(reset_button!=null and play_button.text.begins_with("DEVAM ET"),"occupied slot has continue and reset")
		check(menu.find_child("SlotStage%d"%slot,true,false).text=="Akademi" and reset_button.custom_minimum_size.y>=44 and play_button.custom_minimum_size.y>=46 and play_button.get_theme_stylebox("normal").bg_color.get_luminance()>reset_button.get_theme_stylebox("normal").bg_color.get_luminance(),"actual stage metadata and safe secondary reset treatment")
	var menu_heading:=menu.find_child("SlotName1",true,false) as Label
	var heading_font:=menu_heading.get_theme_font("font") as FontFile
	var ordinary_font: FontFile=preload("res://assets/hud/menu_theme.tres").default_font
	check(heading_font!=null and not heading_font.multichannel_signed_distance_field and not heading_font.generate_mipmaps and heading_font.oversampling>=1.5,"menu heading uses oversampled raster glyphs without MSDF mip artifacts")
	check(ordinary_font!=null and not ordinary_font.multichannel_signed_distance_field and not ordinary_font.generate_mipmaps and ordinary_font.has_char(0x0130) and ordinary_font.has_char(0x015e) and ordinary_font.has_char(0x011f),"menu font covers Turkish glyphs without system-font dependence")
	check(preload("res://assets/hud/fonts/Inter-Regular.ttf").multichannel_signed_distance_field,"match HUD MSDF font remains unchanged")
	var true_crest:=menu.find_child("SlotClubCrest1",true,false) as TextureRect
	check(true_crest!=null and true_crest.texture==preload("res://scripts/club_identity.gd").texture_for("marmara"),"actual Altınordu crest on occupied slot")
	var identity=preload("res://scripts/club_identity.gd")
	if FileAccess.file_exists(identity.EMBEDDED_PACK):
		var embedded_crest:=menu.find_child("SlotClubCrest2",true,false) as TextureRect
		check(embedded_crest!=null and embedded_crest.texture==identity.texture_for("liman"),"actual embedded İstanbulspor crest")
	else:
		check(menu.find_child("SlotClubCrest2",true,false)==null,"unverified İstanbulspor crest not invented")
	check(menu.find_child("CareerSlotPlay3",true,false).text.begins_with("YENİ KARİYER") and menu.find_child("CareerSlotReset3",true,false)==null and menu.find_child("SlotXP3",true,false)==null,"empty third slot has new-career control, no invented progress")
	var backdrop:=menu.find_child("MenuStadiumBackdrop",true,false) as TextureRect
	check(backdrop.texture!=null and menu.find_child("FutbolShield",true,false)!=null,"stadium backdrop or safe renderable fallback and original shield")
	check(menu.find_children("*","Node3D",true,false).is_empty() and not menu.settings_overlay.visible,"lightweight 2D selector, no match scene/3D preview and settings hidden")
	if ResourceLoader.exists(Entry.BACKDROP_PATH):
		check(backdrop.texture.resource_path==Entry.BACKDROP_PATH and backdrop.texture.get_width()>=1280,"actual imported stadium backdrop used, not fallback")
	var scroller:=menu.find_child("MainMenuScroll",true,false) as ScrollContainer
	var bg:=menu.get_child(0) as ColorRect
	for extent in [Vector2(1344,756),Vector2(1280,576),Vector2(1280,500),Vector2(900,460),Vector2(700,400)]:
		bg.size=extent
		for tick in range(3): await process_frame
		var bounds:=scroller.get_global_rect()
		var fits:=true
		for i in range(1,4):
			var card:=menu.find_child("CareerSlot%d"%i,true,false) as Control
			var play:=menu.find_child("CareerSlotPlay%d"%i,true,false) as Button
			fits=fits and bounds.position.x<=card.get_global_rect().position.x and bounds.end.x>=card.get_global_rect().end.x and card.get_global_rect().encloses(play.get_global_rect()) and play.get_global_rect().size.y>=40.0
		check(fits and bounds.encloses(menu.find_child("MenuSettings",true,false).get_global_rect()) and bounds.encloses(menu.find_child("GameVersion",true,false).get_global_rect()),"safe slot card/action/header layout "+str(extent))
		if extent.x>=1280.0:
			check(bounds.encloses(menu.list.get_global_rect()) and not menu.find_child("FirstTouchLab",true,false).is_visible_in_tree() and not menu.find_child("RenderFPSLimit",true,false).is_visible_in_tree(),"all three slots visible and settings/lab not crowding selector "+str(extent))
	# Exercise actual destructive dialog only on isolated slot 1.
	menu.find_child("CareerSlotReset1",true,false).pressed.emit()
	check(is_instance_valid(menu.dialog) and menu.dialog.dialog_text.contains("Berat Demir") and menu.dialog.dialog_text.contains("geri alınamaz") and menu.dialog.dialog_text.contains("devam eden maç"),"reset identifies specific player and explicitly warns about irreversible career/match deletion")
	await process_frame
	check(FileAccess.file_exists(Entry.slot_path(PBASE,1)) and FileAccess.file_exists(Entry.slot_path(CBASE,1)+".match") and menu.dialog.get_cancel_button().has_focus(),"opening reset neither deletes nor focuses destructive confirmation")
	menu.dialog.canceled.emit()
	await process_frame
	check(FileAccess.file_exists(Entry.slot_path(PBASE,1)) and FileAccess.file_exists(Entry.slot_path(CBASE,1)+".match"),"cancel preserves profile, career, and match snapshot")
	menu.find_child("CareerSlotReset1",true,false).pressed.emit()
	menu.dialog.confirmed.emit()
	for tick in range(2): await process_frame
	check(not FileAccess.file_exists(Entry.slot_path(PBASE,1)) and not FileAccess.file_exists(Entry.slot_path(CBASE,1)) and not FileAccess.file_exists(Entry.slot_path(CBASE,1)+".match"),"confirmed reset removes only chosen slot and match snapshot")
	check(menu.find_child("CareerSlotPlay1",true,false).text.begins_with("YENİ KARİYER") and menu.find_child("CareerSlotReset1",true,false)==null and FileAccess.file_exists(Entry.slot_path(PBASE,2)),"slot card refreshes to empty, other career unchanged")
	menu.find_child("CareerSlotPlay2",true,false).pressed.emit()
	check(await wait_scene("res://career.tscn"),"continue enters real career scene")
	check(Profile.save_path==Entry.slot_path(PBASE,2) and Career.save_path==Entry.slot_path(CBASE,2) and Profile.current.first==fixture2.profile.first and Career.current.level==fixture2.career.level,"continue routes exact separate profile and progress")
	current_scene.queue_free()
	current_scene=null
	await process_frame
	menu=make_menu()
	await process_frame
	menu.find_child("CareerSlotPlay3",true,false).pressed.emit()
	check(await wait_scene("res://creator.tscn"),"new empty slot enters real creator scene")
	check(Profile.save_path==Entry.slot_path(PBASE,3) and Career.save_path==Entry.slot_path(CBASE,3) and not FileAccess.file_exists(Profile.save_path),"new career routes separate empty slot without save mutation")
	current_scene.queue_free()
	current_scene=null
	await process_frame
	Profile.save_path=old_profile_path
	Career.save_path=old_career_path
	Profile.current=old_profile
	Career.current=old_career
	Career.session=old_session
	clear_fixtures()
	print("ENTRY_CARDS_0146 ",checks-failures,"/",checks)
	quit(failures)
