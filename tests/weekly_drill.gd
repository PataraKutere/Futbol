extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
var failures:=0
var checks:=0
func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func _initialize() -> void:
	run.call_deferred()
func wait_scene(path:String) -> bool:
	var deadline:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<deadline:
		if current_scene!=null and current_scene.scene_file_path==path and get_first_node_in_group("scene_loading_overlay")==null:
			return true
		await process_frame
	return false
func wait_attempt(drill:Node,num:int) -> bool:
	for i in range(450):
		if drill.attempts>=num:
			return true
		await physics_frame
	return false
func wait_ready(drill:Node) -> void:
	for i in range(150):
		if not drill.pass_button.disabled:
			return
		await physics_frame
func run() -> void:
	Career.save_path="user://weekly_drill_test_career.json"
	Profile.save_path="user://weekly_drill_test_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Test"
	Profile.current.last="Oyuncu"
	check(Profile.save(Profile.current,Profile.save_path),"profile saved")
	var legacy:=Career.fresh()
	legacy.erase("weekly_training_last")
	legacy.stage="professional"
	legacy.club="anadolu"
	legacy.league=League.fresh(legacy.club)
	legacy.contract={"salary":45000,"seasons":1,"club":legacy.club}
	legacy.wallet=42000
	legacy.matches=3
	check(Career.save(legacy,Career.save_path),"legacy saved")
	Career.current=Career.load_saved(Career.save_path)
	Career.ensure()
	check(Career.current.weekly_training_last.is_empty() and Career.current.wallet==42000 and Career.current.matches==3,"legacy migration preserves career")
	var before:=FileAccess.get_sha256(Career.save_path)
	var profile_before:=FileAccess.get_sha256(Profile.save_path)
	change_scene_to_file("res://career.tscn")
	check(await wait_scene("res://career.tscn"),"career screen enters")
	var entry:=current_scene.find_child("WeeklyDrillButton",true,false) as Button
	check(entry!=null and not entry.disabled,"weekly entry visible and enabled")
	if not entry:
		quit(1)
		return
	entry.pressed.emit()
	if not await wait_scene("res://training.tscn"):
		check(false,"actual menu scene transition")
		quit(1)
		return
	var drill=current_scene
	check(not Career.weekly_drill_ticket.is_empty() and FileAccess.get_sha256(Career.save_path)==before,"opening earns nothing")
	drill.aim.value=35.0
	drill.power.value=0.15
	drill.pass_button.pressed.emit()
	check(await wait_attempt(drill,1),"weak off-target physical attempt completes")
	check(drill.hits==0 and drill.attempts==1,"miss counts as miss")
	await wait_ready(drill)
	var cancel_target:Vector3=drill.gate.position
	drill.aim.value=rad_to_deg(atan2(cancel_target.x,-cancel_target.z))
	drill.power.value=0.95
	drill.pass_button.pressed.emit()
	check(await wait_attempt(drill,2) and drill.hits==1,"physical successful pass before cancelling")
	check(FileAccess.get_sha256(Career.save_path)==before,"partial success earns nothing")
	drill.quit_button.pressed.emit()
	check(await wait_scene("res://career.tscn"),"cancel returns to actual career")
	check(Career.weekly_drill_ticket.is_empty() and FileAccess.get_sha256(Career.save_path)==before,"partial cancellation earns nothing")
	entry=current_scene.find_child("WeeklyDrillButton",true,false)
	entry.pressed.emit()
	if not await wait_scene("res://training.tscn"):
		check(false,"retry scene transition")
		quit(1)
		return
	drill=current_scene
	for i in range(6):
		await wait_ready(drill)
		var target:Vector3=drill.gate.position
		drill.aim.value=rad_to_deg(atan2(target.x,-target.z)) if i!=1 else -35.0
		drill.power.value=0.95
		drill.pass_button.pressed.emit()
		check(await wait_attempt(drill,i+1),"physical attempt %d finishes" % (i+1))
		check(drill.hits==i+1-(1 if i>=1 else 0),"physical hit/miss %d" % (i+1))
	check(drill.finished and drill.saved and drill.hits==5,"finite complete drill")
	check(Career.current.xp==25 and Career.current.weekly_training_last.hits==5,"only earned XP awarded")
	check(not Career.complete_weekly_drill(drill.ticket,6,6),"duplicate completion rejected")
	check(not Career.weekly_drill_available(Career.current),"same week unavailable")
	check(FileAccess.get_sha256(Profile.save_path)==profile_before,"profile unchanged")
	var result:=Career.load_saved(Career.save_path)
	check(result.xp==25 and result.wallet==42000 and result.matches==3 and result.weekly_training_last.hits==5,"result reload and original career intact")
	drill.quit_button.pressed.emit()
	check(await wait_scene("res://career.tscn"),"finish returns")
	check(current_scene.find_child("WeeklyDrillButton",true,false)==null,"completed week has no replay entry")
	Career.current.league.round+=1
	check(Career.weekly_drill_available(Career.current),"new league week opens")
	var ticket:=Career.begin_weekly_drill()
	var old_path:=Career.save_path
	Career.save_path="user://weekly_drill_other_slot.json"
	check(not Career.complete_weekly_drill(ticket,6,6),"ticket cannot reward another slot")
	Career.save_path=old_path
	Career.cancel_weekly_drill(ticket)
	for path in [Career.save_path,Profile.save_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if current_scene!=null:
		current_scene.queue_free()
	for i in range(4):
		await process_frame
	print("WEEKLY_DRILL checks=%d failures=%d" % [checks,failures])
	quit.call_deferred(1 if failures else 0)
