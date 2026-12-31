extends SceneTree
## Production entry-point tests with isolated preferences, real match controls,
## injected ScreenTouch/ScreenDrag and a fixed physical simulation step. Device
## safe-area reports below are representative synthetic pixel rectangles,
## not a claim of on-device cutout or FPS measurement.
const Insets=preload("res://scripts/screen_insets.gd")
const Pref=preload("res://scripts/control_preferences.gd")
const Layout=preload("res://scripts/touch_layout.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
var m
var h
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MOBILE_TOUCH_100 ",label)
	else:
		failures+=1
		push_error("FAIL MOBILE_TOUCH_100 "+label)
func touch(id:int,pos:Vector2,pressed:bool,canceled:bool=false)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=pressed
	e.canceled=canceled
	root.push_input(e,true)
func drag(id:int,pos:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=pos
	root.push_input(e,true)
func button(key:String)->Vector2: return h.btns[key]*h.size
func own()->void:
	m.restart=""
	m.carrier=m.user
	h.clear_input()
	h.down_touch_ids.clear()
	h.blocked_touch_ids.clear()
	h.sync_input_mode()
func near(a:float,b:float,tolerance:float=0.0001)->bool: return absf(a-b)<=tolerance
func test_screen(extent:Vector2,physical:Vector2i,safe:Rect2i)->void:
	root.size=Vector2i(extent)
	await process_frame
	h.size=extent
	var margin:=Insets.match_padding(extent,physical,safe)
	h.update_safe_padding(margin)
	h.layout()
	var expected:=Rect2(Vector2(margin.x,margin.y),extent-Vector2(2.0*margin.x,margin.y+margin.z))
	check(h.touch_geometry.safe.is_equal_approx(expected),"actual touch layout fits mapped physical safe area "+str(extent))
	check(h.radar_rect().position.y>=margin.y and h.radar_rect().end.y<=extent.y-margin.z and h.profile_rect().position.x>=margin.x,"radar and top card inside same canvas safe area")
	var all_in_bounds:=true
	for slot in Layout.SLOTS:
		var at:Vector2=h.touch_geometry.centers[slot]
		var radius:float=Layout.outer(slot,h.touch_geometry.radii[slot])
		all_in_bounds=all_in_bounds and expected.grow(0.11).encloses(Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2.0))
	check(all_in_bounds,"all actual action circles fit physical-safe canvas bounds")
	own()
	var analog:Vector2=h.analog_center()
	var shot:=button("ŞUT")
	var cross:=button("ORTA")
	var sprint:=button("DEPAR")
	touch(101,analog,true)
	drag(101,analog+Vector2(65,-35))
	touch(102,sprint,true)
	touch(103,shot,true)
	check(h.stick_id==101 and h.sprint and h.shot_finger==103,"three real simultaneous fingers accepted")
	# The power below is purposely elapsed app-monotonic time, no process
	# frame: covers input just before OS skips a render/display frame.
	h.shot_pressed_us=Time.get_ticks_usec()-400000
	var shot_start:int=h.shot_pressed_us
	var requested_heading:Vector3=h.camera_pitch_axis(h.movement())
	touch(101,analog+Vector2(65,-35),false)
	m.camera.rotate_y(0.30)
	var before_release:=Time.get_ticks_usec()
	touch(103,shot+Vector2(0,70),false)
	var after_release:=Time.get_ticks_usec()
	var shot_charge:float=h.kick_power(0,"ŞUT")
	var shot_min:float=h.charged_hold(0,shot_start,0,before_release)
	var shot_max:float=h.charged_hold(0,shot_start,0,after_release)
	check(h.actions==["ŞUT"] and h.kick_style(0)=="PLASE" and shot_charge>=shot_min-0.0001 and shot_charge<=shot_max+0.0001 and h.kick_heading(0).distance_to(requested_heading)<0.001,"shot freezes release style, monotonic power and old camera heading")
	# Before physics drains the accepted action array, a new finger can
	# begin a different action. No old style, power or aim may be overwritten.
	touch(104,cross,true)
	h.cross_pressed_us=Time.get_ticks_usec()-560000
	var cross_start:int=h.cross_pressed_us
	before_release=Time.get_ticks_usec()
	touch(104,cross+Vector2(0,-75),false)
	after_release=Time.get_ticks_usec()
	check(h.actions==["ŞUT","ORTA"] and h.kick_style(0)=="PLASE" and h.kick_style(1)=="YÜKSEK","queued shot and cross styles independent even before physics")
	var cross_charge:float=h.kick_power(1,"ORTA")
	var cross_min:float=h.charged_hold(0,cross_start,0,before_release)
	var cross_max:float=h.charged_hold(0,cross_start,0,after_release)
	check(h.kick_power(0,"ŞUT")==shot_charge and cross_charge>=cross_min-0.0001 and cross_charge<=cross_max+0.0001,"queued shot and cross powers independent")
	check(h.kick_heading(0).distance_to(requested_heading)<0.001 and h.kick_heading(1).is_zero_approx(),"queue heading survives camera switch and new gesture")
	touch(102,sprint,false)
	h.clear_actions()
	check(h.kick_style_actions.is_empty() and h.kick_world_actions.is_empty() and h.kick_power_actions.is_empty(),"drained action metadata cleared together")
	own()
	touch(105,cross,true)
	touch(105,cross+Vector2(-190,0),false)
	check(h.actions.is_empty(),"cross direct out-of-radius release canceled without invented intermediate drag")
	touch(106,shot,true)
	touch(106,shot,false,true)
	check(h.actions.is_empty() and h.shot_finger==-1 and h.shot_pressed_us==0,"OS canceled shot clears ownership and held monotonic timer")
	# Simulate changing system bars without resize: use real menu/HUD updater.
	touch(107,shot,true)
	h.update_safe_padding(margin+Vector3(7,3,5))
	touch(107,shot,false)
	check(h.shot_finger==-1 and h.actions.is_empty() and h.blocked_touch_ids.is_empty(),"safe-area change quarantines held gesture until ending touch")
	touch(108,button("ŞUT"),true)
	touch(108,button("ŞUT"),false)
	check(h.actions==["ŞUT"],"fresh real touch works after system inset change")
	own()

func cadence_audit()->void:
	for cap in [60,90,120]:
		Pref.apply_render_fps(cap)
		var dt:=1.0/float(cap)
		h.redraw_time=0.0
		var idle:=0
		for i in 2*cap:
			if h.hud_redraw_due(dt,false): idle+=1
		h.redraw_time=0.0
		var held:=0
		for i in 2*cap:
			if h.hud_redraw_due(dt,true): held+=1
		check(idle==60 and held==120,"actual HUD scheduler 30Hz idle and 60Hz held at "+str(cap)+" render cap")
		check(Engine.physics_ticks_per_second==60 and Engine.time_scale==1.0,"render cap never changes fixed physics")
		var before:int=h.hud_redraw_requests
		h.redraw_time=0.0
		var analog:Vector2=h.analog_center()
		touch(130,analog,true)
		for i in 2*cap: h._process(dt)
		check(h.hud_redraw_requests-before==120 and h.stick_id==130,"production _process uses 60Hz scheduler while held")
		touch(130,analog,false)
		print("MOBILE_HUD_WORK render_cap=",cap," fixed_tick=60 old_held_rebuilds=",cap*2," new_held_rebuilds=",held," idle_rebuilds=",idle," host_only=true physical_phone=false")
	h.redraw_time=0.0
	check(h.hud_redraw_due(2.0,true) and not h.hud_redraw_due(0.001,true),"long resume stall never replays missed HUD rebuilds")
	# Monotonic clock + dt path yields identical hold with no lost input.
	check(near(h.charged_hold(0,1000000,0,1320000),0.4) and h.charged_hold(0,1000000,0,2100000)==1.0,"elapsed input power independent of render cadence and clamped")

func run()->void:
	var old:=Engine.max_fps
	check(Insets.match_padding(Vector2(1280,576),Vector2i(2400,1080),Rect2i(90,25,2220,1005)).is_equal_approx(Vector3(60,13.333333,26.666667)),"physical 20:9 cutout/system insets mapped precisely")
	check(Insets.match_padding(Vector2(1280,720),Vector2i(1920,1080),Rect2i(0,0,1920,1080))==Vector3(30,0,0),"uncut 16:9 restores minimum safe margins")
	check(Insets.match_padding(Vector2(1280,576),Vector2i(2400,1080),Rect2i(2000,0,100,80))==Vector3(30,0,0),"invalid transient inset never crushes play area")
	check(Insets.match_padding(Vector2(1280,576),Vector2i(1080,2400),Rect2i(0,50,1080,2310))==Vector3(30,0,0),"stale portrait screen report never scales into landscape canvas")
	Career.session={}
	Profile.current=Profile.defaults()
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	m.ball.freeze=true
	h=m.controls
	h.set_process(false)
	h.set_physics_process(false)
	await test_screen(Vector2(1280,576),Vector2i(2400,1080),Rect2i(90,25,2220,1005))
	await test_screen(Vector2(1280,720),Vector2i(1920,1080),Rect2i(30,15,1840,1030))
	cadence_audit()
	m.queue_free()
	await process_frame
	Engine.max_fps=old
	print("MOBILE_TOUCH_100 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
