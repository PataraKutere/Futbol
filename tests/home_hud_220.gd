extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Entry=preload("res://scripts/entry.gd")
const OUT:="user://visual_home_hud_220/"
const PBASE:="user://home_hud_220_p.json"
const CBASE:="user://home_hud_220_c.json"
var checks:=0
var failures:=0
var capture_enabled:=false
func _initialize()->void: run.call_deferred()
func check(ok:bool,message:String)->void:
	checks+=1
	if ok: print("PASS HOME_HUD_220 ",message)
	else:
		failures+=1
		push_error("HOME_HUD_220 "+message)
func frames(n:int=4)->void:
	for i in n: await process_frame
func shot(label:String)->void:
	if not capture_enabled: return
	await frames(5)
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image!=null and not image.is_empty() and image.save_png(OUT+label+".png")==OK,"actual Mobile Vulkan "+label)
	print("HOME_HUD_220 ",label," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func run()->void:
	capture_enabled=RenderingServer.get_rendering_device()!=null
	root.size=Vector2i(1600,720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for i in range(1,4):
		for path in [Entry.slot_path(PBASE,i),Entry.slot_path(CBASE,i)]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	var menu=load("res://entry.tscn").instantiate()
	menu.profile_slot_base=PBASE
	menu.career_slot_base=CBASE
	root.add_child(menu)
	current_scene=menu
	await frames()
	check(menu.home_slot==0 and menu.find_child("HomeTraining",true,false).disabled and menu.find_child("HomeJournal",true,false).disabled,"empty careers cannot invoke unavailable shortcuts")
	for i in range(1,3):
		var profile:=Profile.defaults()
		profile.first=["Berat","Deniz"][i-1]
		profile.last=["Demir","Kaya"][i-1]
		profile.role=["ST","CM"][i-1]
		var career:=Career.fresh()
		career.club="marmara"
		career.level=i+2
		career.xp=65*i
		check(Profile.save(profile,Entry.slot_path(PBASE,i)) and Career.save(career,Entry.slot_path(CBASE,i)),"isolated save %d"%i)
		menu.refresh_slot(i)
	await frames()
	check(menu.home_slot==1 and not menu.find_child("HomeTraining",true,false).disabled,"occupied slot activates career navigation")
	menu.find_child("HomeSelectSlot2",true,false).pressed.emit()
	check(menu.home_slot==2,"number badge changes active shortcut career")
	for extent in [Vector2i(1600,720),Vector2i(1280,720)]:
		root.size=extent
		await frames()
		var bounds:Rect2=menu.find_child("MainMenuScroll",true,false).get_global_rect()
		for card in menu.home_cards:
			check(bounds.encloses(card.get_global_rect()) and card.size.y>=48 and card.size.x>=48,"native home target fits "+card.name+" "+str(extent))
		await shot("home_%dx%d"%[extent.x,extent.y])
	menu.find_child("HomeTest",true,false).pressed.emit()
	await frames()
	check(menu.settings_open and menu.find_child("TestMatchForm",true,false).visible,"test shortcut opens actual non-saving configuration")
	menu.close_settings()
	menu.find_child("HomeControls",true,false).pressed.emit()
	await frames()
	check(menu.settings_open and menu.find_child("ControlGuideText",true,false).visible,"controls shortcut opens actual guide")
	menu.close_settings()
	menu.find_child("HomeSettings",true,false).pressed.emit()
	await frames()
	check(menu.settings_open,"settings shortcut is real modal")
	await shot("settings")
	menu.close_settings()
	menu.find_child("HomeSelectSlot1",true,false).pressed.emit()
	# Route metadata consumed once by real career screen (integration hook).
	if not capture_enabled:
		menu.find_child("HomeTraining",true,false).pressed.emit()
		check(get_meta("edo_home_section","")=="training" and Profile.save_path==Entry.slot_path(PBASE,1),"actual training shortcut routes chosen saved career")
		for i in range(600):
			await process_frame
			if get_first_node_in_group("scene_loading_overlay")==null and current_scene!=null and current_scene.scene_file_path=="res://career.tscn": break
			OS.delay_msec(2)
		check(is_instance_valid(current_scene) and current_scene.scene_file_path=="res://career.tscn","native career scene opens from selected shortcut")
		remove_meta("edo_home_section")
		if is_instance_valid(current_scene): current_scene.queue_free()
		elif is_instance_valid(menu): menu.queue_free()
	else:
		# Headless branch tests threaded career routing. Software Vulkan
		# capture stays focused on the actual home and actual match scenes.
		menu.queue_free()
	current_scene=null
	await frames()
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Demir"
	Career.session={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.restart=""
	m.ball.freeze=false
	m.user.position=Vector3(0,0.02,-3)
	m.ball.position=Vector3(0,0.12,-3.65)
	m.carrier=m.user
	m.controls.mode=1
	m.camera.position=Vector3(25,24,0)
	m.camera.look_at(Vector3(0,0,-2))
	for extent in [Vector2i(1600,720),Vector2i(1280,720)]:
		root.size=extent
		await frames()
		var h=m.controls
		h.layout()
		var safe:=Rect2(Vector2(h.inset,h.safe_top),h.size-Vector2(h.inset*2,h.safe_top+h.safe_bottom))
		check(safe.encloses(h.profile_rect()) and safe.encloses(h.score_rect(h.top_mid())) and safe.encloses(h.radar_rect()),"real HUD safe layout "+str(extent))
		await shot("hud_%dx%d"%[extent.x,extent.y])
		var pos:Vector2=h.btns["ŞUT"]*h.size
		h.touch(91,pos,true)
		h.shot_hold=0.92
		h.style="GÜÇ"
		check(h.live_charge().charge>=0.90,"power indicator actual charged input")
		await shot("hud_charge_%dx%d"%[extent.x,extent.y])
		h.cancel_finger(91)
		check(h.live_charge().is_empty() and h.actions.is_empty(),"cancel clears charge without accidental strike")
	m.queue_free()
	await frames()
	for i in range(1,4):
		for path in [Entry.slot_path(PBASE,i),Entry.slot_path(CBASE,i)]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("HOME_HUD_220 %d/%d"%[checks-failures,checks])
	quit(failures)
