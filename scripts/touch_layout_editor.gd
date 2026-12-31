extends ColorRect
## Standalone settings-only editor. Uses real match geometry and atlas; it
## does not instantiate a match or dispatch any gameplay actions.
signal closed
const Pref=preload("res://scripts/control_preferences.gd")
const Layout=preload("res://scripts/touch_layout.gd")
const Hud=preload("res://scripts/hud_primitives.gd")
const THEME=preload("res://assets/hud/menu_theme.tres")
const FONT=preload("res://assets/hud/fonts/Inter-Bold.ttf")
const ICONS={"ORTA":preload("res://assets/hud/cross.svg"),"PAS":preload("res://assets/hud/pass.svg"),"ARA PAS":preload("res://assets/hud/through.svg"),"DEPAR":preload("res://assets/hud/sprint.svg"),"ŞUT":preload("res://assets/hud/shot.svg"),"TOPA KOŞ":preload("res://assets/hud/chase.svg"),"ÇALIM":preload("res://assets/hud/skill.svg"),"BASKI":preload("res://assets/hud/press.svg"),"KAY":preload("res://assets/hud/slide.svg"),"MÜDAHALE":preload("res://assets/hud/tackle.svg"),"KURTAR":preload("res://assets/hud/save.svg")}

class Preview extends Control:
	signal chosen(slot:String)
	signal dragged(position:Vector2)
	signal drag_started
	signal drag_finished(cancelled:bool)
	var owner_editor:Control
	var active_id:=-2
	var drag_offset:=Vector2.ZERO
	var screen_rect:=Rect2()
	var geometry:Dictionary={}
	var visual_scale:=1.0
	var extent:=Vector2(1280,576)
	func _ready()->void:
		mouse_filter=Control.MOUSE_FILTER_STOP
		resized.connect(rebuild)
	func rebuild()->void:
		if size.x<=0 or size.y<=0 or owner_editor==null: return
		extent=Vector2(1280,720) if owner_editor.preview_aspect==1 else Vector2(1280,576)
		visual_scale=minf(size.x/extent.x,size.y/extent.y)
		screen_rect=Rect2((size-extent*visual_scale)*0.5,extent*visual_scale)
		var safe:Rect2=owner_editor.preview_safe_rect(extent)
		var hs:=clampf(minf(safe.size.y/756.0,safe.size.x/1235.0),0.52,1.18)
		var ts:=clampf(minf(safe.size.y/756.0+0.04,safe.size.x/1120.0),0.52,1.12)
		geometry=Layout.resolve(safe,hs,ts,owner_editor.global_scale,owner_editor.profile,owner_editor.mode)
		queue_redraw()
	func center(slot:String)->Vector2:
		return screen_rect.position+Vector2(geometry.centers[slot])*visual_scale
	func slot_at(pos:Vector2)->String:
		if geometry.is_empty(): return ""
		for slot in Layout.SLOTS:
			if slot=="ÇALIM" and owner_editor.mode!="attack": continue
			if pos.distance_to(center(slot))<=float(geometry.radii[slot])*visual_scale: return slot
		return ""
	func begin_drag(id:int,pos:Vector2)->void:
		if active_id!=-2: return
		var slot:=slot_at(pos)
		if slot=="": return
		active_id=id
		drag_offset=center(slot)-pos
		chosen.emit(slot)
		drag_started.emit()
	func move_drag(id:int,pos:Vector2)->void:
		if active_id!=id or geometry.is_empty(): return
		var local:=(pos+drag_offset-screen_rect.position)/visual_scale
		dragged.emit(Layout.normalized(local,geometry.safe))
	func end_drag(id:int,cancelled:bool)->void:
		if active_id!=id: return
		active_id=-2
		drag_finished.emit(cancelled)
	func _gui_input(event:InputEvent)->void:
		if event is InputEventScreenTouch:
			if event.canceled: end_drag(event.index,true)
			elif event.pressed: begin_drag(event.index,event.position)
			else: end_drag(event.index,false)
			accept_event()
		elif event is InputEventScreenDrag:
			move_drag(event.index,event.position)
			accept_event()
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: begin_drag(-1,event.position)
			else: end_drag(-1,false)
			accept_event()
		elif event is InputEventMouseMotion and active_id==-1:
			move_drag(-1,event.position)
			accept_event()
	func _draw()->void:
		if geometry.is_empty(): return
		draw_rect(screen_rect,Color("#254b39"))
		var field:=screen_rect.grow(-3.0*visual_scale)
		draw_rect(field,Color("#a0c4aa80"),false,maxf(1.0,visual_scale))
		draw_line(Vector2(field.get_center().x,field.position.y),Vector2(field.get_center().x,field.end.y),Color("#a0c4aa80"),1.0)
		draw_arc(field.get_center(),60*visual_scale,0,TAU,48,Color("#a0c4aa80"),1.0,true)
		var radar:=Rect2(screen_rect.position+Vector2(geometry.radar.position)*visual_scale,Vector2(geometry.radar.size)*visual_scale)
		draw_rect(radar,Color("#0b2534ae"))
		draw_rect(radar,Color("#7aabbb"),false,1.0)
		var top:=Rect2(screen_rect.position+Vector2(30,14)*visual_scale,Vector2(extent.x-60,78)*visual_scale)
		draw_rect(top,Color("#102335df"))
		draw_string(FONT,top.position+Vector2(16,31)*visual_scale,"MAÇ EKRANI  •  TUŞ YERLEŞİMİ",HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(10,roundi(18*visual_scale)),Color("#d8edf6"))
		for slot in Layout.SLOTS:
			if slot=="ÇALIM" and owner_editor.mode!="attack": continue
			var at:=center(slot)
			var r:=float(geometry.radii[slot])*visual_scale
			var tint:=Color(1,1,1,float(geometry.alpha[slot]))
			if slot=="ANALOG":
				draw_texture_rect_region(Hud.TEXTURE,Hud.centered(at,r*1.04),Hud.ANALOG,tint)
				draw_texture_rect_region(Hud.TEXTURE,Hud.centered(at,r*0.45),Hud.KNOB,tint)
			else:
				var key:=Layout.action_key(slot,owner_editor.mode)
				var enabled:bool=slot!="ORTA" or owner_editor.mode=="attack"
				draw_texture_rect_region(Hud.TEXTURE,Hud.centered(at,r*1.16),Hud.body_region("day",enabled,false),tint)
				if slot=="ŞUT" and owner_editor.mode=="attack": draw_texture_rect_region(Hud.TEXTURE,Hud.centered(at,r*1.16),Hud.SHOT_RING,tint)
				if slot=="DEPAR": draw_texture_rect_region(Hud.TEXTURE,Hud.centered(at,r*1.16),Hud.SPRINT_RING,tint)
				var extent_icon:=Vector2.ONE*r*0.86
				var icon_at:=at-Vector2(0,r*0.19)
				draw_texture_rect(ICONS[key],Rect2(icon_at-extent_icon*0.5,extent_icon),false,tint)
				var fs:=maxi(8,roundi(16*r/maxf(1.0,float(Layout.RADII[slot]))))
				var text_width:=FONT.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
				draw_string(FONT,at+Vector2(-text_width*0.5,r*0.56),key,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,tint)
			if owner_editor.selected_slot==slot: draw_arc(at,r*1.12,0,TAU,48,Color("#6df1ca"),2.0,true)

var preference_path:=Pref.FILE
var global_scale:=1.0
var profile:Dictionary={}
var drag_backup:Dictionary={}
var mode:="attack"
var preview_aspect:=0
var selected_slot:="ŞUT"
var preview:Preview
var selected_label:Label
var warning:Label
var size_slider:HSlider
var alpha_slider:HSlider
var size_value:Label
var alpha_value:Label
var handed:OptionButton
var mode_choice:OptionButton
var aspect_choice:OptionButton
var update_widgets:=false
var editor_margin:MarginContainer
var save_error:=false

func _ready()->void:
	name="TouchLayoutEditor"
	color=Color("#071322")
	theme=THEME
	mouse_filter=Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	editor_margin=margin
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,12)
	resized.connect(layout_editor_area)
	layout_editor_area()
	var frame:=VBoxContainer.new()
	frame.add_theme_constant_override("separation",6)
	margin.add_child(frame)
	var title:=HBoxContainer.new()
	frame.add_child(title)
	var heading:=Label.new()
	heading.text="TUŞ YERLEŞİMİ  •  Düzenleme"
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_theme_font_override("font",FONT)
	heading.add_theme_font_size_override("font_size",19)
	title.add_child(heading)
	var done:=Button.new()
	done.name="CloseControlLayout"
	done.text="BİTTİ"
	done.custom_minimum_size=Vector2(90,42)
	title.add_child(done)
	done.pressed.connect(close_editor)
	var options:=HBoxContainer.new()
	options.add_theme_constant_override("separation",7)
	frame.add_child(options)
	mode_choice=OptionButton.new()
	mode_choice.name="ControlLayoutMode"
	for x in ["Hücum","Savunma","Kaleci"]: mode_choice.add_item(x)
	options.add_child(mode_choice)
	mode_choice.item_selected.connect(func(i:int):
		cancel_drag()
		mode=["attack","defense","keeper"][i]
		if mode!="attack" and selected_slot=="ÇALIM": selected_slot="ŞUT"
		rebuild()
	)
	handed=OptionButton.new()
	handed.name="ControlLayoutHanded"
	handed.add_item("Standart")
	handed.add_item("Sol el")
	options.add_child(handed)
	handed.item_selected.connect(func(i:int):
		cancel_drag()
		var prior:Dictionary=profile.duplicate(true)
		var next_hand:="left" if i==1 else "right"
		if next_hand!=profile.handed:
			# Preserve custom positions when switching preset by mirroring
			# their normalized x coordinate as well as untouched defaults.
			for key in profile.items:
				if profile.items[key].has("position"):
					var pos:Vector2=profile.items[key].position
					pos.x=1.0-pos.x
					profile.items[key].position=pos
			profile.handed=next_hand
			persist(prior)
		rebuild()
	)
	aspect_choice=OptionButton.new()
	aspect_choice.name="ControlLayoutAspect"
	aspect_choice.add_item("20:9")
	aspect_choice.add_item("16:9")
	options.add_child(aspect_choice)
	aspect_choice.item_selected.connect(func(i:int):
		cancel_drag()
		preview_aspect=i
		rebuild()
	)
	var reset:=Button.new()
	reset.name="ResetControlLayout"
	reset.text="VARSAYILAN"
	options.add_child(reset)
	reset.pressed.connect(func():
		cancel_drag()
		save_error=Pref.reset_touch_layout(preference_path)!=OK
		if not save_error: profile=Pref.get_touch_layout(preference_path)
		rebuild()
	)
	preview=Preview.new()
	preview.name="ControlLayoutPreview"
	preview.owner_editor=self
	preview.size_flags_vertical=Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size.y=120
	frame.add_child(preview)
	preview.chosen.connect(func(slot:String): selected_slot=slot; refresh_widgets())
	preview.drag_started.connect(func(): drag_backup=profile.duplicate(true))
	preview.dragged.connect(func(pos:Vector2): set_item_field("position",pos); preview.rebuild(); refresh_warning())
	preview.drag_finished.connect(func(cancelled:bool):
		if cancelled: profile=drag_backup.duplicate(true)
		else:
			# Commit visible clamped/reflowed location, rather than an
			# impossible drag outside the preview's safe rectangle.
			set_item_field("position",Layout.normalized(preview.geometry.centers[selected_slot],preview.geometry.safe))
			persist(drag_backup)
		drag_backup.clear()
		rebuild()
	)
	var controls:=HBoxContainer.new()
	controls.add_theme_constant_override("separation",7)
	frame.add_child(controls)
	selected_label=Label.new()
	selected_label.custom_minimum_size.x=100
	selected_label.add_theme_font_override("font",FONT)
	controls.add_child(selected_label)
	var size_title:=Label.new()
	size_title.text="Boyut"
	controls.add_child(size_title)
	size_slider=HSlider.new()
	size_slider.name="IndividualControlSize"
	size_slider.min_value=Pref.LAYOUT_MIN_SIZE
	size_slider.max_value=Pref.LAYOUT_MAX_SIZE
	size_slider.step=5
	size_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls.add_child(size_slider)
	size_value=Label.new()
	controls.add_child(size_value)
	var alpha_title:=Label.new()
	alpha_title.text="Saydamlık"
	controls.add_child(alpha_title)
	alpha_slider=HSlider.new()
	alpha_slider.name="IndividualControlOpacity"
	alpha_slider.min_value=Pref.LAYOUT_MIN_ALPHA
	alpha_slider.max_value=Pref.LAYOUT_MAX_ALPHA
	alpha_slider.step=5
	alpha_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls.add_child(alpha_slider)
	alpha_value=Label.new()
	controls.add_child(alpha_value)
	size_slider.value_changed.connect(func(value:float): change_item("size",roundi(value)))
	alpha_slider.value_changed.connect(func(value:float): change_item("alpha",roundi(value)))
	warning=Label.new()
	warning.name="ControlLayoutWarning"
	warning.add_theme_font_size_override("font_size",13)
	warning.add_theme_color_override("font_color",Color("#ffd063"))
	frame.add_child(warning)
	hide()

func device_padding(extent:Vector2)->Vector4:
	if OS.get_name()!="Android": return Vector4.ZERO
	var screen:=DisplayServer.screen_get_size()
	var safe:=DisplayServer.get_display_safe_area()
	if screen.x<=0 or screen.y<=0 or safe.size.x<=0 or safe.size.y<=0: return Vector4.ZERO
	return Vector4(maxf(0,safe.position.x)*extent.x/screen.x,maxf(0,safe.position.y)*extent.y/screen.y,maxf(0,screen.x-safe.end.x)*extent.x/screen.x,maxf(0,screen.y-safe.end.y)*extent.y/screen.y)

func preview_safe_rect(extent:Vector2)->Rect2:
	var padding:=device_padding(extent)
	var horizontal:=maxf(30,maxf(padding.x,padding.z)+12)
	return Rect2(Vector2(horizontal,padding.y),Vector2(extent.x-horizontal*2,extent.y-padding.y-padding.w))

func layout_editor_area()->void:
	if not is_instance_valid(editor_margin): return
	var padding:=device_padding(size)
	var names:Array[String]=["left","top","right","bottom"]
	for i in range(4): editor_margin.add_theme_constant_override("margin_"+names[i],roundi(padding[i])+12)

func begin_editor(path:String)->void:
	save_error=false
	preference_path=path
	profile=Pref.get_touch_layout(path)
	global_scale=Pref.button_scale(path)
	mode="attack"
	selected_slot="ŞUT"
	preview_aspect=0 if get_viewport_rect().size.aspect()>1.95 else 1
	show()
	rebuild()
	preview.rebuild.call_deferred()

func set_item_field(field:String,value:Variant)->void:
	var key:=Layout.action_key(selected_slot,mode)
	if not profile.items.has(key): profile.items[key]={}
	profile.items[key][field]=value

func persist(prior:Dictionary)->void:
	save_error=Pref.set_touch_layout(profile,preference_path)!=OK
	if save_error: profile=prior.duplicate(true)

func change_item(field:String,value:Variant)->void:
	if update_widgets: return
	var prior:=profile.duplicate(true)
	set_item_field(field,value)
	persist(prior)
	rebuild()

func refresh_widgets()->void:
	update_widgets=true
	var item:=Layout.item_for(profile,selected_slot,mode)
	selected_label.text=Layout.action_key(selected_slot,mode)
	size_slider.set_value_no_signal(float(item.get("size",100)))
	alpha_slider.set_value_no_signal(float(item.get("alpha",100)))
	size_value.text="%%%d"%roundi(size_slider.value)
	alpha_value.text="%%%d"%roundi(alpha_slider.value)
	handed.select(1 if profile.handed=="left" else 0)
	aspect_choice.select(preview_aspect)
	mode_choice.select(["attack","defense","keeper"].find(mode))
	update_widgets=false

func refresh_warning()->void:
	if preview.geometry.is_empty(): return
	if save_error:
		warning.text="Ayar kaydedilemedi."
		return
	var notices:PackedStringArray=preview.geometry.warnings
	warning.text="Tuşu sürükle • Boyut ve saydamlık otomatik kaydedilir." if notices.is_empty() else notices[0]+(" • %d diğer düzeltme"%(notices.size()-1) if notices.size()>1 else "")

func rebuild()->void:
	if not is_instance_valid(preview): return
	preview.rebuild()
	refresh_widgets()
	refresh_warning()

func cancel_drag()->void:
	if preview.active_id!=-2: preview.end_drag(preview.active_id,true)

func close_editor()->void:
	cancel_drag()
	hide()
	closed.emit()

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and is_instance_valid(preview): cancel_drag()
