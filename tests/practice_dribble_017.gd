extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Driver=preload("res://tests/weekly_230_driver.gd")
var driver:RefCounted
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("PRACTICE_DRIBBLE "+label)
func wait_scene(path:String)->bool:
	var limit:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<limit:
		if current_scene!=null and current_scene.scene_file_path==path and get_first_node_in_group("scene_loading_overlay")==null: return true
		await process_frame
	return false
func open_mode(id:String)->Node:
	var b:=current_scene.find_child(id,true,false) as Button
	check(b!=null and not b.disabled,"actual career button "+id)
	if b==null: return null
	b.pressed.emit()
	if await wait_scene("res://training.tscn"): return current_scene
	check(false,"training scene transition")
	return null
func touch(index:int,pos:Vector2,pressed:bool)->void:
	var t:=InputEventScreenTouch.new()
	t.index=index
	t.position=pos
	t.pressed=pressed
	root.push_input(t,true)
func run()->void:
	driver=Driver.new(self)
	Career.save_path="user://practice017_career.json"
	Profile.save_path="user://practice017_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Test"
	Profile.current.last="Oyuncu"
	check(Profile.save(Profile.current,Profile.save_path),"profile saved")
	var state:=Career.fresh()
	state.stage="professional"
	state.club="anadolu"
	state.league=League.fresh(state.club)
	state.contract={"salary":45000,"seasons":1,"club":state.club}
	state.xp=25
	check(Career.save(state,Career.save_path),"career saved")
	Career.current=Career.load_saved(Career.save_path)
	var before:=FileAccess.get_sha256(Career.save_path)
	var profile_before:=FileAccess.get_sha256(Profile.save_path)
	change_scene_to_file("res://career.tscn")
	check(await wait_scene("res://career.tscn"),"career menu opens")
	check(Career.weekly_drill_available(Career.current),"unspent weekly reward available")
	for id in ["WeeklyDrillButtonPractice","WeeklyShotButtonPractice","WeeklySprintButtonPractice","WeeklyDribbleButtonPractice","WeeklyDribbleButton"]:
		check(current_scene.find_child(id,true,false)!=null,"practice/reward choice visible "+id)
	var drill=await open_mode("WeeklyDribbleButtonPractice")
	if drill==null: quit(1); return
	check(drill.mode=="dribble" and drill.practice,"practice is explicitly reward-free")
	check(drill.cones.size()==2 and drill.cone is StaticBody3D and drill.cone.get_child(0) is CollisionShape3D and drill.ball is RigidBody3D,"two real obstacles and rigid body ball")
	await play_course(drill,true)
	check(drill.finished and drill.saved and drill.hits>0 and drill.hits<6,"physical course produces success and miss")
	check(Career.weekly_drill_available(Career.current) and Career.current.xp==25 and FileAccess.get_sha256(Career.save_path)==before and FileAccess.get_sha256(Profile.save_path)==profile_before,"practice leaves all career data and reward untouched")
	drill.quit_button.pressed.emit()
	check(await wait_scene("res://career.tscn"),"actual menu return")
	# Existing reward path still available; cancel it before completion.
	drill=await open_mode("WeeklyDribbleButton")
	if drill!=null:
		check(not drill.practice,"reward mode remains distinct")
		drill.pass_button.pressed.emit()
		driver.move(drill,17,Vector2.UP,true)
		for i in range(90): await physics_frame
		driver.touch(17,Vector2.ZERO,false)
		check(drill.station_contact or bool(drill.last_station_detail.get("cone_contact",false)),"real cone collision detected from direct path")
		check(drill.hits==0,"cone contact does not score")
		drill.quit_button.pressed.emit()
		check(await wait_scene("res://career.tscn"),"return after abandoning")
		check(Career.weekly_drill_ticket.is_empty() and FileAccess.get_sha256(Career.save_path)==before,"cancel accrues no XP")
	drill=await open_mode("WeeklyDribbleButton")
	if drill!=null:
		await play_course(drill,false)
		check(drill.saved and drill.hits==5,"actual rewarded drill five genuine successes")
		check(Career.current.weekly_training_last.mode=="dribble" and Career.current.xp==50 and Career.current.weekly_training_last.hits==5,"weekly XP equals five real scored stations")
		var reloaded:=Career.load_saved(Career.save_path)
		check(reloaded.weekly_training_last.mode=="dribble" and reloaded.xp==50 and not Career.weekly_drill_available(reloaded),"new mode persists and weekly reward cannot repeat")
		drill.quit_button.pressed.emit()
		check(await wait_scene("res://career.tscn"),"rewarded drill returns")
		check(current_scene.find_child("WeeklyDribbleButton",true,false)==null and current_scene.find_child("WeeklyDribbleButtonPractice",true,false)!=null,"only free practice remains after reward")
	for path in [Career.save_path,Profile.save_path]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PRACTICE_DRIBBLE_017 ",checks-failures,"/",checks)
	quit(1 if failures else 0)

func play_course(drill:Node,test_touch:bool)->void:
	# Actual multitouch ownership on analog and skill, independent release.
	if test_touch:
		await driver.wait_ready(drill)
		await driver.click(drill.pass_button)
		var move_center:Vector2=drill.analog.get_global_rect().get_center()
		var skill_center:Vector2=drill.skill_button.get_global_rect().get_center()
		check(root.get_visible_rect().has_point(move_center) and root.get_visible_rect().has_point(skill_center) and not drill.analog.get_global_rect().intersects(drill.skill_button.get_global_rect()),"movement and skill safely separated")
		driver.move(drill,11,Vector2(-0.65,-0.65),true)
		driver.touch(12,skill_center,true)
		check(drill.movement_id==11 and not drill.skill_move.is_empty(),"two simultaneous touch IDs reach analog and skill")
		driver.touch(12,skill_center,false)
		check(drill.movement_id==11,"releasing skill does not release analog")
		driver.move(drill,11,Vector2.LEFT,false)
		check(drill.movement_vector.x< -0.85 and absf(drill.movement_vector.y)<0.05,"real analog drag changes continuous direction")
		driver.touch(11,Vector2.ZERO,false)
		check(drill.movement_id<0 and drill.movement_vector==Vector2.ZERO,"movement finger released")
		# Complete this first station through real analog input; never send
		# a second start command. It is allowed to miss after this test.
		for i in range(560):
			if drill.attempts>0: break
			await physics_frame
		check(drill.attempts==1 and drill.hits==0,"idle interaction test yields genuine timed miss")
	for station in range(1 if test_touch else 0,6):
		var prior_contacts:int=drill.total_skill_contacts
		var prior_gates:int=drill.total_passed_gates
		var result:Dictionary=await driver.movement(drill,station!=5 or test_touch)
		check(result.attempt,"actual bounded station "+str(station+1))
		if station!=5 or test_touch:
			check(result.detail.success and drill.total_skill_contacts>prior_contacts,"real skill contact measured "+str(station+1))
			check(drill.total_passed_gates-prior_gates==2,"two physical slalom gates "+str(station+1))
			check(result.ball_travel>5.0 and result.player_travel>4.0,"ball and athlete physically reached second gate "+str(station+1))
		else: check(not result.detail.success and result.detail.cone_contact,"genuine cone collision failure")
		print("PRACTICE_STATION ",station+1," hits=",drill.hits," detail=",result.detail)
