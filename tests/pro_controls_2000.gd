extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Pref=preload("res://scripts/control_preferences.gd")
const Link=preload("res://scripts/lan_link.gd")
const Football=preload("res://scripts/football.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
var m
var h
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PRO_CONTROL_2000 ",label)
	else:
		failures+=1
		push_error("FAIL PRO_CONTROL_2000 "+label)
func touch(id:int,at:Vector2,down:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=at
	e.pressed=down
	root.push_input(e,true)
func drag(id:int,at:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=at
	root.push_input(e,true)
func fixture(depth:float=0.0)->void:
	m.reset_ball(Vector3(0,0.12,depth))
	m.restart=""
	m.finished=false
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.on_field=true
	for p in m.players:
		p.position=Vector3(27.0 if p.team==0 else -27.0,0.02,40)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.slide_time=0
		p.slide_recovery=0
		p.header_time=0
		p.header_lock=0
		p.stamina=1.0
		p.anim_bridge.clear()
	m.user.position=Vector3(0,0.02,depth+0.6)
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0.0
	m.carrier=m.user
	m.held_time=0.75
	m.user.identity["pass"]=60
	m.user.identity["shot"]=60
	m.players[3].position=Vector3(0,0.02,depth-12.0)
	m.players[3].facing=Vector3.BACK
	h.clear_input()
	h.down_touch_ids.clear()
	h.blocked_touch_ids.clear()
	h.sync_input_mode()
	m.previous_mode=-1
	m.camera_step(DT)
func action_from_touch()->void:
	var action:String=h.actions[0]
	m.queue_user_kick(action,h.kick_heading(0),h.kick_power(0,action),h.kick_style(0))
	h.clear_actions()
func pass_swipe(offset:Vector2,expected_action:String,expected_style:String,caption:String,index:int,depth:float=0.0)->void:
	fixture(depth)
	await physics_frame
	var analog:Vector2=h.analog_center()
	var pass_at:Vector2=h.btns["PAS"]*h.size
	touch(index,analog,true)
	drag(index,analog+Vector2(0,-75))
	touch(index+1,pass_at,true)
	drag(index+1,pass_at+offset)
	h.pass_pressed_us=Time.get_ticks_usec()-440000
	h._process(0.0)
	var charge:Dictionary=h.live_charge()
	check(charge.get("caption","")==caption and absf(float(charge.get("charge",0.0))-0.55)<0.07,"live player power shows "+caption+" with actual held amount")
	check(h.field_overlay_point(m.user,0.035).is_finite(),"real user foot projects inside camera safe area")
	var heading:Vector3=h.camera_pitch_axis(h.movement())
	touch(index+1,pass_at+offset,false)
	touch(index,analog,false)
	check(h.live_charge().is_empty() and h.actions==[expected_action] and h.kick_style(0)==expected_style and absf(h.kick_power(0,expected_action)-float(charge.get("charge",0.0)))<0.08,"release freezes one actual action, style and matching power")
	check(h.kick_heading(0).dot(heading)>0.98,"pass gesture does not rotate joystick world intent")
	var sent:Dictionary=Link.clean_input({"seq":index,"action":h.actions[0],"axis":Vector3.ZERO,"aim":h.kick_heading(0),"power":h.kick_power(0,expected_action),"style":h.kick_style(0)})
	check(sent.action==expected_action and sent.style==expected_style and absf(float(sent.power)-h.kick_power(0,expected_action))<0.0001,"LAN accepts real release snapshot")
	var attempts:int=m.match_passes[0]
	action_from_touch()
	check(not m.pending_kick.is_empty(),"actual pass action enters ordinary contact windup")
	if m.pending_kick.is_empty(): return
	if expected_style=="ARA LOB": check(m.pending_kick.get("lob_through",false),"aerial through pass uses actual through lob route")
	if expected_style=="DIŞ": check(m.pending_kick.get("outside_route",false),"outside-foot pass uses real curved contact plan")
	if expected_style=="UZAKLAŞTIR": check(m.pending_kick.receiver==null and m.pending_kick.pass_intent.no_auto_receiver,"clearance cannot invent a recipient")
	for i in range(6): m.advance_kick_windup()
	await physics_frame
	check(m.match_passes[0]==attempts+1 and m.carrier==null and m.ball.linear_velocity.y>1.0,"one actual aerial boot contact with vertical impulse")
	if expected_style=="DIŞ":
		check(absf(m.ball.spin)>3.0,"outside-foot pass adds real signed ball spin")
		var origin:Vector3=m.ball.position
		var ray:Vector3=m.flat(m.ball.linear_velocity).normalized()
		for frame in range(22): await physics_frame
		var travel:Vector3=m.flat(m.ball.position-origin)
		var drift:=absf(travel.dot(ray.cross(Vector3.UP)))
		check(drift>0.08,"real rigid-body outside pass curves from its initial ray")
		print("PRO_CONTROL_CURVE drift_m=",drift," spin=",m.ball.spin)
func shot_fixture(technique:String,height:float,offset_z:float,vy:float,facing:Vector3)->void:
	fixture(-30.0)
	m.carrier=null
	m.user.facing=facing
	m.user.rig.rotation.y=atan2(-facing.x,-facing.z)
	m.ball.position=m.user.position+Vector3(0,height,offset_z)
	m.ball.linear_velocity=Vector3(0,vy,-2)
	await physics_frame
	check(m.manual_air_shot_style(m.user)==technique,"actual reachable ball classifies "+technique)
	var analog:Vector2=h.analog_center()
	touch(90,analog,true)
	drag(90,analog+Vector2(0,-75))
	var shot_at:Vector2=h.btns["ŞUT"]*h.size
	touch(91,shot_at,true)
	h.shot_hold=0.58
	var charge:Dictionary=h.live_charge()
	check(not charge.is_empty() and str(charge.style)==technique,"live contextual technique "+technique)
	touch(91,shot_at,false)
	touch(90,analog,false)
	check(h.actions==["ŞUT"] and h.live_charge().is_empty(),"aerial shot emits single command and disappears")
	if technique=="YARIM VOLE":
		m.update_carrier(DT)
		check(m.carrier==null,"released reachable half-volley avoids automatic trap")
	var old_shots:int=m.match_shots[0]
	action_from_touch()
	await physics_frame
	check(m.match_shots[0]==old_shots+1 and m.active_shot.get("style","")==technique and m.ball.linear_velocity.z< -5.0 and m.carrier==null,"real physical "+technique+" and authoritative shot metadata")
func run()->void:
	root.size=Vector2i(1280,576)
	Career.session={}
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Test"
	var previous:=Pref.get_assist("pass")
	Pref.set_assist("pass",Pref.ASSIST_OFF)
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	h=m.controls
	fixture()
	var own:Dictionary=h.carrier_identity(m.user)
	check(own.name=="Berat Test" and own.role=="ST" and own.gen==Profile.rating(m.user.identity),"actual controlled identity and weighted GEN")
	var enemy:Dictionary=h.carrier_identity(m.players[11])
	check(enemy.team==1 and enemy.role=="ST" and enemy.gen==60,"rival's roster slot and true neutral skill")
	check(not h.chase_available() and h.skill_available(),"owner shows dribble while independent chase is unavailable")
	# Every camera's actual boot location remains near the visible power
	# bar. The shoulder view moves only to leave the minimap unobscured.
	for mode in [0,1,2,3]:
		h.mode=mode
		m.previous_mode=-1
		m.camera_step(0.0)
		var foot:Vector2=h.field_overlay_point(m.user,0.035)
		var bar:Rect2=h.player_charge_bar(foot)
		var sc:=clampf(h.top_scale,0.65,1.0)
		check(foot.is_finite() and bar.get_center().distance_to(foot)<50*sc and not h.radar_rect().intersects(Rect2(bar.position+Vector2(-27*sc,-2*sc),Vector2(157,36)*sc)), "actual camera "+str(mode)+" boot feedback avoids radar")
	h.mode=0
	m.previous_mode=-1
	m.camera_step(0.0)
	m.carrier=m.players[1]
	h.sync_input_mode()
	check(not h.circle_button_visible("ŞUT") and h.circle_button_visible("PAS") and h.circle_button_visible("ORTA") and h.action_at(h.btns["ŞUT"]*h.size)=="","teammate has no duplicate inert shot request hitbox")
	m.carrier=m.players[11]
	h.sync_input_mode()
	check(not h.circle_button_visible("ORTA") and h.action_for("PAS")=="BASKI" and h.action_for("ARA PAS")=="KAY" and h.action_for("ŞUT")=="MÜDAHALE","defense removes disabled cross and retains real pressure, slide, tackle")
	if "--render-proof" in OS.get_cmdline_user_args():
		fixture()
		var shot:Vector2=h.btns["ŞUT"]*h.size
		touch(220,shot,true)
		h.shot_hold=0.55
		var bar:Rect2=h.player_charge_bar(h.field_overlay_point(m.user,0.035))
		h.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var image:Image=root.get_texture().get_image()
		var sample_left:=Vector2i(bar.position+Vector2(bar.size.x*0.25,bar.size.y*0.5))
		var sample_right:=Vector2i(bar.position+Vector2(bar.size.x*0.85,bar.size.y*0.5))
		var left:=image.get_pixelv(sample_left)
		var right:=image.get_pixelv(sample_right)
		check(RenderingServer.get_rendering_device()!=null and left.get_luminance()>right.get_luminance()+0.12,"actual Vulkan renders held player's filled power bar")
		print("PRO_CONTROL_VULKAN resolution=",image.get_size()," filled=",left," empty=",right)
		touch(220,shot,false)
		h.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		image=root.get_texture().get_image()
		var after:=image.get_pixelv(sample_left)
		check(h.live_charge().is_empty() and absf(after.get_luminance()-left.get_luminance())>0.07,"actual rendered power disappears on release")
	await pass_swipe(Vector2(0,-62),"LOB","YÜKSEK","Havadan Pas",10)
	await pass_swipe(Vector2(60,-65),"LOB","ARA LOB","Havadan Ara Pas",20)
	await pass_swipe(Vector2(-65,0),"PAS","DIŞ","Dış Ayak Pas",30)
	await pass_swipe(Vector2(0,62),"LOB","UZAKLAŞTIR","Uzaklaştır",40,25.0)
	await shot_fixture("YARIM VOLE",0.35,-0.52,-1.5,Vector3.FORWARD)
	await shot_fixture("VOLE",0.75,-0.50,-1.5,Vector3.FORWARD)
	await shot_fixture("RÖVEŞATA",1.18,-0.42,-1.3,Vector3.BACK)
	fixture()
	m.carrier=null
	m.ball.position=m.user.position+Vector3(0,1.80,-0.4)
	m.ball.linear_velocity=Vector3(0,-2,0)
	check(m.manual_air_shot_style(m.user)=="KAFA","too high for boot correctly leaves header")
	m.ball.position=m.user.position+Vector3(0,1.18,-2.5)
	check(m.manual_air_shot_style(m.user)!="RÖVEŞATA","remote airborne ball cannot trigger overhead strike")
	Pref.set_assist("pass",previous)
	m.free()
	print("PRO_CONTROLS_2000 ",checks-failures,"/",checks)
	quit(failures)
