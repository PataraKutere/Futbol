extends SceneTree
const Lab=preload("res://scripts/first_touch_lab.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
var failures:=0
var checks:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS LAB ",label)
	else:
		failures+=1
		push_error("FAIL LAB "+label)
func wait_scene(path:String)->bool:
	var until:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<until:
		await process_frame
		if current_scene!=null and current_scene.scene_file_path==path and get_first_node_in_group("scene_loading_overlay")==null:
			return true
	return false
func digest(path:String)->String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
func run()->void:
	Lab.clear()
	check(not Lab.consume(false),"no opt-in at default")
	Lab.arm()
	check(not Lab.consume(true) and not Lab.consume(false),"career denies and consumes pending opt-in")
	var profile_path:String=Profile.save_path
	var career_path:String=Career.save_path
	var before:PackedStringArray=[digest(profile_path),digest(career_path),digest(career_path+".match")]
	change_scene_to_file("res://entry.tscn")
	if not await wait_scene("res://entry.tscn"):
		push_error("Menu did not open")
		quit(1)
		return
	current_scene.open_settings()
	for i in range(3): await process_frame
	var button:Button=current_scene.find_child("FirstTouchLab",true,false)
	check(is_instance_valid(button) and button.is_visible_in_tree() and button.text.contains("Deneysel / Kayıtsız"),"explicit standalone experimental mode in real menu")
	if not is_instance_valid(button):
		quit(1)
		return
	current_scene.settings_scroll.ensure_control_visible(button)
	for i in range(3): await process_frame
	button.pressed.emit()
	if not await wait_scene("res://main.tscn"):
		push_error("Lab match did not open")
		quit(1)
		return
	var m=current_scene
	check(m.experimental_first_touch and not m.career_match and Career.session.is_empty(),"button opens real match without career")
	check(not Lab.pending,"opt-in consumed exactly once")
	m.suspend_match()
	if not await wait_scene("res://entry.tscn"):
		push_error("Lab exit did not return to menu")
		quit(1)
		return
	check(Profile.save_path==profile_path and Career.save_path==career_path and before==PackedStringArray([digest(profile_path),digest(career_path),digest(career_path+".match")]),"no profile, career or in-progress match file changed")
	check(not Lab.consume(false),"subsequent normal match has no opt-in")
	current_scene.queue_free()
	m=null
	button=null
	for i in range(180): await process_frame
	print("FIRST_TOUCH_LAB %d/%d"%[checks-failures,checks])
	quit(failures)
