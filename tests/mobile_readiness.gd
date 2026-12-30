extends SceneTree
# Synthetic finger events through the production HUD input path. This is a
# readiness regression, not an Android device or touchscreen latency benchmark.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var failures:=0
var checks:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MOBILE ",label)
	else:
		failures+=1
		push_error("FAIL MOBILE "+label)
func finger(h:Control,id:int,pos:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=pressed
	h._input(e)
func drag(h:Control,id:int,pos:Vector2,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=pos
	e.relative=relative
	h._input(e)
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	check(ProjectSettings.get_setting("application/run/max_fps")==60,"60 FPS target")
	check(ProjectSettings.get_setting("rendering/renderer/rendering_method")=="mobile","Mobile Vulkan renderer selected")
	check(ProjectSettings.get_setting("display/window/size/viewport_width")==1280 and ProjectSettings.get_setting("display/window/size/viewport_height")==576,"20:9 reference layout")
	check(m.players.size()==22,"22 athletes spawned")
	m.restart=""
	m.ball.freeze=false
	for i in range(m.players.size()):
		var p=m.players[i]
		p.position=Vector3(-26 if i%2==0 else 26,0.02,20+float(i%5)*4)
		p.velocity=Vector3.ZERO
	m.user.position=Vector3(0,0.02,5)
	m.user.facing=Vector3.FORWARD
	m.user.velocity=Vector3.ZERO
	m.reset_ball(Vector3(0,0.12,4.4))
	m.carrier=m.user
	m.cooldown=0
	m.touch_delay=0
	var h=m.controls
	h.clear_input()
	var analog:Vector2=Vector2(h.size.x*0.16,h.size.y*0.80)
	var sprint:Vector2=h.btns["DEPAR"]*h.size
	finger(h,11,analog,true)
	drag(h,11,analog+Vector2(0,-72),Vector2(0,-72))
	finger(h,12,sprint,true)
	check(h.movement().y< -0.9 and h.sprint,"two independent touch indices reach analog and sprint")
	var start:Vector3=m.user.position
	var knee: int=m.user.athlete_skeleton.find_bone("shin.L")
	if knee<0: knee=m.user.joint_bones[1]
	var pose:Quaternion=m.user.athlete_skeleton.get_bone_pose_rotation(knee)
	var changed:=false
	var response_ticks:=-1
	var ai_max:=0
	var start_us:=Time.get_ticks_usec()
	for i in range(120):
		await physics_frame
		if response_ticks<0 and m.user.position.distance_to(start)>0.02: response_ticks=i+1
		var current:Quaternion=m.user.athlete_skeleton.get_bone_pose_rotation(knee)
		if pose.angle_to(current)>0.08: changed=true
		ai_max=maxi(ai_max,m.ai_active_count)
	var elapsed:float=(Time.get_ticks_usec()-start_us)/1000000.0
	var distance:float=m.user.position.distance_to(start)
	check(response_ticks>0 and response_ticks<=8,"movement begins within eight simulation ticks")
	check(distance>2.0 and m.user.stamina<1.0,"live sprint moves athlete and consumes stamina")
	check(changed,"imported weighted skeleton knee changes during live running")
	check(ai_max>=20 and m.camera.position.is_finite() and m.ball.position.is_finite(),"full live match remains valid with active AI")
	finger(h,11,analog,false)
	finger(h,12,sprint,false)
	check(h.movement()==Vector2.ZERO and not h.sprint,"release clears both touches")
	h.toggle_telemetry()
	for i in range(15): h.record_frame(1.0/60.0)
	check(h.telemetry_lines()[0].contains("FPS"),"real device diagnostic overlay available")
	print("MOBILE_READINESS ",JSON.stringify({"checks":checks,"passed":checks-failures,"physical_phone":false,"renderer":RenderingServer.get_video_adapter_name(),"simulation_ticks":120,"wall_s":elapsed,"response_sim_ticks":response_ticks,"distance_m":distance,"ai_max":ai_max,"bone_rotation_changed":changed}))
	m.queue_free()
	await process_frame
	quit(failures)
