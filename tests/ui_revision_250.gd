extends SceneTree
const UI=preload("res://scripts/edo_career_ui.gd")
const Insets=preload("res://scripts/screen_insets.gd")
const D=preload("res://scripts/lan_discovery.gd")
const Link=preload("res://scripts/lan_link.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS UI_250 ",label)
	else:
		failures+=1
		push_error("FAIL UI_250 "+label)
func run()->void:
	check(int(ProjectSettings.get_setting("display/window/handheld/orientation"))==DisplayServer.SCREEN_SENSOR_LANDSCAPE,"Android project requests automatic landscape both directions")
	var extent:=Vector2(1280,576)
	var physical:=Vector2i(2400,1080)
	var left:=Rect2i(90,10,2300,1060)
	var right:=Rect2i(10,10,2300,1060)
	var min_pad:=Vector4(22,14,22,12)
	var extra:=Vector4(12,6,12,6)
	var a:=Insets.padding(extent,physical,left,min_pad,extra)
	var b:=Insets.padding(extent,physical,right,min_pad,extra)
	check(a.x>b.x and a.z<b.z and is_equal_approx(a.x,b.z) and is_equal_approx(a.z,b.x),"cutout swaps logical margins without viewport size change")
	check(Insets.geometry_stamp(physical,left)!=Insets.geometry_stamp(physical,right),"same-size 180 degree flip changes raw safe geometry")
	check(Insets.match_padding(extent,physical,left)==Insets.match_padding(extent,physical,right),"match retains symmetric pitch centering when phone flips")
	check(Insets.padding(extent,Vector2i(1080,2400),Rect2i(0,90,1080,2310),min_pad,extra)==min_pad,"transient portrait safe rectangle does not crush layout")
	var normal:=UI.button_style(true)
	var pressed:=UI.button_style(true,"pressed")
	var active:=UI.button_style(true,"active")
	check(normal.bg_color!=pressed.bg_color and active.border_width_left==2,"real shared pressed/active states")
	var button:=Button.new()
	UI.decorate_button(button,true,48)
	check(button.custom_minimum_size.y>=48 and button.get_theme_color("font_disabled_color")==UI.MUTED,"shared touch height and disabled contrast")
	button.free()
	check(UI.archetype({"pass":85,"dribble":83,"shot":50,"physical":50,"speed":50,"stamina":50,"defense":50})=="Teknik oyun kurucu","measured creator attributes map to a named archetype")
	check(UI.archetype({})=="Dengeli futbolcu","even attributes do not invent a specialization")
	check(UI.training_focus("sprint")=="HIZ / DAYANIKLILIK" and UI.training_focus("shot")=="ŞUT","weekly training focus reflects actual drill")
	var profile:=Profile.defaults()
	var state:=Career.fresh()
	state.club="anadolu"
	var offers:Array=[{"id":"a","club":"anadolu","kind":"transfer","salary":10000,"years":2,"bonus":100},{"id":"b","club":"zirve","kind":"transfer","salary":20000,"years":3,"bonus":500}]
	state.agent_priority="earnings"
	var rec:=Career.Management.recommend(offers,state,profile,60)
	var scored:=Career.Management.assess_offer(offers[1],state,profile,60)
	check(rec.id=="b" and int(scored.score)==720500 and int(scored.contract_total)==720500,"actual offer assessment matches recommendation and contract terms")
	for priority in ["minutes","development"]:
		state.agent_priority=priority
		var sa:=Career.Management.assess_offer(offers[0],state,profile,60)
		var sb:=Career.Management.assess_offer(offers[1],state,profile,60)
		rec=Career.Management.recommend(offers,state,profile,60)
		check(rec.id==("b" if float(sb.score)>float(sa.score) else "a"),"display score matches existing selection for "+priority)
	# Real localhost discovery RTT and version, never a fabricated ping.
	var host=Link.new()
	var scan=D.new()
	var announce=D.new()
	announce.allow_loopback=true
	check(scan.start_scan(38455,true) and host.listen("127.0.0.1",240,38456,true,"zirve"),"isolated real local room")
	check(announce.announce(host,38455,"127.0.0.1"),"version-bearing room broadcast")
	for i in 90:
		scan.poll(); announce.poll()
		if scan.rooms.has("127.0.0.1") and int(scan.rooms["127.0.0.1"].rtt_ms)>=0: break
		await process_frame
		OS.delay_msec(3)
	var row:Dictionary=scan.rooms.get("127.0.0.1",{})
	check(row.get("version","")==D.release_version() and int(row.get("rtt_ms",-1))>=0,"actual echoed UDP RTT and release version")
	check(D.clean_version("3.0.7")=="3.0.7" and D.clean_version("invalid")=="","untrusted version field sanitized")
	host.close(); scan.close(); announce.close()
	if "--render-proof" in OS.get_cmdline_user_args():
		check(RenderingServer.get_current_rendering_driver_name()=="vulkan","actual native lobby renderer")
		for extent_ui in [Vector2i(1280,576),Vector2i(1280,720)]:
			root.size=extent_ui
			var lobby=load("res://lan_lobby.tscn").instantiate()
			root.add_child(lobby)
			for i in 12: await process_frame
			var fit:=true
			for id in ["LanHost","LanJoin","LanJoinAddress","LanStatus","LanDuration","LanHostAddress","LanTeam","LanRooms","LanVersion","LanRoomQuality"]:
				var control:=lobby.find_child(id,true,false) as Control
				fit=fit and control!=null and root.get_visible_rect().encloses(control.get_global_rect())
			check(fit,"real native lobby targets and status fit "+str(extent_ui))
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			var out:="user://ui_revision_250/"
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
			check(not img.is_empty() and img.save_png(out+"lan_%dx%d.png"%[extent_ui.x,extent_ui.y])==OK,"real native lobby screenshot")
			lobby.queue_free()
			await process_frame
	print("UI_REVISION_250 %d/%d"%[checks-failures,checks])
	quit(failures)
