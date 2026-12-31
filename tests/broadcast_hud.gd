extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Preferences=preload("res://scripts/control_preferences.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS BROADCAST_HUD ",label)
	else:
		failures+=1
		push_error("FAIL BROADCAST_HUD "+label)

func inside(r:Rect2,h)->bool:
	return r.position.x>=h.inset and r.end.x<=h.size.x-h.inset and r.position.y>=h.safe_top and r.end.y<=h.size.y-h.safe_bottom

func run()->void:
	Career.session={}
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Test"
	Profile.current.role="ST"
	Profile.current.number=9
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var h=m.controls
	h.size=Vector2(1280,576)
	h.inset=35
	h.safe_top=18
	h.safe_bottom=12
	h.layout()
	for status in [true,false]:
		var strip:Rect2=h.sky_label_rect(status)
		check(inside(strip,h) and strip.end.y<h.profile_rect().position.y and not strip.intersects(h.score_rect(h.top_mid())),"sky label backing clears scoreboard and profile")
	check(h.player_display_name()=="Berat Test" and Profile.rating(m.user.identity)==Profile.rating(Profile.current),"actual profile name/rating from game identity")
	check(inside(h.profile_rect(),h) and inside(h.score_rect(h.top_mid()),h) and inside(h.radar_rect(),h),"20:9 profile/score/minimap safe bounds")
	check(h.profile_rect().end.x<h.score_rect(h.top_mid()).position.x and h.score_rect(h.top_mid()).end.x<h.camera_button().position.x,"three broadcast header groups never overlap")
	check(h.camera_button().end.x<h.career_button().position.x and h.career_button().end.x<h.telemetry_button().position.x and inside(h.telemetry_button(),h),"right-side functional pills horizontal with safe inset")
	# Header readability improved without touching action radii or geometry.
	var legacy_scale:=clampf(minf((h.size.y-h.safe_top-h.safe_bottom)/756.0+0.04,(h.size.x-h.inset*2.0)/1120.0),0.52,1.12)
	check(h.top_scale>legacy_scale*1.10 and h.camera_button().size.y>legacy_scale*34.0,"wide phone broadcast card and touch labels have larger readable scale")
	check(h.btns.has("ORTA") and not h.btns.has("LOB") and h.btns.size()==5,"single reference ORTA aerial action")
	for key in h.btns:
		var center:Vector2=h.btns[key]*h.size
		var radius:float=h.button_radius(key)
		check(inside(Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.0),h),"actual drawn/touch circle inside safe area "+key)
	check(inside(h.chase_button,h),"dedicated round chase inside safe area")
	check(h.btns["ŞUT"].y<h.btns["DEPAR"].y and h.btns["ARA PAS"].y<h.btns["PAS"].y and h.btns["ORTA"].x<h.btns["PAS"].x,"reference relative control geometry")
	check(h.chase_button.end.x<h.btns["ARA PAS"].x*h.size.x-h.button_radius("ARA PAS"),"dedicated chase left of actual slide circle, no duplicate mini pills")
	var analog:Vector2=h.analog_center()
	check(inside(Rect2(analog-Vector2.ONE*110*h.hud_scale,Vector2.ONE*220*h.hud_scale),h),"left analog glass ring safe")
	check(h.radar_point(Vector3.ZERO)==h.radar_rect().get_center() and h.radar_point(Vector3(0,0,-52.5)).x>h.radar_rect().get_center().x,"horizontal pitch map actual goal direction")
	# Actual MSDF import resources rather than system fallback.
	var regular:FontFile=load("res://assets/hud/fonts/Inter-Regular.ttf")
	var bold:FontFile=load("res://assets/hud/fonts/Inter-Bold.ttf")
	check(regular.multichannel_signed_distance_field and bold.multichannel_signed_distance_field,"both Inter fonts use real MSDF import")
	check(regular.has_char(0x0130) and regular.has_char(0x015E) and bold.has_char(0x0131) and bold.has_char(0x011E),"Turkish corpus glyphs retained")
	var theme:Theme=load("res://assets/hud/broadcast_theme.tres")
	check(is_equal_approx(theme.get_stylebox("panel","BroadcastDay").bg_color.a,0.86) and is_equal_approx(theme.get_stylebox("panel","BroadcastSunset").bg_color.a,0.80) and is_equal_approx(theme.get_stylebox("panel","BroadcastNight").bg_color.a,0.78),"shared broadcast alpha variants")
	check(theme.get_stylebox("panel","BroadcastDay").border_width_top==1,"1px base theme outline")
	check(is_equal_approx(h.daylight_card().border_width_top*h.DAY_PANEL_SCALE,1.5) and h.daylight_card().border_color.a>theme.get_stylebox("panel","BroadcastDay").border_color.a,"daylight 1.5px contrast outline")
	# Read actual ownership instead of fake status strings.
	m.restart=""
	m.carrier=m.user
	check(h.current_possession_label()[0]=="TOP SENDE","live controlled possession badge")
	m.carrier=m.players[1]
	check(h.current_possession_label()[0]=="TAKIMINDA","live team badge")
	m.carrier=m.players[11]
	check(h.current_possession_label()[0]=="RAKİPTE","live opponent badge")
	m.carrier=null
	check(h.current_possession_label()[0]=="BOŞ TOP","live loose-ball badge")
	h.hud_possession_seconds=[0.0,0.0]
	h.hud_last_clock=m.clock
	check(h.possession_share()==Vector2(-1,-1),"no fabricated possession percent before samples")
	m.set_physics_process(true)
	var before_clock:float=m.clock
	m.carrier=m.user
	m.clock=before_clock+0.016
	h._physics_process(0.016)
	m.carrier=m.players[11]
	m.clock+=0.016
	h._physics_process(0.016)
	m.carrier=m.user
	m.clock+=0.016
	h._physics_process(0.016)
	m.carrier=null
	m.clock+=0.016
	h._physics_process(0.016)
	check(absf(h.possession_share().x-2.0/3.0)<0.001,"actual controlled-clock samples, loose ball omitted")
	var held:Array=h.hud_possession_seconds.duplicate()
	m.restart="Santra"
	m.carrier=m.user
	h._physics_process(0.016)
	check(h.hud_possession_seconds==held,"stopped clock/restart does not inflate possession")
	m.set_physics_process(false)
	# Snapshot a valid active match; the artificial stopped-clock assertion
	# above deliberately did not construct a restart taker.
	m.restart=""
	var resume:Dictionary=m.match_resume_snapshot()
	check(resume.hud_possession_seconds==held and resume.has("hud_possession_start"),"optional presentation-only resume payload")
	m.restart=""
	m.carrier=m.user
	m.user.position=Vector3(0,0.02,0)
	h.touch(10,h.btns["ORTA"]*h.size,true)
	h.touch(10,h.btns["ORTA"]*h.size,false)
	check(h.actions==["ORTA"],"central ORTA emits only a cross")
	m.ball.position=Vector3(0,0.15,-0.4)
	m.cooldown=0
	m.queue_user_kick(h.actions[0],Vector3.ZERO,h.cross_power)
	for tick in range(5): m.advance_kick_windup()
	await physics_frame
	await physics_frame
	check(m.carrier==null and absf(m.ball.spin)>0.1 and m.ball.linear_velocity.y>0,"central ORTA applies loft and spin")
	m.carrier=m.user
	h.clear_input()
	m.user.position=Vector3(22,0.02,-30)
	h.touch(11,h.btns["ORTA"]*h.size,true)
	var swipe:=InputEventScreenDrag.new()
	swipe.index=11
	swipe.position=h.btns["ORTA"]*h.size+Vector2(0,-70)
	h._input(swipe)
	h.touch(11,swipe.position,false)
	check(h.actions.has("ORTA") and h.style=="YÜKSEK","wide ORTA real held/swiped/released high cross action")
	h.clear_input()
	m.carrier=m.players[11]
	check(h.chase_available(),"chase is available on defense")
	h.touch(14,h.chase_button.get_center(),true)
	check(h.chasing_ball() and not h.pressing() and h.actions.is_empty(),"TOPA KOŞ runs without implicit BASKI/tackle action")
	h.touch(14,Vector2.ZERO,false)
	h.touch(15,h.btns["ARA PAS"]*h.size,true)
	check(h.actions.has("KAY"),"genuine slide circle still queues existing tackle action")
	h.touch(15,Vector2.ZERO,false)
	h.touch(16,h.btns["ŞUT"]*h.size,true)
	check(h.actions.has("MÜDAHALE"),"standing tackle circle still works")
	h.touch(16,Vector2.ZERO,false)
	h.clear_input()
	m.carrier=m.user
	check(not h.chase_available(),"chase disabled on personal possession")
	h.touch(17,h.chase_button.get_center(),true)
	check(h.actions.is_empty() and not h.chasing_ball(),"disabled chase cannot fire or trigger adjacent circle")
	h.touch(17,Vector2.ZERO,false)
	h.touch(18,h.camera_button().get_center(),true)
	check(h.mode==1,"actual top camera pill toggles existing mode")
	h.touch(18,Vector2.ZERO,false)
	h.touch(19,h.telemetry_button().get_center(),true)
	check(h.telemetry_enabled and h.device_probe!=null,"actual top performance pill keeps two-match probe")
	h.touch(19,Vector2.ZERO,false)
	h.toggle_telemetry()
	h.size=Vector2(1280,720)
	h.layout()
	check(inside(h.profile_rect(),h) and inside(h.radar_rect(),h) and h.profile_rect().end.x<h.score_rect(h.top_mid()).position.x,"16:9 retains safe reference layout")
	m.queue_free()
	await process_frame
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.session={"kind":"trial","club":"marmara","serial":1,"resume":resume}
	var reloaded=load("res://main.tscn").instantiate()
	root.add_child(reloaded)
	await process_frame
	reloaded.set_physics_process(false)
	check(reloaded.controls.broadcast_team_ids()[0]=="marmara","actual club ID in scoreboard")
	Career.session.kind="national"
	Career.session.country="Türkiye"
	Career.session.opponent="Almanya"
	check(reloaded.controls.broadcast_team_ids()==["Türkiye","Almanya"],"national scoreboard uses country not contracted club")
	Career.session.kind="trial"
	Career.session.erase("country")
	Career.session.erase("opponent")
	check(reloaded.controls.hud_possession_seconds[0]>=held[0] and reloaded.controls.hud_possession_seconds[1]>=held[1],"actual new HUD reads optional measured resume values")
	reloaded.queue_free()
	await process_frame
	resume.erase("hud_possession_seconds")
	resume.erase("hud_possession_start")
	Career.session={"kind":"trial","club":"marmara","serial":1,"resume":resume}
	var legacy=load("res://main.tscn").instantiate()
	root.add_child(legacy)
	await process_frame
	legacy.set_physics_process(false)
	check(is_equal_approx(legacy.controls.hud_possession_start,float(resume.clock)),"older resume shows partial measurement instead of fabricated historical possession")
	legacy.queue_free()
	await process_frame
	Career.session={}
	Career.current={}
	Profile.current={}
	print("BROADCAST_HUD %d/%d passed"%[checks-failures,checks])
	quit(failures)
