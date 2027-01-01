extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Driver=preload("res://tests/weekly_230_driver.gd")
var driver:RefCounted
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
	driver=Driver.new(self)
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
	# Separately aim a real physical ball at the moving keeper. The
	# current goal-scoring tests miss outside goal, so this verifies the
	# actual defended segment and reward-free practice/cancel protection.
	var no_reward_hash:=FileAccess.get_sha256(Career.save_path)
	var guarded=await open_mode("WeeklyShotButtonPractice")
	if guarded==null: quit(1); return
	var p:Vector2=guarded.pass_button.get_global_rect().get_center()
	driver.touch(23,p,true)
	for i in range(20): await physics_frame
	driver.drag(23,p-Vector2(350,0))
	driver.touch(23,p-Vector2(350,0),false)
	check(not guarded.charging and not guarded.flying and guarded.attempts==0 and guarded.ball.freeze,"drag-away cancels physical shot, no score or impulse")
	var saved_shot:Dictionary=await driver.delivery(guarded,false,true)
	check(saved_shot.attempt and saved_shot.launched and not saved_shot.detail.success and guarded.total_saves==1,"moving keeper physically deflects on defended plane")
	check(not Vector3(saved_shot.detail.plane).is_finite(),"keeper intercepted before the goal line")
	var parry_start:Vector3=guarded.ball.position
	for i in range(8): await physics_frame
	check(guarded.ball.position.z>parry_start.z+0.08,"actual ball travels back away from goal after keeper deflection")
	await click(guarded.quit_button)
	check(await wait_scene("res://career.tscn") and FileAccess.get_sha256(Career.save_path)==no_reward_hash,"guarded practice cancel preserves reward")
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
	print("WEEKLY_230_LIVE %d/%d shot_plane_samples=%s" % [checks-failures,checks,str(shots)])
	quit(failures)

func play_delivery(drill:Node)->void:
	for i in range(6):
		var result:Dictionary=await driver.delivery(drill,i!=1)
		print("WEEKLY_DELIVERY ",drill.mode," ",i+1," ",result)
		check(result.attempt and result.launched,"real charge release launches and resolves "+drill.mode)
		check(result.aim_error<0.16,"real field tap maps to intended world direction")
		check(result.charge>0.80 and result.independent,"actual hold charge and independent field-aim finger")
		check(result.opponent_motion>0.65,"real receiver/keeper physically moved during charge")
		check(result.detail.success==(i!=1),"actual moving opponent delivery success/miss "+drill.mode)
		if i!=1 and drill.mode=="pass":
			check(float(result.detail.contact_error)<=drill.PASS_REACH,"physical moving receiver contact")
		if i!=1 and drill.mode=="shot":
			check(Vector3(result.detail.plane).is_finite(),"actual goal plane crossing")
			shots.append(Vector3(result.detail.plane).y)
	if drill.mode=="pass": check(drill.total_received==5,"five actual moving receiver contacts")

func play_movement(drill:Node,mode:String)->void:
	for i in range(6):
		var result:Dictionary=await driver.movement(drill,i!=1)
		print("WEEKLY_MOVEMENT ",drill.mode," ",i+1," ",result)
		check(result.attempt,"physical analog station "+mode)
		check(result.detail.success==(i!=1),"actual movement success/miss "+mode)
		if i!=1 and mode=="sprint":
			check(float(result.detail.first_speed)>=drill.SPRINT_MIN_SPEED*drill.player.skill("speed") and float(result.detail.cut_speed)<=5.1*drill.player.skill("speed"),"actual acceleration and cut deceleration")
		if i!=1 and mode=="dribble":
			check(result.detail.gates==2 and result.detail.skill_contacts>0 and not result.detail.cone_contact,"actual two slalom gates, one genuine skill contact")
			check(result.ball_travel>5.0 and result.player_travel>4.0,"real ball and athlete travel across both gates")
	if mode=="sprint": check(drill.total_cuts==5,"five genuine directional changes")
	if mode=="dribble": check(drill.total_passed_gates>=10 and drill.total_skill_contacts>=5,"actual multi-gate and skill totals")
