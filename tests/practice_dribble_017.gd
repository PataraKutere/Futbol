extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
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
	check(drill.cone is StaticBody3D and drill.cone.get_child(0) is CollisionShape3D and drill.ball is RigidBody3D,"real obstacle and rigid body ball")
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
		var forward:Button=drill.find_child("Move1",true,false)
		forward.button_down.emit()
		for i in range(90): await physics_frame
		forward.button_up.emit()
		check(drill.station_contact,"real cone collision detected from direct path")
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
	var dirs:=[Vector2(-1,-1),Vector2(0,-1),Vector2(1,-1),Vector2(-1,0),Vector2.ZERO,Vector2(1,0),Vector2(-1,1),Vector2(0,1),Vector2(1,1)]
	var held:=-1
	# All scoring is driven from the UI. First five stations attempt the
	# real technique, last intentionally skips skill, making a genuine miss.
	for station in range(6):
		for tick in range(160):
			if not drill.pass_button.disabled: break
			await physics_frame
		drill.pass_button.pressed.emit()
		if station==0 and test_touch:
			# Prove actual independent touch IDs via the scene's input pipeline.
			await process_frame
			var move:Button=drill.find_child("Move0",true,false)
			var p:Vector2=move.get_global_rect().get_center()
			var q:Vector2=drill.skill_button.get_global_rect().get_center()
			var viewport:=root.get_visible_rect()
			check(viewport.has_point(p) and viewport.has_point(q) and not move.get_global_rect().intersects(drill.skill_button.get_global_rect()),"movement and skill safely separated on screen")
			touch(11,p,true)
			touch(12,q,true)
			check(drill.touch_move_ids.has(11) and not drill.skill_move.is_empty(),"two simultaneous touch IDs reach move and skill")
			touch(12,q,false)
			check(drill.touch_move_ids.has(11),"releasing skill does not release movement")
			var drag:=InputEventScreenDrag.new()
			drag.index=11
			drag.position=drill.find_child("Move3",true,false).get_global_rect().get_center()
			root.push_input(drag,true)
			check(drill.touch_move_ids.get(11)==Vector2(-1,0),"real touch drag changes movement direction")
			touch(11,drag.position,false)
			check(not drill.touch_move_ids.has(11),"movement finger released")
		var prior_contact:int=drill.total_skill_contacts
		var baseline_ball:Vector3=drill.ball.position
		var prior_attempt:int=drill.attempts
		for i in range(510):
			if drill.attempts>prior_attempt or drill.finished: break
			var ball:Vector3=drill.ball.position
			var target:Vector3=drill.gate.position
			var offset:=Vector2(target.x-ball.x,target.z-0.40-ball.z)
			# Go around the actual cone, not through it. Start diagonally,
			# then track the ball's physical deviation toward the gate.
			if ball.z>-0.65 and absf(ball.x)<1.15:
				offset=Vector2(signf(target.x),-0.4)
			var index:=-1
			var best:=-2.0
			for j in range(dirs.size()):
				if j==4: continue
				var alignment:float=dirs[j].normalized().dot(offset.normalized())
				if alignment>best:
					best=alignment
					index=j
			if index!=held:
				if held>=0: drill.find_child("Move%d"%held,true,false).button_up.emit()
				held=index
				drill.find_child("Move%d"%held,true,false).button_down.emit()
			if station<5 and drill.skill_contacts==0 and not drill.skill_button.disabled and drill.skill_move.is_empty():
				drill.skill_button.pressed.emit()
			await physics_frame
		if held>=0: drill.find_child("Move%d"%held,true,false).button_up.emit(); held=-1
		check(drill.attempts==station+1,"actual bounded station "+str(station+1))
		if station<5:
			check(drill.total_skill_contacts>prior_contact,"real skill contact measured "+str(station+1))
		check(baseline_ball.distance_to(drill.ball.position)>1.0,"ball actually travelled "+str(station+1))
		print("PRACTICE_STATION ",station+1," hits=",drill.hits," contacts=",drill.skill_contacts," reason=",drill.feedback.text," ball=",drill.ball.position," player=",drill.player.position)
