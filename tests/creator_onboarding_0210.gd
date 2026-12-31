extends SceneTree
## Actual creator scene + native touch/mouse events. Only isolated user://
## fixtures are used. Render-proof captures production UI pixels in CI.
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Creator=preload("res://scripts/creator.gd")
const P1:="user://creator_onboarding_other_profile.json"
const C1:="user://creator_onboarding_other_career.json"
const P2:="user://creator_onboarding_new_profile.json"
const C2:="user://creator_onboarding_new_career.json"
var checks:=0
var failures:=0
var c
var render_proof:=false
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CREATOR_ONBOARDING_0210 ",label)
	else:
		failures+=1
		push_error("CREATOR_ONBOARDING_0210 "+label)
func frames(count:int)->void:
	for i in count: await process_frame
func touch(button:Control,index:int,down:bool)->void:
	var event:=InputEventScreenTouch.new()
	event.index=index
	event.pressed=down
	event.position=button.get_global_rect().get_center()
	root.push_input(event,true)
func mouse(button:Control,down:bool,emulated:bool=false)->void:
	var event:=InputEventMouseButton.new()
	event.position=button.get_global_rect().get_center()
	event.global_position=event.position
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	event.device=InputEvent.DEVICE_ID_EMULATION if emulated else 0
	root.push_input(event,true)
func tap(button:Control,index:int=0)->void:
	touch(button,index,true)
	await process_frame
	touch(button,index,false)
	await process_frame
func key_hold(down:bool,echo:bool=false)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_SPACE
	event.pressed=down
	event.echo=echo
	root.push_input(event,true)
func wait_guard()->void:
	for i in 90:
		if c.quiet_remaining<=0.0 and not c.start.disabled: return
		await process_frame
func wait_ready_touch()->bool:
	for i in 150:
		if c.ready_touch(): return true
		await process_frame
	return false
func wait_ball_target()->bool:
	for i in 240:
		if c.playing and c.flight<=0.0 and absf(c.cursor.position.x-c.gate.position.x)<0.22: return true
		await process_frame
	return false
func wait_slalom_target()->bool:
	for i in 160:
		if c.playing and c.attempt_gap<=0.0 and absf(c.slalom_x-c.gate.position.x)<0.55: return true
		await process_frame
	return false
func capture(name:String)->void:
	if not render_proof: return
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var extent:=root.size
	var valid:=image!=null and not image.is_empty() and image.get_size()==extent
	if valid:
		var low:=1.0
		var high:=0.0
		for x in range(8,image.get_width(),24):
			for y in range(8,image.get_height(),24):
				var luma:=image.get_pixel(x,y).get_luminance()
				low=minf(low,luma)
				high=maxf(high,luma)
		valid=high-low>0.20
	var folder:="user://visual_creator_onboarding/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	check(valid and image.save_png(folder+name+".png")==OK,"actual nonblank Mobile Vulkan screen "+name)
	print("CREATOR_ONBOARDING_VULKAN ",name," ",extent," driver=",RenderingServer.get_current_rendering_driver_name())
func open_creator(extent:Vector2i)->void:
	root.size=extent
	Profile.current={}
	Career.current={}
	Career.session={}
	c=load("res://creator.tscn").instantiate()
	root.add_child(c)
	current_scene=c
	await frames(12)
func check_layout(extent:Vector2i,training:bool)->void:
	var field:=c.find_child("CreatorLivePreview",true,false) as Control
	var rect:=Rect2(Vector2.ZERO,Vector2(extent))
	var controls:Array[Control]=[c.start,c.back_button,field]
	if training: controls.append_array([c.skip_button,c.retry_button,c.test_panel,c.test_status,c.timing_gauge])
	var fits:=true
	for control in controls:
		fits=fits and rect.encloses(control.get_global_rect()) and control.is_visible_in_tree()
	check(fits and c.start.size.y>=52.0,"all live preview and action controls fit "+str(extent)+(" training" if training else " draft"))
	if training:
		check(not c.test_panel.get_global_rect().intersects(field.get_global_rect()) and c.test_panel.get_global_rect().encloses(c.test_status.get_global_rect()) and c.test_panel.get_global_rect().encloses(c.timing_gauge.get_global_rect()),"guide and timing feedback visibly separate "+str(extent))
func fill_profile()->void:
	# Real existing template button is in the scrollable draft.
	var template:=c.find_child("CreatorTemplate_arda",true,false) as Button
	await tap(template)
	if c.data.first.is_empty():
		c.fields.first.text="Berat"
		c.fields.first.text_changed.emit("Berat")
		c.fields.last.text="Deniz"
		c.fields.last.text_changed.emit("Deniz")
func skip_dialog(confirm:bool)->void:
	await wait_guard()
	await tap(c.skip_button)
	await frames(3)
	var dialog:=c.find_child("CreatorSkipConfirmation",true,false) as ConfirmationDialog
	check(dialog!=null and dialog.dialog_text.contains("orta başlangıç"),"skip is a separate explicit neutral-score confirmation")
	if dialog==null: return
	if confirm: dialog.confirmed.emit()
	else: dialog.canceled.emit()
	await frames(3)
func quick_reset_and_skip()->void:
	await open_creator(Vector2i(1280,720))
	check_layout(Vector2i(1280,720),false)
	await fill_profile()
	var original:Dictionary=c.data.duplicate(true)
	await tap(c.start)
	await frames(3)
	check(c.trial_started and c.playing and c.drill==0,"explicit new tryout starts only first test")
	check_layout(Vector2i(1280,720),true)
	await tap(c.back_button)
	await frames(3)
	var dialog:=c.find_child("CreatorResetConfirmation",true,false) as ConfirmationDialog
	check(dialog!=null,"back during test asks before resetting draft")
	if dialog: dialog.canceled.emit()
	await wait_guard()
	check(c.trial_started and c.drill==0,"cancel back retains actual tryout")
	await tap(c.back_button)
	await frames(3)
	dialog=c.find_child("CreatorResetConfirmation",true,false)
	if dialog: dialog.confirmed.emit()
	await frames(4)
	check(not c.trial_started and not c.playing and c.draft_scroll.visible and c.data==original and not FileAccess.file_exists(P2),"confirmed back restores draft only, no profile written")
	await tap(c.start)
	await frames(2)
	await skip_dialog(false)
	await wait_guard()
	check(c.drill==0 and c.playing and c.result_rows.is_empty(),"cancel skip does not advance exercise or score")
	for stage in range(5):
		check(c.drill==stage,"skip starts from the expected actual current stage "+str(stage))
		await skip_dialog(true)
		await wait_guard()
	check(c.drill==5 and not c.playing and c.result_rows.size()==5 and c.hits==5 and c.accuracy==[3,3] and c.sprint_taps==40 and c.slalom_hits==4,"five skipped exercises yield explicit middle-equivalent scores, not maxima")
	var flagged:=true
	for row in c.result_rows.values(): flagged=flagged and row.skipped
	check(flagged and c.data.dribble==51 and c.data.pass==57 and c.data.shot==54 and c.data.stamina==53,"neutral skip scores bounded and disclosed, no free high stat")
	check(not FileAccess.file_exists(P2),"even all-skipped tryouts require explicit final save")
	c.queue_free()
	await process_frame
	current_scene=null

func actual_full_run()->void:
	await open_creator(Vector2i(1280,576))
	check_layout(Vector2i(1280,576),false)
	await fill_profile()
	check(not c.data.first.is_empty() and not c.data.last.is_empty(),"actual selectable draft has names")
	# Actual drag out and canceled touch do not become a start on release.
	touch(c.start,0,true)
	var drag:=InputEventScreenDrag.new()
	drag.index=0
	drag.position=c.start.get_global_rect().get_center()+Vector2(-65,0)
	drag.relative=Vector2(-65,0)
	root.push_input(drag,true)
	touch(c.start,0,false)
	await process_frame
	check(not c.trial_started,"dragging a ready press cannot start the exercise on return")
	touch(c.start,0,true)
	var cancel:=InputEventScreenTouch.new()
	cancel.index=0
	cancel.pressed=false
	cancel.canceled=true
	cancel.position=c.start.get_global_rect().get_center()
	root.push_input(cancel,true)
	await process_frame
	check(not c.trial_started,"canceled touch cannot start the exercise")
	touch(c.start,0,true)
	await frames(22)
	check(not c.trial_started and not c.playing,"holding ready button never starts before complete release")
	touch(c.start,0,false)
	await frames(3)
	check(c.trial_started and c.playing and c.drill==0 and c.test_help.text.contains("yeşil"),"explicit release activates understandable juggling instructions")
	check_layout(Vector2i(1280,576),true)
	check(c.ball.position.z>0.0 and c.practice_marker.visible and c.timing_gauge.high>c.timing_gauge.low,"juggling actual ball in front with visible green target zone")
	await capture("01_juggling_instruction")
	check(await wait_ready_touch(),"actual falling ball reaches contact timing window")
	await capture("02_juggling_active")
	# Capture may advance a tiny number of frames; wait until a live window.
	check(await wait_ready_touch(),"timed test window still available")
	var before_hits:int=c.hits
	touch(c.start,0,true)
	await process_frame
	mouse(c.start,true,true)
	mouse(c.start,false,true)
	touch(c.start,1,true)
	await frames(12)
	check(c.hits==before_hits+1,"one touch counts once despite synthetic mouse and second held finger")
	await frames(20)
	touch(c.start,1,false)
	touch(c.start,0,false)
	await frames(2)
	var tries:=0
	while c.drill==0 and tries<15:
		tries+=1
		var attempt:int=c.attempts
		if attempt%2==0 and not c.juggle_scored:
			if await wait_ready_touch() and c.attempts==attempt: await tap(c.start)
		for i in 140:
			if c.attempts!=attempt or c.drill!=0: break
			await process_frame
		await frames(4)
	print("JUGGLE_MEASURE attempts=",c.attempts," hits=",c.hits," drill=",c.drill," tries=",tries)
	check(c.drill==1 and not c.playing and c.hits>=4 and c.hits<=7 and c.attempts==10,"actual mixed humanlike juggling taps/misses score ten trials and stop at pass ready")
	check(c.data.dribble==42+c.hits*2,"original measured juggling stat formula retained")
	# Fast repeated touches continue on the new ready button. They cannot
	# start until a genuine quiet interval has elapsed.
	for i in 9:
		await tap(c.start,i%2)
		await frames(2)
	check(c.drill==1 and not c.playing and c.quiet_remaining>0.0 and c.turns==0,"rapid old taps cannot start next pass test")
	await wait_guard()
	await tap(c.start)
	check(c.playing and c.drill==1,"explicit new tap after quiet starts real pas test")
	for n in 5:
		check(await wait_ball_target(),"rolling pass aim marker reaches visible target "+str(n+1))
		await tap(c.start)
		for i in 90:
			if c.drill!=1 or c.turns>n: break
			await process_frame
	check(c.drill==2 and not c.playing and c.accuracy[0]>=4 and c.turns==0,"five real timed passes then explicit independent shot ready")
	await wait_guard()
	await tap(c.start)
	for n in 5:
		check(await wait_ball_target(),"shot aim marker reaches visible target "+str(n+1))
		await tap(c.start)
		for i in 65:
			if c.drill!=2 or c.turns>n: break
			await process_frame
	check(c.drill==3 and not c.playing and c.accuracy[1]>=4 and c.sprint_time==0.0,"real shot test stops before separate sprint")
	check(c.data.pass==42+roundi(c.hits*0.5)+c.accuracy[0]*4 and c.data.shot==42+c.accuracy[1]*4,"old independent pass/shot measured formulas preserved")
	await wait_guard()
	await tap(c.start)
	var old_taps:int=c.sprint_taps
	touch(c.start,0,true)
	await frames(22)
	touch(c.start,1,true)
	await frames(6)
	touch(c.start,1,false)
	touch(c.start,0,false)
	await frames(2)
	check(c.sprint_taps==old_taps+1,"sprint held and second touch count only one actual step")
	key_hold(true,false)
	await frames(4)
	key_hold(true,true)
	await frames(4)
	key_hold(false,false)
	await frames(2)
	check(c.sprint_taps==old_taps+2,"keyboard repeat ignored, one real step")
	while c.sprint_time<7.6 and c.drill==3:
		await tap(c.start)
		await frames(8)
	check(c.sprint_time>=7.6 and c.drill==3,"sprint genuine timed repeated taps")
	touch(c.start,0,true)
	await frames(50)
	check(c.drill==4 and not c.playing and c.slalom_index==0 and c.slalom_elapsed==0.0 and c.start.disabled,"sprint expires while finger held; agility remains untouched ready")
	touch(c.start,0,false)
	for i in 9:
		await tap(c.start,i%2)
		await frames(2)
	check(c.drill==4 and not c.playing and c.slalom_index==0 and c.sprint_taps>20 and c.quiet_remaining>0.0,"post-sprint tap spam cannot consume agility")
	await wait_guard()
	await capture("03_agility_ready")
	check(c.start.text=="Çeviklik testine başla","agility requires its own readable start")
	await tap(c.start)
	check(await wait_slalom_target(),"actual visible slalom alignment reaches green timing")
	await capture("04_agility_active")
	check(await wait_slalom_target(),"actual aligned slalom still active")
	await tap(c.start)
	check(c.slalom_index==1 and c.slalom_hits==1,"actual agile direction tap earns one measured hit")
	var old_pass:int=c.data.pass
	await tap(c.retry_button)
	await wait_guard()
	check(c.drill==4 and not c.playing and c.slalom_index==0 and c.slalom_hits==0 and c.data.pass==old_pass,"retry resets only current agility; previous pass retained")
	await tap(c.start)
	for n in 8:
		if n in [2,6]:
			for i in 100:
				if c.attempt_gap<=0.0 and absf(c.slalom_x-c.gate.position.x)>1.0: break
				await process_frame
		else: check(await wait_slalom_target(),"visible alternating agility target "+str(n+1))
		await tap(c.start)
		await frames(2)
	check(c.drill==5 and not c.playing and c.slalom_hits==6 and c.slalom_index==8 and c.data.dribble==38+c.hits+12,"eight actual agility attempts distinguish six hits/two misses")
	check(not FileAccess.file_exists(P2),"no profile saved merely from final timing tap")
	for i in 8:
		await tap(c.start)
		await frames(2)
	check(not FileAccess.file_exists(P2) and c.drill==5 and c.quiet_remaining>0.0,"held/repeat taps cannot auto-save after last drill")
	await wait_guard()
	var expected:=Profile.clean(c.data)
	# A changed slot path must not permit writing to another profile/career.
	Career.save_path=C1
	await tap(c.start)
	check(not FileAccess.file_exists(P2) and c.info.text.contains("yuvası"),"changed career slot refuses final save")
	Career.save_path=C2
	await tap(c.start)
	check(Profile.load_saved(P2)==expected and Profile.current==expected,"explicit final save writes actual selected draft and measured stats")
	for i in 450:
		if current_scene!=null and current_scene.scene_file_path=="res://career.tscn" and get_first_node_in_group("scene_loading_overlay")==null: break
		await process_frame
		OS.delay_msec(2)
	check(current_scene!=null and current_scene.scene_file_path=="res://career.tscn","actual career scene opened after save")
	if current_scene: current_scene.queue_free()
	await process_frame
	current_scene=null

func run()->void:
	render_proof="--render-proof" in OS.get_cmdline_user_args()
	if render_proof and RenderingServer.get_rendering_device()==null:
		push_error("CREATOR_ONBOARDING missing Mobile Vulkan rendering device")
		quit(1)
		return
	for path in [P1,C1,P2,C2]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var old:=Profile.defaults()
	old.first="Başka"
	old.last="Kariyer"
	old.speed=71
	check(Profile.save(old,P1) and Career.save(Career.fresh(),C1),"separate occupied career fixture")
	var p_sha:=FileAccess.get_sha256(P1)
	var c_sha:=FileAccess.get_sha256(C1)
	Profile.save_path=P2
	Career.save_path=C2
	await quick_reset_and_skip()
	await actual_full_run()
	check(FileAccess.get_sha256(P1)==p_sha and FileAccess.get_sha256(C1)==c_sha and Profile.save_path==P2 and Career.save_path==C2,"actual new career leaves another slot byte-for-byte unchanged")
	for path in [P1,C1,P2,C2]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("CREATOR_ONBOARDING_0210 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
