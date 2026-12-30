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
func open_mode(id:String) -> Node:
	var b:=current_scene.find_child(id,true,false) as Button
	check(b!=null and not b.disabled,"menu button "+id)
	if b==null:
		return null
	b.pressed.emit()
	if await wait_scene("res://training.tscn"):
		return current_scene
	check(false,"training scene access")
	return null
func go_back(drill:Node) -> void:
	drill.quit_button.pressed.emit()
	check(await wait_scene("res://career.tscn"),"real menu return")
func wait_attempt(drill:Node,num:int) -> bool:
	for i in range(650):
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
	Career.save_path="user://weekly_modes_career.json"
	Profile.save_path="user://weekly_modes_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Test"
	Profile.current.last="Oyuncu"
	check(Profile.save(Profile.current,Profile.save_path),"profile saved")
	var old:=Career.fresh()
	old.stage="professional"
	old.club="anadolu"
	old.league=League.fresh(old.club)
	old.contract={"salary":45000,"seasons":1,"club":old.club}
	old.wallet=34000
	old.xp=25
	old.weekly_training_last={"week_key":"season:1:week:0","hits":5,"attempts":6,"xp":25}
	check(Career.save(old,Career.save_path),"0.12.23 save fixture")
	Career.current=Career.load_saved(Career.save_path)
	check(Career.current.weekly_training_last.mode=="pass" and Career.current.xp==25 and not Career.weekly_drill_available(Career.current),"old weekly record migrated and weekly cap retained")
	var before:=FileAccess.get_sha256(Career.save_path)
	change_scene_to_file("res://career.tscn")
	check(await wait_scene("res://career.tscn"),"actual career menu")
	var last_result:=current_scene.find_child("WeeklyLastResult",true,false) as Label
	check(last_result!=null and last_result.text.contains("5 / 6") and last_result.text.contains("+25 XP"),"migrated result shown in actual menu")
	var status:=current_scene.find_child("WeeklyRewardStatus",true,false) as Label
	check(status!=null and status.text.contains("+0 XP"),"weekly reward cap shown")
	var shortcut:=current_scene.find_child("CareerJumpTraining",true,false) as Button
	check(shortcut!=null,"training shortcut exists")
	shortcut.pressed.emit()
	await process_frame
	await process_frame
	check(current_scene.scroll.scroll_vertical>0,"shortcut scrolls to training section")
	var drill=await open_mode("WeeklyShotButtonPractice")
	if drill==null:
		quit(1)
		return
	check(drill.mode=="shot" and drill.practice,"shot practice selected")
	for i in range(6):
		await wait_ready(drill)
		var target:Vector3=drill.gate.position
		drill.aim.value=rad_to_deg(atan2(target.x,-target.z)) if i!=1 else -35.0
		drill.power.value=0.8
		drill.loft.value=5.5 if target.y>1.0 else 3.5
		drill.pass_button.pressed.emit()
		check(await wait_attempt(drill,i+1),"shot attempt %d completed" % (i+1))
		if i==1:
			check(drill.feedback.text.contains("düzelt"),"physical missed shot provides actionable correction")
		print("shot ",i+1," hits=",drill.hits," target=",target," elapsed=",drill.elapsed)
	check(drill.hits==5 and drill.finished and drill.saved,"shot mode has real hit and miss")
	check(drill.feedback.text.contains("5/6") and drill.feedback.text.contains("+0 XP"),"final practice feedback reflects real score and reward")
	check(FileAccess.get_sha256(Career.save_path)==before and Career.current.xp==25,"practice never changes save or XP")
	await go_back(drill)
	drill=await open_mode("WeeklyDrillButtonPractice")
	if drill==null:
		quit(1)
		return
	for i in range(3650):
		if drill.finished:
			break
		await physics_frame
	check(drill.finished and drill.timed_out and drill.elapsed>=60.0 and drill.attempts==0,"60s cap ends idle session without attempts")
	check(FileAccess.get_sha256(Career.save_path)==before and Career.weekly_drill_ticket.is_empty(),"timeout cannot reward or alter record")
	await go_back(drill)
	# Move to a new league week, then play sprint via actual controls.
	Career.current.league=League.advance(Career.current.league,Career.current.club,[1,0])
	check(Career.persist(Career.current),"new week saved")
	change_scene_to_file("res://career.tscn")
	check(await wait_scene("res://career.tscn"),"new week menu")
	drill=await open_mode("WeeklyShotButton")
	if drill==null:
		quit(1)
		return
	var new_week_before:=FileAccess.get_sha256(Career.save_path)
	var timeout_target:Vector3=drill.gate.position
	drill.aim.value=rad_to_deg(atan2(timeout_target.x,-timeout_target.z))
	drill.power.value=0.8
	drill.loft.value=3.5
	drill.pass_button.pressed.emit()
	check(await wait_attempt(drill,1) and drill.hits==1,"reward shot success before timeout")
	for i in range(3650):
		if drill.finished:
			break
		await physics_frame
	check(drill.timed_out and drill.hits==1 and Career.weekly_drill_ticket.is_empty(),"partial successful reward session expires")
	check(FileAccess.get_sha256(Career.save_path)==new_week_before and Career.weekly_drill_available(Career.current),"timeout gives no free XP and preserves eligibility")
	await go_back(drill)
	drill=await open_mode("WeeklySprintButton")
	if drill==null:
		quit(1)
		return
	check(drill.mode=="sprint" and not drill.practice,"reward sprint selected")
	drill.pass_button.pressed.emit()
	check(await wait_attempt(drill,1) and drill.hits==0,"idle first gate naturally fails")
	var movement_dirs:=[Vector2(-1,-1),Vector2(0,-1),Vector2(1,-1),Vector2(-1,0),Vector2.ZERO,Vector2(1,0),Vector2(-1,1),Vector2(0,1),Vector2(1,1)]
	var held:=-1
	var prior_attempt:=-1
	for i in range(2900):
		if drill.finished:
			break
		var sprint:bool=drill.attempts%2==0
		if sprint!=drill.sprinting:
			drill.sprint_button.pressed.emit()
		var offset:=Vector2(drill.gate.position.x-drill.player.position.x,drill.gate.position.z-drill.player.position.z)
		var index:=-1
		if sprint or offset.length()>0.80:
			var best:=-2.0
			for j in range(movement_dirs.size()):
				if j==4:
					continue
				var value:float=movement_dirs[j].normalized().dot(offset.normalized())
				if value>best:
					best=value
					index=j
		if index!=held:
			if held>=0:
				drill.find_child("Move%d" % held,true,false).button_up.emit()
			held=index
			if held>=0:
				drill.find_child("Move%d" % held,true,false).button_down.emit()
		if drill.attempts!=prior_attempt:
			prior_attempt=drill.attempts
			print("course attempt ",prior_attempt," hits=",drill.hits," position=",drill.player.position)
		await physics_frame
	if held>=0:
		drill.find_child("Move%d" % held,true,false).button_up.emit()
	check(drill.finished and drill.saved and drill.hits==5,"sprint course earns real success and records miss")
	check(Career.current.weekly_training_last.mode=="sprint" and Career.current.weekly_training_last.hits==drill.hits and Career.current.xp==25+drill.hits*5,"new-week reward exactly matches physical score")
	check(Career.current.wallet==34000,"wallet preserved")
	var result:=Career.load_saved(Career.save_path)
	check(result.weekly_training_last.mode=="sprint" and result.xp==Career.current.xp and not Career.weekly_drill_available(result),"bounded reward persists")
	await go_back(drill)
	check(current_scene.find_child("WeeklySprintButtonPractice",true,false)!=null,"practice remains available")
	for path in [Career.save_path,Profile.save_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("WEEKLY_MODES checks=%d failures=%d" % [checks,failures])
	quit.call_deferred(1 if failures else 0)
