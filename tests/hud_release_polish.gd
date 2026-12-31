extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS HUD_RELEASE_POLISH ",label)
	else:
		failures+=1
		push_error("FAIL HUD_RELEASE_POLISH "+label)
func pointer(h,id:int,pos:Vector2)->void:
	for pressed in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=id
		e.position=pos
		e.pressed=pressed
		h._input(e)
func run()->void:
	Career.session={}
	Profile.current={}
	var entry=load("res://entry.tscn").instantiate()
	root.add_child(entry)
	await process_frame
	await process_frame
	var scroller:ScrollContainer=entry.find_child("MainMenuScroll",true,false)
	var guide:Button=entry.find_child("ControlGuide",true,false)
	var help:Label=entry.find_child("ControlGuideText",true,false)
	check(scroller!=null and scroller.horizontal_scroll_mode==ScrollContainer.SCROLL_MODE_DISABLED,"main menu uses vertical scroll without horizontal drift")
	check(not help.visible and not guide.is_visible_in_tree() and guide.custom_minimum_size.y>=48,"optional guide does not consume initial menu space")
	entry.open_settings()
	await process_frame
	await process_frame
	guide.pressed.emit()
	check(help.is_visible_in_tree() and help.text.contains("kayarak") and help.text.contains("ayakta") and help.text.contains("basılı tut"),"real guide clarifies contextual controls")
	guide.pressed.emit()
	check(not help.visible,"guide collapses")
	var menu_bg:ColorRect=entry.get_child(0)
	menu_bg.size=Vector2(1280,576)
	await process_frame
	await process_frame
	var lab:Button=entry.find_child("FirstTouchLab",true,false)
	var actual_list:VBoxContainer=entry.list
	entry.close_settings()
	await process_frame
	await process_frame
	check(scroller.get_global_rect().encloses(actual_list.get_global_rect()) and not lab.is_visible_in_tree(),"focused selector with guide/lab hidden fits standard 20:9 safe viewport")
	menu_bg.size=Vector2(1280,500)
	await process_frame
	await process_frame
	check(scroller.get_global_rect().encloses(actual_list.get_global_rect()),"compact menu also fits shorter 1280x500 viewport")
	entry.open_settings()
	await process_frame
	await process_frame
	var modal_scroll:ScrollContainer=entry.find_child("SettingsModalScroll",true,false)
	modal_scroll.ensure_control_visible(guide)
	await process_frame
	guide.pressed.emit()
	await process_frame
	await process_frame
	modal_scroll.ensure_control_visible(help)
	await process_frame
	check(modal_scroll.get_v_scroll_bar().max_value>modal_scroll.get_v_scroll_bar().page and modal_scroll.scroll_vertical>0,"expanded optional help scrolls when viewport is short")
	modal_scroll.scroll_vertical+=2
	await process_frame
	check(modal_scroll.get_global_rect().encloses(help.get_global_rect()),"expanded guide entirely visible after scroll")
	guide.pressed.emit()
	menu_bg.size=Vector2(900,460)
	await process_frame
	await process_frame
	var duration:OptionButton=entry.find_child("MatchDuration",true,false)
	var atmosphere:OptionButton=entry.find_child("MatchAtmosphere",true,false)
	check(duration.get_global_rect().position.y<atmosphere.get_global_rect().position.y,"narrow landscape stacks next-match settings")
	entry.queue_free()
	await process_frame
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var h=m.controls
	m.restart=""
	m.carrier=m.players[11]
	h.possession="Takımında" # deliberately stale previous frame string
	h._process(0.01)
	check(h.circle_caption("PAS",h.action_for("PAS"),false)=="BASKI" and h.circle_caption("ARA PAS",h.action_for("ARA PAS"),false)=="KAY" and h.circle_caption("ŞUT",h.action_for("ŞUT"),false)=="MÜDAHALE","defense captions from current live owner, not prior frame")
	h.toast_age=2.0
	check(h.live_notice(false)==h.DEFENSE_HELP,"first defensive transition shows concise contextual hint")
	h._process(2.7)
	check(h.live_notice(false)=="","defense hint auto-hides")
	m.carrier=m.players[1]
	check(h.circle_caption("PAS",h.action_for("PAS"),false)=="İSTE" and h.circle_caption("ARA PAS",h.action_for("ARA PAS"),false)=="KOŞU İSTE","teammate possession labels actual request controls")
	m.carrier=m.user
	check(h.circle_caption("PAS",h.action_for("PAS"),false)=="PAS","attack caption not stale")
	for dimensions in [Vector2(1280,576),Vector2(1280,720)]:
		h.size=dimensions
		h.inset=44
		h.safe_top=20
		h.safe_bottom=16
		for scale in [0.85,1.0,1.15]:
			h.button_scale=scale
			h.layout()
			var inside:=true
			for key in h.btns:
				var center:Vector2=h.btns[key]*h.size
				var outer:float=h.button_radius(key)*(1.07 if key=="ŞUT" else 1.01)+2.5
				inside=inside and center.x-outer>=h.inset and center.x+outer<=h.size.x-h.inset+0.01 and center.y+outer<=h.size.y-h.safe_bottom+0.01
			check(inside,"outer ring safe %.0f x %.0f, %d%%"%[dimensions.x,dimensions.y,roundi(scale*100)])
	var old={ "serial":1,"result":"goal","team":0,"distance_m":18.0,"speed_kmh":100.0}
	m.shot_summary=old
	h.update_presentation(0.01)
	check(h.summary_visible(),"original short goal strip shown")
	m.shot_summary={}
	h.update_presentation(0.01)
	check(not h.summary_visible() and h.last_summary.is_empty(),"rematch clears old goal summary")
	h.clear_actions()
	m.finished=true
	m.career_match=true
	m.on_field=false
	m.result_saved=true
	check(h.live_notice(false)=="SONUÇ KAYDEDİLDİ","finished career reports real save result")
	pointer(h,41,h.btns["ŞUT"]*h.size)
	check(h.actions.is_empty(),"no hidden shot control at full-time")
	pointer(h,42,h.finish_button().get_center())
	check(h.actions==["PAS"],"benched career can use explicit full-time button through existing result flow")
	h.clear_actions()
	m.result_saved=false
	check(h.live_notice(false).contains("KAYIT BAŞARISIZ"),"failed career save not portrayed as successful")
	m.career_match=false
	check(h.live_notice(false)=="MAÇ SONU","practice result uses plain full-time label")
	pointer(h,43,h.finish_button().get_center())
	check(h.actions==["PAS"],"practice rematch button uses existing PAS restart")
	m.queue_free()
	await process_frame
	print("HUD_RELEASE_POLISH %d/%d passed"%[checks-failures,checks])
	quit(failures)
