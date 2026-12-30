extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const OUT:="user://visual_0151_hud/"
var m
var h
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS SHOT_CANCEL_HUD ",label)
	else:
		failures+=1
		push_error("SHOT_CANCEL_HUD "+label)
func pointer(id:int,where:Vector2,pressed:bool,cancelled:=false)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=where
	e.pressed=pressed
	e.canceled=cancelled
	h._input(e)
func drag(id:int,where:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=where
	h._input(e)
func own()->void:
	m.restart=""
	m.finished=false
	m.on_field=true
	m.carrier=m.user
	h.clear_input()
func overlap_rect_circle(rect:Rect2,c:Vector2,r:float)->bool:
	var nearest:=Vector2(clampf(c.x,rect.position.x,rect.end.x),clampf(c.y,rect.position.y,rect.end.y))
	return nearest.distance_to(c)<r
func layout_geometry()->bool:
	var center:Vector2=h.chase_button.get_center()
	var r:float=h.button_radius("ŞUT")
	var outer:=r*1.16
	var cancel:Vector2=h.shot_cancel_center
	var cr:float=h.shot_cancel_radius
	var shot:Vector2=h.btns["ŞUT"]*h.size
	var safe:=Rect2(Vector2(h.inset,h.safe_top),h.size-Vector2(h.inset*2.0,h.safe_top+h.safe_bottom))
	var circle:=Rect2(center-Vector2.ONE*outer,Vector2.ONE*outer*2)
	var target:=Rect2(cancel-Vector2.ONE*cr,Vector2(cr*2,cr*2+18.0*h.hud_scale))
	if not safe.encloses(circle) or not safe.encloses(target): return false
	if not is_equal_approx(h.chase_button.size.x,r*2.0) or not is_equal_approx(h.chase_button.size.y,r*2.0) or r>=h.button_radius("DEPAR"): return false
	# Even the nearest target edge is far beyond ordinary directional swipes.
	if shot.distance_to(cancel)-r-cr<130.0*h.hud_scale: return false
	if cancel.x-cr<h.size.x*0.45 or cancel.distance_to(center)<cr+outer: return false
	if center.distance_to(h.analog_center())<outer+110.0*h.hud_scale*1.04: return false
	if cancel.distance_to(h.analog_center())<cr+110.0*h.hud_scale*1.04: return false
	if overlap_rect_circle(h.radar_rect(),center,outer) or overlap_rect_circle(h.radar_rect(),cancel,cr): return false
	for key in h.btns:
		var at:Vector2=h.btns[key]*h.size
		var other:float=h.button_radius(key)*1.16
		if at.distance_to(center)<other+outer or at.distance_to(cancel)<other+cr: return false
	return true
func capture(name:String)->Image:
	h.queue_redraw()
	for i in range(5): await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img!=null and not img.is_empty(): img.save_png(OUT+name+".png")
	return img
func red_pixels(img:Image,at:Vector2,r:float)->int:
	if img==null or img.is_empty(): return 0
	var sx:float=img.get_width()/h.size.x
	var sy:float=img.get_height()/h.size.y
	var px:=at*Vector2(sx,sy)
	var radius:=r*minf(sx,sy)
	var count:=0
	for y in range(maxi(0,floori(px.y-radius)),mini(img.get_height(),ceili(px.y+radius))):
		for x in range(maxi(0,floori(px.x-radius)),mini(img.get_width(),ceili(px.x+radius))):
			if Vector2(x,y).distance_to(px)>radius: continue
			var color:=img.get_pixel(x,y)
			if color.r>0.52 and color.r-color.g>0.18 and color.r-color.b>0.15: count+=1
	return count
func run()->void:
	Career.session={}
	Profile.current=Profile.defaults()
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	h=m.controls
	own()
	for extent in [Vector2(1280,576),Vector2(1280,720),Vector2(1280,500),Vector2(960,540),Vector2(900,460),Vector2(1920,864)]:
		h.size=extent
		h.inset=42.0
		h.safe_top=18.0
		h.safe_bottom=16.0
		for scale in [0.85,1.0,1.15]:
			h.button_scale=scale
			h.layout()
			check(layout_geometry(),"equal-sized round chase and distant cancel target safe "+str([extent,scale]))
	h.size=Vector2(1280,576)
	h.button_scale=1.0
	h.layout()
	var shot:Vector2=h.btns["ŞUT"]*h.size
	var target:Vector2=h.shot_cancel_center
	var direction:Vector2=(target-shot).normalized()
	var chase:Vector2=h.chase_button.get_center()
	check(not h.shot_cancel_visible() and h.action_at(target)=="","no cancellation button during ordinary live play")
	var cases:=[["PLASE",Vector2(0,72)],["DIŞ",Vector2(-78,0)],["GÜÇ",Vector2(0,-75)],["AŞIRT",Vector2(-72,-75)]]
	var id:=10
	for item in cases:
		own()
		pointer(id,shot,true)
		h._process(0.4)
		check(h.shot_cancel_visible() and h.shot_hold>=0.5, "cancel target visible during charge "+item[0])
		drag(id,shot+item[1])
		check(not h.gesture_cancelled and h.style==item[0],"near swipe retains "+item[0])
		pointer(id,shot+item[1],false)
		check(h.actions==["ŞUT"] and h.style==item[0] and not h.shot_cancel_visible(),item[0]+" releases exactly once")
		id+=1
	own()
	pointer(20,shot,true)
	drag(20,shot+Vector2(0,-170))
	check(not h.gesture_cancelled and h.style=="GÜÇ","long swipe outside visible target no hidden cancellation")
	pointer(20,shot+Vector2(0,-170),false)
	check(h.actions==["ŞUT"],"non-target swipe still releases shot")
	own()
	pointer(21,shot,true)
	h._process(0.5)
	drag(21,target-direction*(h.shot_cancel_radius+3.0))
	check(not h.gesture_cancelled,"just outside real target does not cancel")
	drag(21,target-direction*(h.shot_cancel_radius-3.0))
	check(h.gesture_cancelled and h.style=="İPTAL" and h.shot_hold==0.0,"entering drawn target latches immediately")
	drag(21,shot)
	h._process(0.2)
	check(h.gesture_cancelled and h.shot_hold==0.0,"returning to shot cannot rearm canceled charge")
	pointer(21,shot,false)
	check(h.actions.is_empty() and not h.shot_cancel_visible(),"latched release never fires")
	own()
	pointer(22,shot,true)
	pointer(22,target,false)
	check(h.actions.is_empty() and not h.shot_cancel_visible(),"direct final touch-up in target cancels without drag event")
	own()
	pointer(23,shot,true)
	drag(23,target+direction*(h.shot_cancel_radius+20.0))
	check(h.gesture_cancelled,"fast drag segment crosses the visible circle even when endpoint skips it")
	pointer(23,target+direction*(h.shot_cancel_radius+20.0),false)
	check(h.actions.is_empty(),"swept actual pointer path cancels without release")
	own()
	var stick:Vector2=h.analog_center()
	pointer(30,stick,true)
	drag(30,stick+Vector2(70,0))
	pointer(31,h.btns["DEPAR"]*h.size,true)
	pointer(32,shot,true)
	pointer(33,target,true)
	check(h.shot_cancel_visible() and not h.gesture_cancelled and h.blocked_touch_ids.has(33) and h.stick_id==30 and h.sprint,"unrelated second touch in target never steals shot ownership or joystick")
	drag(33,target)
	pointer(33,target,false)
	check(not h.gesture_cancelled and h.shot_finger==32,"only aiming finger can cancel")
	drag(32,target)
	pointer(32,target,false)
	check(h.actions.is_empty() and h.stick_id==30 and h.sprint,"cancel preserves simultaneous joystick and sprint")
	pointer(30,stick,false)
	pointer(31,h.btns["DEPAR"]*h.size,false)
	own()
	pointer(34,shot,true)
	pointer(34,shot,false,true)
	check(not h.shot_cancel_visible() and h.actions.is_empty(),"OS cancellation hides target and never fires")
	own()
	pointer(35,shot,true)
	m.carrier=m.players[11]
	h.sync_input_mode()
	check(not h.shot_cancel_visible() and h.blocked_touch_ids.has(35),"turnover clears target and quarantines old aiming pointer")
	pointer(35,target,false)
	check(h.actions.is_empty(),"turnover release cannot become a tackle")
	own()
	pointer(36,shot,true)
	m.stop_play("Korner",0,Vector3(33.4,0,-51.5))
	h.sync_input_mode()
	check(not h.shot_cancel_visible(),"set-piece mode hides normal shot cancellation target")
	pointer(36,target,false)
	check(not m.piece_fire and h.actions.is_empty(),"old release never fires corner")
	own()
	pointer(37,shot,true)
	h._process(0.3)
	pointer(37,shot,false)
	check(h.actions==["ŞUT"],"fresh shot works after cancellation and mode transitions")
	own()
	var teammate:CharacterBody3D=m.players[1] if m.players[1]!=m.user else m.players[2]
	m.carrier=teammate
	check(h.action_for("ORTA")=="ORTA İSTE" and h.circle_button_enabled("ORTA"),"team possession shows distinct aerial request label")
	pointer(40,h.btns["ORTA"]*h.size,true)
	check(h.actions==["ORTA İSTE"] and h.cross_id==-1,"aerial request emits exact action immediately")
	pointer(40,h.btns["ORTA"]*h.size,false)
	check(h.actions==["ORTA İSTE"],"aerial request touch-up does not duplicate")
	h.clear_input()
	check(h.action_at(chase)=="TOPA KOŞ" and h.action_at(h.chase_button.position+Vector2.ONE*2.0)=="","round chase hitbox excludes empty corners")
	pointer(41,chase,true)
	check(h.chasing_ball() and h.actions.is_empty(),"round chase uses existing hold input")
	pointer(41,chase,false)
	own()
	check(not h.chase_available() and h.action_at(chase)=="","round chase disabled with personal ball")
	check(h.action_for("ORTA")=="ORTA","owner retains real cross action")
	if "--render-proof" in OS.get_cmdline_user_args():
		check(RenderingServer.get_rendering_device()!=null,"actual rendering device for internal capture")
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		h.size=root.get_visible_rect().size
		h.layout()
		shot=h.btns["ŞUT"]*h.size
		target=h.shot_cancel_center
		own()
		var before:=await capture("01_no_cancel_target")
		pointer(50,shot,true)
		h._process(0.3)
		var during:=await capture("02_visible_cancel_target")
		var previous_red:=red_pixels(before,target,h.shot_cancel_radius)
		var active_red:=red_pixels(during,target,h.shot_cancel_radius)
		check(active_red>previous_red+10,"actual rendered red cancel target appears in charge only")
		drag(50,target)
		await capture("03_latched_cancel_target")
		pointer(50,target,false)
		print("SHOT_CANCEL_VULKAN red_before=",previous_red," red_active=",active_red," renderer=",RenderingServer.get_current_rendering_driver_name())
	m.queue_free()
	await process_frame
	print("SHOT_CANCEL_HUD_0151 ",checks-failures,"/",checks)
	quit(failures)
