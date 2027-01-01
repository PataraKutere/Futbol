extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
var checks:=0
var failures:=0
var render_proof:=false
var shots:Array[float]=[]
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("WEEKLY_220 "+label)
func wait_scene(path:String)->bool:
	var deadline:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		if current_scene!=null and current_scene.scene_file_path==path and get_first_node_in_group("scene_loading_overlay")==null: return true
		await process_frame
	return false
func mouse(point:Vector2,pressed:bool)->void:
	var ev:=InputEventMouseButton.new()
	ev.position=point
	ev.global_position=point
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=pressed
	root.push_input(ev,true)
func click(c:Control)->void:
	var p:=c.get_global_rect().get_center()
	mouse(p,true)
	await process_frame
	mouse(p,false)
	await process_frame
func set_slider(s:HSlider,value:float)->void:
	var rect:=s.get_global_rect()
	var icon:=s.get_theme_icon("grabber")
	var half:=float(icon.get_width())*0.5 if icon!=null else 0.0
	var x:=rect.position.x+half+clampf(inverse_lerp(s.min_value,s.max_value,value),0,1)*(rect.size.x-2*half)
	mouse(Vector2(x,rect.get_center().y),true)
	await process_frame
	mouse(Vector2(x,rect.get_center().y),false)
	await process_frame
	check(absf(s.value-value)<=maxf(s.step*2.0,(s.max_value-s.min_value)*0.02),"actual pointer slider %s %.2f != %.2f" % [s.name,s.value,value])
func touch(index:int,point:Vector2,pressed:bool)->void:
	var ev:=InputEventScreenTouch.new()
	ev.index=index
	ev.position=point
	ev.pressed=pressed
	root.push_input(ev,true)
func touch_drag(index:int,point:Vector2)->void:
	var ev:=InputEventScreenDrag.new()
	ev.index=index
	ev.position=point
	root.push_input(ev,true)
func open_mode(id:String)->Node:
	var menu=current_scene
	var button:=menu.find_child(id,true,false) as Button
	check(button!=null and not button.disabled,"actual career training choice "+id)
	if button==null: return null
	if is_instance_valid(menu.scroll): menu.scroll.ensure_control_visible(button)
	for i in 5: await process_frame
	var rect:=root.get_visible_rect()
	check(rect.has_point(button.get_global_rect().get_center()),"entry accessible by actual pointer "+id)
	await click(button)
	if not await wait_scene("res://training.tscn"):
		check(false,"actual career pointer transition "+id)
		return null
	return current_scene
func wait_ready(drill:Node)->void:
	for i in range(150):
		if not drill.pass_button.disabled: return
		await physics_frame
func wait_attempt(drill:Node,n:int)->void:
	for i in range(650):
		if drill.attempts>=n: break
		await physics_frame
	check(drill.attempts==n,"one physical attempt "+str(n))
func capture(id:String)->void:
	if not render_proof: return
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var folder:="user://weekly_training_220/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	check(image!=null and not image.is_empty() and image.save_png(folder+id+".png")==OK,"actual Vulkan weekly "+id)
func run()->void:
	render_proof="--render-proof" in OS.get_cmdline_user_args()
	root.size=Vector2i(1280,576)
	Career.save_path="user://weekly_220_career.json"
	Profile.save_path="user://weekly_220_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Akademi"
	Profile.save(Profile.current,Profile.save_path)
	var state:=Career.fresh()
	state.stage="professional"
	state.club="anadolu"
	state.league=League.fresh(state.club)
	state.contract={"club":state.club,"salary":45000,"seasons":1}
	state.wallet=42000
	state.xp=25
	Career.save(state,Career.save_path)
	Career.current=Career.load_saved(Career.save_path)
	var profile_before:=FileAccess.get_sha256(Profile.save_path)
	change_scene_to_file("res://career.tscn")
	check(await wait_scene("res://career.tscn"),"actual weekly entry")
	for mode in ["pass","shot","sprint","dribble"]:
		var id:String={"pass":"WeeklyDrillButton","shot":"WeeklyShotButton","sprint":"WeeklySprintButton","dribble":"WeeklyDribbleButton"}[mode]
		var xp_before:int=Career.current.xp
		var level_before:int=Career.current.level
		var skill_before:int=Career.current.skill_points
		var start_hash:=FileAccess.get_sha256(Career.save_path)
		var drill=await open_mode(id)
		if drill==null:
			quit(1)
			return
		check(drill.mode==mode and not drill.practice and FileAccess.get_sha256(Career.save_path)==start_hash,"correct real reward mode, opening pays nothing "+mode)
		check(drill.training_panel.get_global_rect().encloses(drill.pass_button.get_global_rect()),"fixed visible action footer "+mode)
		await capture(mode+"_ready")
		if mode in ["pass","shot"]:
			await play_delivery(drill)
		else:
			await play_movement(drill,mode)
		check(drill.finished and drill.saved and drill.hits==5,"five physical successes and one natural miss "+mode)
		var award:int=drill.hits*Career.WEEKLY_DRILL_XP_PER_HIT
		var expected_xp:=xp_before+award
		var expected_level:=level_before
		var expected_skill:=skill_before
		while expected_xp>=Career.xp_goal(expected_level):
			expected_xp-=Career.xp_goal(expected_level)
			expected_level+=1
			expected_skill+=2
		check(Career.current.xp==expected_xp and Career.current.level==expected_level and Career.current.skill_points==expected_skill and Career.current.weekly_training_last.mode==mode and Career.current.weekly_training_last.xp==award,"exact physically earned reward "+mode)
		check(not Career.complete_weekly_drill(drill.ticket,6,6),"duplicate ticket rejected "+mode)
		check(Career.current.wallet==42000 and FileAccess.get_sha256(Profile.save_path)==profile_before,"wallet and profile preserved "+mode)
		var after:=FileAccess.get_sha256(Career.save_path)
		await capture(mode+"_result")
		await click(drill.quit_button)
		check(await wait_scene("res://career.tscn") and FileAccess.get_sha256(Career.save_path)==after,"actual return preserves reward "+mode)
		Career.current.league=League.advance(Career.current.league,Career.current.club,[1,0])
		Career.persist(Career.current)
		change_scene_to_file("res://career.tscn")
		check(await wait_scene("res://career.tscn"),"next league week opens "+mode)
	# Timeout remains a genuine inactivity outcome, separate from all
	# rewarded drills, and never rewrites the save.
	var drill=await open_mode("WeeklyDrillButton")
	if drill==null:
		quit(1)
		return
	var before_timeout:=FileAccess.get_sha256(Career.save_path)
	for i in range(3650):
		if drill.finished: break
		await physics_frame
	check(drill.timed_out and drill.attempts==0 and Career.weekly_drill_ticket.is_empty() and FileAccess.get_sha256(Career.save_path)==before_timeout,"real 60s timeout, no marks or reward")
	await click(drill.quit_button)
	check(await wait_scene("res://career.tscn"),"timeout return")
	print("WEEKLY_220_LIVE %d/%d shot_prediction_lateral_height_errors=%s" % [checks-failures,checks,str(shots)])
	quit(failures)

func play_delivery(drill:Node)->void:
	for i in range(6):
		await wait_ready(drill)
		var target:Vector3=drill.gate.position
		await set_slider(drill.aim,rad_to_deg(atan2(target.x,-target.z)) if i!=1 else -35.0)
		await set_slider(drill.power,0.8 if drill.mode=="shot" else 0.95)
		if drill.mode=="shot":
			await set_slider(drill.loft,5.5 if target.y>1.0 else 3.5)
		check(drill.preview_crossing.is_finite() and drill.trajectory_guide.visible and drill.target_pointer.visible,"live aim guide to actual plane")
		var predicted:Vector3=drill.preview_crossing
		if i==0: await capture(drill.mode+"_aim")
		await click(drill.pass_button)
		check(drill.flying or drill.attempts==i+1,"real pointer launches physical ball")
		await wait_attempt(drill,i+1)
		if drill.mode=="shot" and i!=1 and drill.flight_crossing.is_finite():
			var err:=Vector2(predicted.x-drill.flight_crossing.x,predicted.y-drill.flight_crossing.y).length()
			shots.append(err)
			check(err<0.42,"estimated shot guide within 42 cm of real plane")
		check(drill.hits==i+1-(1 if i>=1 else 0),"actual trajectory success/miss "+drill.mode+" "+str(i+1))

func play_movement(drill:Node,mode:String)->void:
	var dirs:=[Vector2(-1,-1),Vector2(0,-1),Vector2(1,-1),Vector2(-1,0),Vector2.ZERO,Vector2(1,0),Vector2(-1,1),Vector2(0,1),Vector2(1,1)]
	var held:=-1
	var sprint_now:=false
	if mode=="sprint":
		await click(drill.pass_button)
		await wait_attempt(drill,1)
	for station in range(0 if mode=="dribble" else 1,6):
		if mode=="dribble":
			await wait_ready(drill)
			await click(drill.pass_button)
			check(drill.started,"actual station starts with new click")
		var prior:int=drill.attempts
		for tick in range(540):
			if drill.attempts>prior or drill.finished: break
			var target:Vector3=drill.gate.position
			var offset:=Vector2(target.x-drill.player.position.x,target.z-drill.player.position.z)
			var sprint:bool=mode=="sprint" and drill.attempts%2==0
			if mode=="dribble":
				var ball:Vector3=drill.ball.position
				offset=Vector2(target.x-ball.x,target.z-0.4-ball.z)
				if ball.z>-0.65 and absf(ball.x)<1.15: offset=Vector2(signf(target.x),-0.4)
			var chosen:=-1
			if mode=="dribble" or sprint or offset.length()>0.80:
				var best:=-2.0
				for j in range(dirs.size()):
					if j==4: continue
					var alignment:float=dirs[j].normalized().dot(offset.normalized())
					if alignment>best: best=alignment; chosen=j
			if chosen!=held:
				if chosen>=0:
					var p:Vector2=drill.find_child("Move%d"%chosen,true,false).get_global_rect().get_center()
					if held>=0: touch_drag(17,p)
					else: touch(17,p,true)
				elif held>=0: touch(17,Vector2.ZERO,false)
				held=chosen
			if sprint!=sprint_now:
				var p:Vector2=drill.sprint_button.get_global_rect().get_center()
				touch(19,p,true)
				touch(19,p,false)
				check(drill.sprinting==sprint,"sprint toggles once during held movement")
				sprint_now=sprint
			if mode=="dribble" and station<5 and drill.skill_contacts==0 and not drill.skill_button.disabled and drill.skill_move.is_empty():
				var p:Vector2=drill.skill_button.get_global_rect().get_center()
				touch(19,p,true)
				touch(19,p,false)
				check(drill.touch_move_ids.has(17),"skill release preserves movement finger")
			if tick==30 and station==1: await capture(mode+"_active")
			await physics_frame
		if held>=0:
			touch(17,Vector2.ZERO,false)
			held=-1
		check(drill.attempts==prior+1,"physical circle/gate scored "+mode+" "+str(station+1))
