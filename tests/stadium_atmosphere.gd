extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Preferences=preload("res://scripts/control_preferences.gd")
const Atmosphere=preload("res://scripts/stadium_atmosphere.gd")
var failures:=0
var checks:=0
var previous_config:=PackedByteArray()
var config_existed:=false

func check(condition:bool,message:String) -> void:
	checks+=1
	if condition:
		print("PASS ATMOSPHERE ",message)
	else:
		failures+=1
		push_error("FAIL ATMOSPHERE "+message)

func _initialize() -> void:
	run.call_deferred()

func wait_scene(path:String) -> bool:
	var deadline:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<deadline:
		if current_scene!=null and current_scene.scene_file_path==path and get_first_node_in_group("scene_loading_overlay")==null:
			return true
		await process_frame
	return false

func choose(button:OptionButton,mode:String) -> void:
	var index:=Preferences.ATMOSPHERE_MODES.find(mode)
	button.select(index)
	button.item_selected.emit(index)

func inspect_match(m:Node,mode:String) -> void:
	check(m.atmosphere_mode==mode,"match public atmosphere "+mode)
	var a=m.stadium_atmosphere
	check(a is Node3D and a.world.environment==a.environment,"real world environment")
	check(a.environment.background_mode==Environment.BG_SKY and a.environment.sky.sky_material is ProceduralSkyMaterial,"real procedural sky")
	check(a.environment.fog_enabled and a.environment.fog_density>0 and a.environment.fog_density<=0.005 and not a.environment.volumetric_fog_enabled and not a.environment.glow_enabled,"modest fog, no volumetric/glow")
	check(a.environment.sky.radiance_size==Sky.RADIANCE_SIZE_32,"small sky radiance budget")
	check(a.key_light.shadow_enabled and not a.fill_light.shadow_enabled and is_zero_approx(a.key_light.light_angular_distance),"only one ordinary shadowed key")
	var batch=m.find_child("StadiumLampBatch",false,false) as MultiMeshInstance3D
	check(batch!=null and batch.material_override==a.lamp_material and batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"actual shared lamp batch")
	check(a.stand_materials.size()>=6,"shared bowl materials reused")
	for item in a.stand_materials:
		if mode=="night":
			check(item.material.albedo_color.get_luminance()<item.base.get_luminance(),"bowl darkened independently of pitch")
			break
		if mode=="day":
			check(item.material.albedo_color.is_equal_approx(item.base),"day bowl colors unchanged")
			break
	match mode:
		"day":
			check(not a.fill_light.visible and not a.lamp_material.emission_enabled and a.key_light.rotation_degrees.x< -45,"natural daytime only")
		"sunset":
			check(a.key_light.rotation_degrees.x> -35 and a.key_light.shadow_blur>1.0 and a.sky_material.sky_horizon_color.r>a.sky_material.sky_horizon_color.b,"warm low sun, longer softened shadow")
			check(a.fill_light.visible and a.lamp_material.emission_enabled and a.lamp_material.emission_energy_multiplier<1.0,"partial dusk floodlights")
		"night":
			check(a.sky_material.sky_top_color.b>a.sky_material.sky_top_color.r and a.sky_material.sky_top_color.r<0.08 and a.key_light.sky_mode==DirectionalLight3D.SKY_MODE_LIGHT_ONLY,"navy night sky without false sun")
			check(a.fill_light.visible and a.lamp_material.emission_enabled and a.lamp_material.emission_energy_multiplier>1.0,"cool floodlights enabled")

func cleanup() -> void:
	if config_existed:
		var file:=FileAccess.open(Preferences.FILE,FileAccess.WRITE)
		file.store_buffer(previous_config)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Preferences.FILE))
	for path in [Career.save_path,Career.save_path+".match",Profile.save_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func finish() -> void:
	cleanup()
	print("STADIUM_ATMOSPHERE %d/%d passed" % [checks-failures,checks])
	quit.call_deferred(1 if failures else 0)

func run() -> void:
	config_existed=FileAccess.file_exists(Preferences.FILE)
	if config_existed:
		previous_config=FileAccess.get_file_as_bytes(Preferences.FILE)
	var legacy:=ConfigFile.new()
	legacy.set_value("touch","button_size_percent",110)
	legacy.set_value("presentation","feel","Sert")
	legacy.set_value("match","duration_minutes",6)
	check(legacy.save(Preferences.FILE)==OK,"legacy preferences fixture")
	check(Preferences.get_atmosphere()=="day","legacy daylight fallback")
	check(Preferences.set_atmosphere("invalid")==ERR_INVALID_PARAMETER and Preferences.get_atmosphere()=="day","invalid choice rejected")
	Career.save_path="user://atmosphere_career_test.json"
	Profile.save_path="user://atmosphere_profile_test.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Test"
	Profile.current.last="Oyuncu"
	check(Profile.save(Profile.current,Profile.save_path),"isolated profile")
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.current.wallet=12345
	Career.current.xp=17
	check(Career.save(Career.current,Career.save_path),"isolated existing career")
	var before:=FileAccess.get_sha256(Career.save_path)
	var profile_before:=FileAccess.get_sha256(Profile.save_path)
	change_scene_to_file("res://entry.tscn")
	check(await wait_scene("res://entry.tscn"),"actual entry menu")
	current_scene.open_settings()
	await process_frame
	await process_frame
	var choice:=current_scene.find_child("MatchAtmosphere",true,false) as OptionButton
	check(choice!=null and choice.is_visible_in_tree() and choice.item_count==3 and choice.get_item_text(0)=="Gündüz","three Turkish atmosphere choices")
	if choice==null:
		finish()
		return
	choose(choice,"sunset")
	check(Preferences.get_atmosphere()=="sunset","menu persists actual sunset selection")
	check(Preferences.get_percent()==110 and Preferences.get_preset()=="Sert" and Preferences.get_match_minutes()==6,"existing settings preserved")
	check(FileAccess.get_sha256(Career.save_path)==before and FileAccess.get_sha256(Profile.save_path)==profile_before,"setting leaves existing saves byte-identical")
	# Actual career menu, select night, then launch the existing career match.
	change_scene_to_file("res://career.tscn")
	check(await wait_scene("res://career.tscn"),"actual career screen")
	choice=current_scene.find_child("CareerMatchAtmosphere",true,false) as OptionButton
	check(choice!=null and choice.selected==1,"career menu reflects persisted sunset")
	if choice==null:
		finish()
		return
	choose(choice,"night")
	check(Preferences.get_atmosphere()=="night","career setting persists night")
	check(FileAccess.get_sha256(Career.save_path)==before and FileAccess.get_sha256(Profile.save_path)==profile_before,"career option does not mutate save")
	current_scene.launch()
	check(await wait_scene("res://main.tscn"),"actual career launch")
	if current_scene==null or current_scene.scene_file_path!="res://main.tscn":
		finish()
		return
	var m=current_scene
	m.set_physics_process(false)
	inspect_match(m,"night")
	check(m.career_match and m.players.size()==22 and m.ball!=null and m.match_duration_seconds==360,"career and 11v11 unchanged")
	var before_pos:Vector3=m.ball.position
	var before_score:Array=m.score.duplicate()
	check(m.apply_atmosphere("day"),"day profile applied to actual match")
	inspect_match(m,"day")
	check(m.apply_atmosphere("sunset"),"sunset profile applied to actual match")
	inspect_match(m,"sunset")
	var lamp_start:float=m.stadium_atmosphere.lamp_material.emission_energy_multiplier
	var fill_start:float=m.stadium_atmosphere.fill_light.light_energy
	var clock_before:float=m.clock
	m.clock=m.match_duration_seconds*0.85
	m.update_match_atmosphere()
	check(m.stadium_atmosphere.lamp_material.emission_energy_multiplier>lamp_start and m.stadium_atmosphere.fill_light.light_energy>fill_start,"actual sunset match gradually illuminates floodlights")
	m.clock=clock_before
	check(m.ball.position==before_pos and m.score==before_score and m.players.size()==22,"visual switching never touches match state")
	check(not m.apply_atmosphere("bad") and m.atmosphere_mode=="sunset","invalid runtime mode rejected")
	check(Preferences.get_atmosphere()=="night","runtime capture switches do not override local preference")
	check(FileAccess.get_sha256(Career.save_path)==before and FileAccess.get_sha256(Profile.save_path)==profile_before,"no career/profile write from atmosphere")
	Career.session={}
	# Check actual stadium end roofs and supports use existing shared batches;
	# the new end structures must not introduce any extra physics bodies.
	var statics:=m.find_children("*","StaticBody3D",false,false)
	check(statics.size()==7,"existing pitch and six goal-frame colliders only")
	m.queue_free()
	for i in range(4):
		await process_frame
	finish()
