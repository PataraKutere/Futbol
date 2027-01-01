extends SceneTree
const Pref=preload("res://scripts/control_preferences.gd")
const Probe=preload("res://scripts/device_match_probe.gd")
const Adaptive=preload("res://scripts/adaptive_graphics.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Fixture="user://device_adaptive_0200.cfg"
var checks:=0
var failures:=0
class PhysicsCounter extends Node:
	var count:=0
	var elapsed:=0.0
	func _physics_process(dt:float)->void:
		count+=1
		elapsed+=dt

func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS DEVICE_ADAPTIVE ",label)
	else:
		failures+=1
		push_error("FAIL DEVICE_ADAPTIVE "+label)

func run()->void:
	var unchanged_ticks:=Engine.physics_ticks_per_second
	var unchanged_time:=Engine.time_scale
	var original_fps:=Engine.max_fps
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Fixture))
	check(not Pref.get_adaptive_graphics(Fixture),"old/missing preference does not opt user into adaptive quality")
	Pref.set_msaa_2x(true,Fixture)
	Pref.set_render_fps(120,Fixture)
	check(Pref.set_adaptive_graphics(true,Fixture)==OK and Pref.get_adaptive_graphics(Fixture) and Pref.get_msaa_2x(Fixture) and Pref.get_render_fps(Fixture)==120,"new preference persists and preserves cap/MSAA")
	var bad:=ConfigFile.new()
	bad.load(Fixture)
	bad.set_value("presentation","adaptive_graphics","true")
	bad.save(Fixture)
	check(not Pref.get_adaptive_graphics(Fixture),"malformed value is rejected")
	var budget_probe:=Probe.new(0.0,240,120)
	budget_probe.frame_us(8333)
	budget_probe.frame_us(16667)
	budget_probe.frame_us(33333)
	var budget_report:=budget_probe.finalize(0.0,[0,0])
	check(is_equal_approx(budget_report.missed_budget_pct,200.0/3.0) and budget_report.estimated_missed_slots==4,"late frames and missed slots calculated against chosen cap")
	var interrupted:=Adaptive.new(120,true)
	for i in range(600): interrupted.sample(14000)
	interrupted.sample(2500000)
	for i in range(600): interrupted.sample(14000)
	check(interrupted.level==0 and interrupted.switches==0,"resume discards stale cooldown and performance evidence")
	var policy:=Adaptive.new(120,true)
	Engine.max_fps=120
	for i in range(1000): policy.sample(14000)
	check(policy.level==1 and policy.switches==1,"sustained misses remove MSAA, one transition per cooldown")
	policy.apply(root)
	check(root.msaa_3d==Viewport.MSAA_DISABLED and is_equal_approx(root.scaling_3d_scale,1.0),"first stage preserves native resolution")
	for i in range(1000): policy.sample(14000)
	policy.apply(root)
	check(policy.level==2 and is_equal_approx(root.scaling_3d_scale,0.85) and Engine.max_fps==120,"sustained misses reduce render scale only, never the FPS cap")
	for i in range(800): policy.sample(8400)
	check(policy.level==2,"short recovery does not immediately raise quality")
	for i in range(1500): policy.sample(8400)
	check(policy.level==1,"long recovery restores resolution with hysteresis")
	policy.restore(root)
	check(root.msaa_3d==Viewport.MSAA_2X and is_equal_approx(root.scaling_3d_scale,1.0),"restore baseline graphics")
	var severe:=Adaptive.new(120,false)
	for i in 1800: severe.sample(16000)
	severe.apply(root)
	check(severe.level==2 and is_equal_approx(root.scaling_3d_scale,0.72),"sustained severe overload unlocks bounded extra render tier")
	for i in 2500: severe.sample(8400)
	severe.apply(root)
	check(severe.level==1 and is_equal_approx(root.scaling_3d_scale,0.85),"recovery restores extra tier gradually")
	severe.restore(root)
	policy.restore(root)
	check(is_equal_approx(root.scaling_3d_scale,1.0),"restore returns native rendering")
	var old_msaa:=root.msaa_3d
	Profile.current={}
	Career.current={}
	Career.session={}
	var menu=load("res://entry.tscn").instantiate()
	menu.preference_path=Fixture
	root.add_child(menu)
	await process_frame
	menu.open_settings()
	await process_frame
	var toggle:CheckButton=menu.find_child("AdaptiveGraphics",true,false)
	var button:Button=menu.find_child("DeviceFPSBenchmark",true,false)
	check(toggle!=null and button!=null and not toggle.button_pressed,"real menu exposes explicit opt-in and normal-match benchmark")
	toggle.button_pressed=true
	check(Pref.get_adaptive_graphics(Fixture),"actual UI toggling writes preference")
	# Real wall clock, real process frames, real fixed physics callbacks.
	button.pressed.emit()
	for i in range(600):
		await process_frame
		if get_first_node_in_group("scene_loading_overlay")==null: break
	var match_scene:=current_scene
	check(match_scene!=null and match_scene.scene_file_path=="res://main.tscn","actual FPS test button enters real match")
	if match_scene!=null and match_scene.scene_file_path=="res://main.tscn":
		check(not match_scene.career_match and not match_scene.experimental_first_touch and match_scene.controls.device_probe!=null,"real unmodified practice match automatically samples frames without career save")
		for i in range(45): await process_frame
		check(match_scene.controls.device_probe.frames.samples>0 and match_scene.controls.device_probe.target_fps==120,"actual match frame sampling uses selected cap")
		match_scene.queue_free()
		await process_frame
	Probe.session_opt_in=false
	Probe.benchmark_active=false
	if is_instance_valid(menu): menu.queue_free()
	await process_frame
	var counter:=PhysicsCounter.new()
	root.add_child(counter)
	Probe.completed_matches.clear()
	Probe.arm_benchmark("TEST")
	for fps in [60,90,120]:
		Pref.apply_render_fps(fps)
		await process_frame
		await process_frame
		counter.count=0
		counter.elapsed=0.0
		var probe:=Probe.new(0.0,240,fps)
		var start:=Time.get_ticks_usec()
		var last:=start
		while Time.get_ticks_usec()-start<2000000:
			await process_frame
			var now:=Time.get_ticks_usec()
			probe.frame_us(now-last)
			last=now
		var measured:=probe.finalize(240.0,[0,0])
		var real_s:=float(last-start)/1000000.0
		print("HOST PROCESS LOOP (NOT POCO) ",fps," ",JSON.stringify(measured.frames)," physics_ticks=",counter.count," draw=",measured.draw_samples)
		check(measured.target_fps==fps and absf(measured.frames.total_s-real_s)<0.001 and measured.frames.samples>30,"actual elapsed frame loop and samples %d"%fps)
		check(absf(counter.elapsed-real_s)<0.10 and absf(counter.elapsed-counter.count/float(unchanged_ticks))<0.001,"actual physics delta/count invariant %d"%fps)
		check(Engine.physics_ticks_per_second==unchanged_ticks and Engine.time_scale==unchanged_time,"fixed step/time scale %d"%fps)
	check(Probe.benchmark_history().size()==3,"retains one per target cap without changing two-match telemetry history")
	check(Probe.history().size()==2,"existing match history remains bounded to two")
	Probe.arm_benchmark("NEW_SETTINGS")
	check(Probe.benchmark_history().is_empty(),"incompatible benchmark settings start fresh")
	Probe.benchmark_active=false
	Probe.session_opt_in=false
	root.msaa_3d=old_msaa
	Engine.max_fps=original_fps
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Fixture))
	print("DEVICE_ADAPTIVE %d/%d"%[checks-failures,checks])
	quit(failures)
