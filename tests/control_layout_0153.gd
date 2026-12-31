extends SceneTree
const Pref=preload("res://scripts/control_preferences.gd")
const Layout=preload("res://scripts/touch_layout.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CONTROL_LAYOUT ",label)
	else:
		failures+=1
		push_error("FAIL CONTROL_LAYOUT "+label)
func settle()->void:
	for i in range(4): await process_frame
func click(button:Control)->void:
	var pos:=button.get_global_rect().get_center()
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=pos
		event.global_position=pos
		root.push_input(event,true)
		await process_frame
func drag(editor:Control,slot:String,normalized:Vector2,id:int,cancelled:bool=false)->void:
	var preview:Control=editor.preview
	var start:Vector2=preview.get_global_rect().position+preview.center(slot)
	var local:Vector2=preview.screen_rect.position+(preview.geometry.safe.position+normalized*preview.geometry.safe.size)*preview.visual_scale
	var finish:Vector2=preview.get_global_rect().position+local
	var press:=InputEventScreenTouch.new()
	press.index=id
	press.position=start
	press.pressed=true
	root.push_input(press,true)
	await process_frame
	var move:=InputEventScreenDrag.new()
	move.index=id
	move.position=finish
	move.relative=finish-start
	root.push_input(move,true)
	await process_frame
	var release:=InputEventScreenTouch.new()
	release.index=id
	release.position=finish
	release.pressed=false
	release.canceled=cancelled
	root.push_input(release,true)
	await settle()
func geometry_safe(g:Dictionary,mode:String)->bool:
	var placed:Dictionary={}
	for slot in Layout.SLOTS:
		if slot=="ÇALIM" and mode!="attack": continue
		var at:Vector2=g.centers[slot]
		var r:=Layout.outer(slot,float(g.radii[slot]))
		if not Layout.valid(at,r,g.safe,placed,g.radar): return false
		placed[slot]={"center":at,"radius":r}
	return true
func run()->void:
	Pref.reset_touch_layout()
	Pref.set_percent(100)
	var cleaned:=Pref.clean_layout({"handed":"unknown","items":{"ŞUT":{"position":Vector2(-2,8),"size":999,"alpha":-5},"not_a_control":{"size":100}}})
	check(cleaned.handed=="right" and cleaned.items.size()==1 and cleaned.items["ŞUT"].position==Vector2(0,1) and cleaned.items["ŞUT"].size==130 and cleaned.items["ŞUT"].alpha==35,"malformed persisted profile validated and clamped")
	for extent in [Vector2(1280,576),Vector2(1280,720)]:
		var safe:=Rect2(Vector2(38,12),extent-Vector2(76,27))
		var hs:=clampf(minf(safe.size.y/756,safe.size.x/1235),0.52,1.18)
		var ts:=clampf(minf(safe.size.y/756+0.04,safe.size.x/1120),0.52,1.12)
		for scale in [0.85,1.0,1.15]:
			var g:=Layout.resolve(safe,hs,ts,scale,Pref.clean_layout({}),"attack")
			var r:=Layout.outer("ÇALIM",g.radii["ÇALIM"])
			var occupied:Dictionary={}
			for slot in Layout.SLOTS:
				if slot!="ÇALIM": occupied[slot]={"center":g.centers[slot],"radius":Layout.outer(slot,g.radii[slot])}
			occupied["cancel"]={"center":g.cancel,"radius":g.cancel_radius}
			check(Layout.valid(g.centers["ÇALIM"],r,safe,occupied,g.radar),"new default skill ring avoids all existing circles/cancel/radar "+str(extent)+" "+str(scale))
	var old_profile:=Profile.current.duplicate(true)
	var old_career:=Career.current.duplicate(true)
	var old_session:=Career.session.duplicate(true)
	var menu=load("res://entry.tscn").instantiate()
	root.size=Vector2i(1280,576)
	root.add_child(menu)
	await settle()
	await click(menu.find_child("MenuSettings",true,false))
	await settle()
	await click(menu.find_child("OpenControlLayout",true,false))
	await settle()
	var editor:Control=menu.control_layout_editor
	check(editor.visible and not menu.settings_safe.visible and editor.preview.is_visible_in_tree(),"actual settings header opens dedicated editor")
	check(editor.preview.screen_rect.size.x>0 and editor.preview.geometry.centers.has("ÇALIM"),"actual live preview includes real skill geometry")
	await drag(editor,"ANALOG",Vector2(0.27,0.58),21)
	var saved:Dictionary=Pref.get_touch_layout()
	check(saved.items.has("ANALOG") and saved.items.ANALOG.has("position"),"actual finger drag persists analog position")
	await drag(editor,"ŞUT",Vector2(0.77,0.40),22)
	saved=Pref.get_touch_layout()
	check(editor.selected_slot=="ŞUT" and saved.items.has("ŞUT") and saved.items["ŞUT"].has("position"),"actual drag selects and persists shot")
	editor.size_slider.value=120
	editor.alpha_slider.value=60
	await settle()
	saved=Pref.get_touch_layout()
	check(saved.items["ŞUT"].size==120 and saved.items["ŞUT"].alpha==60,"individual size and alpha saved")
	check(is_equal_approx(float(editor.preview.geometry.alpha["ŞUT"]),0.6),"live preview alpha uses same shared geometry")
	# Every real attack slot can be selected, dragged and persisted, not
	# just the shot and joystick. Move a small amount in the same preview.
	for slot in ["ORTA","PAS","ARA PAS","DEPAR","TOPA KOŞ","ÇALIM"]:
		var at:=Layout.normalized(editor.preview.geometry.centers[slot],editor.preview.geometry.safe)
		await drag(editor,slot,(at+Vector2(0.02,-0.025)).clamp(Vector2.ZERO,Vector2.ONE),50+editor.preview.geometry.centers.keys().find(slot))
		check(Pref.get_touch_layout().items.has(slot) and Pref.get_touch_layout().items[slot].has("position"),"actual editor drag persists "+slot)
	var before_cancel:=Pref.get_touch_layout().duplicate(true)
	await drag(editor,"ŞUT",Vector2(0.12,0.33),23,true)
	check(Pref.get_touch_layout()==before_cancel and editor.profile==before_cancel,"canceled touch restores prior layout and never saves drag")
	editor.aspect_choice.select(1)
	editor.aspect_choice.item_selected.emit(1)
	await settle()
	check(editor.preview.extent==Vector2(1280,720) and geometry_safe(editor.preview.geometry,"attack"),"16:9 preview preserves safe collision-free geometry")
	editor.mode_choice.select(1)
	editor.mode_choice.item_selected.emit(1)
	await settle()
	await drag(editor,"PAS",Vector2(0.68,0.60),24)
	saved=Pref.get_touch_layout()
	check(saved.items.has("BASKI") and saved.items.BASKI.has("position") and saved.items.PAS==before_cancel.items.PAS,"defensive pressure gets independent contextual position")
	editor.size_slider.value=85
	editor.alpha_slider.value=75
	check(Pref.get_touch_layout().items.BASKI.size==85 and Pref.get_touch_layout().items.BASKI.alpha==75,"defensive action size/opacity persisted separately")
	for slot in ["ARA PAS","ŞUT"]:
		var at:=Layout.normalized(editor.preview.geometry.centers[slot],editor.preview.geometry.safe)
		await drag(editor,slot,(at+Vector2(-0.015,-0.015)).clamp(Vector2.ZERO,Vector2.ONE),65+editor.preview.geometry.centers.keys().find(slot))
		check(Pref.get_touch_layout().items.has(Layout.action_key(slot,"defense")),"actual editor drag persists "+Layout.action_key(slot,"defense"))
	editor.mode_choice.select(2)
	editor.mode_choice.item_selected.emit(2)
	await settle()
	var keeper_at:=Layout.normalized(editor.preview.geometry.centers["ŞUT"],editor.preview.geometry.safe)
	await drag(editor,"ŞUT",(keeper_at+Vector2(0.025,-0.02)).clamp(Vector2.ZERO,Vector2.ONE),73)
	check(Pref.get_touch_layout().items.has("KURTAR"),"actual keeper-specific save button can be moved")
	editor.mode_choice.select(1)
	editor.mode_choice.item_selected.emit(1)
	await settle()
	editor.handed.select(1)
	editor.handed.item_selected.emit(1)
	await settle()
	check(Pref.get_touch_layout().handed=="left" and geometry_safe(editor.preview.geometry,"defense"),"mirror preset moves layout and keeps safe controls")
	editor.handed.select(0)
	editor.handed.item_selected.emit(0)
	await settle()
	var desired:=Pref.get_touch_layout()
	await click(editor.find_child("CloseControlLayout",true,false))
	await settle()
	check(not editor.visible and menu.settings_safe.visible,"done closes editor to actual settings modal")
	await click(menu.find_child("CloseSettings",true,false))
	await settle()
	menu.queue_free()
	await settle()
	var match_scene=load("res://main.tscn").instantiate()
	root.add_child(match_scene)
	await settle()
	match_scene.set_physics_process(false)
	match_scene.restart=""
	match_scene.carrier=match_scene.user
	var h=match_scene.controls
	for extent in [Vector2(1280,576),Vector2(1280,720)]:
		h.size=extent
		h.inset=38
		h.safe_top=12
		h.safe_bottom=15
		h.layout()
		check(h.touch_layout_profile==desired and geometry_safe(h.touch_geometry,"attack"),"real match safe custom geometry "+str(extent))
		check(is_equal_approx(h.button_radius("ŞUT"),61.0*h.hud_scale*h.button_scale*1.2) and is_equal_approx(h.control_alpha("ŞUT"),0.6),"actual shot drawing and hitbox use saved per-control size/alpha")
		var all_actions:=true
		for slot in h.btns: all_actions=all_actions and h.action_at(h.btns[slot]*h.size)==slot
		check(all_actions and h.action_at(h.skill_button.get_center())=="ÇALIM","all actual moved attack circle hitboxes map their own actions")
		var analog:Vector2=h.analog_center()
		h.touch(31,analog,true)
		var move:=InputEventScreenDrag.new()
		move.index=31
		move.position=analog+Vector2(45,-25)
		move.relative=Vector2(45,-25)
		h._input(move)
		check(h.stick_id==31 and h.movement().length()>0.2,"actual custom analog receives directional finger")
		h.touch(32,h.skill_button.get_center(),true)
		h.touch(32,h.skill_button.get_center(),true)
		h.touch(32,h.skill_button.get_center(),false)
		check(h.actions==["ÇALIM"] and h.kick_heading(0).length()>0.2,"real owner skill presses once, preserves directional input, no PAS/ŞUT")
		h.touch(31,analog,false)
		h.clear_input()
		h.down_touch_ids.clear()
		h.blocked_touch_ids.clear()
	match_scene.carrier=match_scene.players[1]
	if match_scene.carrier==match_scene.user: match_scene.carrier=match_scene.players[2]
	h.sync_input_mode()
	var skill:Vector2=h.skill_button.get_center()
	h.touch(38,skill,true)
	h.touch(38,skill,false)
	check(not h.skill_available() and not h.actions.has("ÇALIM"),"teammate possession disables skill touch")
	h.clear_input()
	h.down_touch_ids.clear()
	h.blocked_touch_ids.clear()
	match_scene.carrier=match_scene.players[11]
	h.sync_input_mode()
	check(h.action_at(h.btns["PAS"]*h.size)=="BASKI" and is_equal_approx(h.button_radius("PAS"),56.0*h.hud_scale*h.button_scale*0.85) and is_equal_approx(h.control_alpha("PAS"),0.75),"custom defensive circle maps actual pressure hitbox")
	check(not h.skill_available() and h.action_at(h.chase_button.get_center())=="TOPA KOŞ","defensive chase remains separate; skill disabled")
	h.touch(39,skill,true)
	h.touch(39,skill,false)
	check(not h.actions.has("ÇALIM"),"opponent possession cannot queue skill")
	h.clear_input()
	h.down_touch_ids.clear()
	h.blocked_touch_ids.clear()
	match_scene.stop_play("Korner",0,Vector3(33.4,0,-51.5))
	h.touch(40,skill,true)
	h.touch(40,skill,false)
	check(not h.skill_available() and not h.actions.has("ÇALIM"),"set-piece touch cannot queue skill")
	h.clear_input()
	h.down_touch_ids.clear()
	h.blocked_touch_ids.clear()
	match_scene.restart=""
	match_scene.carrier=match_scene.user
	h.sync_input_mode()
	var shot:Vector2=h.btns["ŞUT"]*h.size
	h.touch(41,shot,true)
	h.size=Vector2(1100,600)
	await settle()
	h.touch(41,shot,false)
	check(h.shot_finger==-1 and h.actions.is_empty(),"layout resize quarantines held kick release")
	match_scene.queue_free()
	await settle()
	var reopened=load("res://entry.tscn").instantiate()
	root.add_child(reopened)
	await settle()
	await click(reopened.find_child("MenuSettings",true,false))
	await settle()
	await click(reopened.find_child("OpenControlLayout",true,false))
	await settle()
	check(reopened.control_layout_editor.profile==desired,"reopening actual editor restores saved layout")
	await click(reopened.find_child("ResetControlLayout",true,false))
	await settle()
	check(Pref.get_touch_layout()==Pref.clean_layout({}) and Pref.get_percent()==100,"reset restores default layout without changing global size")
	check(Profile.current==old_profile and Career.current==old_career and Career.session==old_session,"control layout never mutates career or profile")
	reopened.queue_free()
	await settle()
	print("CONTROL_LAYOUT_0153 ",checks-failures,"/",checks)
	quit(1 if failures or checks<25 else 0)
