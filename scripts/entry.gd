extends Node
const SceneLoading=preload("res://scripts/scene_loading.gd")
const Profile=preload("res://scripts/profile.gd")
const TestSetup=preload("res://scripts/test_match_setup.gd")
const Career=preload("res://scripts/career.gd")
const Identity=preload("res://scripts/club_identity.gd")
const ControlPreferences=preload("res://scripts/control_preferences.gd")
const TouchLayoutEditor=preload("res://scripts/touch_layout_editor.gd")
const ScreenInsets=preload("res://scripts/screen_insets.gd")
const MatchDuration=preload("res://scripts/match_duration.gd")
const FirstTouchLab=preload("res://scripts/first_touch_lab.gd")
const DeviceProbe=preload("res://scripts/device_match_probe.gd")
const BroadcastTheme=preload("res://assets/hud/menu_theme.tres")
const Bold=preload("res://assets/hud/fonts/Inter-MenuBold.ttf")
const MENU_LOGO=preload("res://assets/hud/menu_logo.svg")
const BACKDROP_PATH:="res://assets/hud/menu_stadium.webp"
const TEXT:=Color("#f8fafc")
const MUTED:=Color("#a9b5c6")
const CYAN:=Color("#00e676")
const MINT:=Color("#15b981")
const ROLE_NAMES:={"ST":"Santrafor","LW":"Sol kanat","RW":"Sağ kanat","CM":"Orta saha","DM":"Ön libero","LB":"Sol bek","CB":"Stoper","RB":"Sağ bek","GK":"Kaleci"}

class SlotGlass extends PanelContainer:
	var occupied:=false
	func _ready()->void:
		resized.connect(queue_redraw)
	func _draw()->void:
		# Restrained edge accents echo the shield's cyan-to-mint palette;
		# ordinary canvas lines, not a screen blur or baked reference image.
		var left:=Color("#55d3f6c9") if occupied else Color("#487ba4a0")
		var right:=Color("#6df1cab6") if occupied else Color("#4d81949a")
		draw_line(Vector2(1.5,11.0),Vector2(1.5,size.y-11.0),left,2.5,true)
		draw_line(Vector2(size.x-1.5,11.0),Vector2(size.x-1.5,size.y-11.0),right,2.5,true)

var dialog:ConfirmationDialog
var status:=Label.new()
var settings_status:=Label.new()
# Keep the normal paths exactly as before; independent test fixtures can
# supply a separate base without ever writing to a user's real slots.
var profile_slot_base:=Profile.FILE
var career_slot_base:=Career.FILE
var preference_path:=ControlPreferences.FILE
var slot_column:VBoxContainer
var slot_cards:Dictionary={}
var slot_rows:Dictionary={}
var settings_columns:BoxContainer
var footer:BoxContainer
var header:PanelContainer
var logo:TextureRect
var list:VBoxContainer
var slot_wrap:MarginContainer
var compact_height:=64.0
var narrow:=false
# The main scene is solely a career selector. Preferences belong to one
# persistent modal tree; showing it never reparents or duplicates widgets.
var home_body:BoxContainer
var home_nav:GridContainer
var home_heading:Label
var home_slot:=0
var selected_home_slot:=0
var home_career_buttons:Array[Button]=[]
var home_cards:Array[Button]=[]
var menu_margin:MarginContainer
var menu_settings:PanelContainer
var settings_button:Button
var menu_fps:OptionButton
var menu_header_row:HBoxContainer
var settings_overlay:ColorRect
var settings_safe:MarginContainer
var settings_window:PanelContainer
var settings_content:VBoxContainer
var settings_scroll:ScrollContainer
var settings_fps_row:HBoxContainer
var settings_close_button:Button
var settings_status_row:VBoxContainer
var settings_open:=false
var control_layout_editor:Control
var control_layout_button:Button
var safe_relayout:Callable
var last_safe_padding:=Vector4.ZERO
var next_safe_area_us:=0


static func slot_path(base:String,n:int)->String:
	return base if n==1 else base.get_basename()+"_"+str(n)+".json"

func set_status(message:String)->void:
	var target:=settings_status if settings_open else status
	target.text=message
	target.visible=not message.is_empty()

func box(fill:Color,border:Color,radius:int=10,padding_x:float=10.0,padding_y:float=5.0)->StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left=padding_x
	style.content_margin_right=padding_x
	style.content_margin_top=padding_y
	style.content_margin_bottom=padding_y
	style.anti_aliasing=true
	return style

func glass(parent:Node,fill:Color,border:Color,radius:int=10,padding_x:float=10,padding_y:float=5)->PanelContainer:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",box(fill,border,radius,padding_x,padding_y))
	parent.add_child(panel)
	return panel

func text_label(parent:Node,content:String,font_size:int,color:Color=TEXT,strong:=false)->Label:
	var label:=Label.new()
	label.text=content
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	if strong: label.add_theme_font_override("font",Bold)
	parent.add_child(label)
	return label

func fit_label(label:Label)->void:
	label.clip_text=true
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func tune_button(button:BaseButton,primary:=false)->void:
	var control:=button as Control
	if not control: return
	button.add_theme_font_override("font",Bold)
	button.add_theme_font_size_override("font_size",15)
	button.add_theme_color_override("font_color",Color("#102b34") if primary else TEXT)
	button.add_theme_color_override("font_hover_color",Color("#102b34") if primary else Color.WHITE)
	button.add_theme_color_override("font_pressed_color",Color("#102b34") if primary else MINT)
	button.add_theme_color_override("font_focus_color",Color("#102b34") if primary else CYAN)
	var normal:=box(Color("#15b981") if primary else Color("#1c2938ed"),Color("#53e8b5") if primary else Color("#506274"),8,11,6)
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",box(Color("#8df6d2") if primary else Color("#1b3c53"),CYAN,8,11,6))
	button.add_theme_stylebox_override("pressed",box(Color("#44c8a4") if primary else Color("#10394b"),MINT,8,11,6))
	button.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,MINT,8,11,6))
	button.add_theme_stylebox_override("disabled",box(Color("#102332"),Color("#345262"),8,11,6))

func backdrop(bg:ColorRect)->void:
	var image:=TextureRect.new()
	image.name="MenuStadiumBackdrop"
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# The actual original stadium image is optional at development time.
	# No image is required for the menu to remain readable and functional.
	if ResourceLoader.exists(BACKDROP_PATH):
		image.texture=load(BACKDROP_PATH) as Texture2D
	if image.texture==null:
		var gradient:=Gradient.new()
		gradient.colors=PackedColorArray([Color("#152b47"),Color("#0a192b"),Color("#060d1b")])
		gradient.offsets=PackedFloat32Array([0.0,0.48,1.0])
		var fallback:=GradientTexture2D.new()
		fallback.gradient=gradient
		fallback.width=640
		fallback.height=360
		fallback.fill_from=Vector2(0,0)
		fallback.fill_to=Vector2(0.68,1.0)
		image.texture=fallback
	bg.add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade:=ColorRect.new()
	shade.name="MenuBackdropShade"
	shade.color=Color("#0711209b")
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bg.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready()->void:
	get_viewport().scaling_3d_scale=1.0
	ControlPreferences.apply_msaa(get_viewport(),ControlPreferences.get_msaa_2x(preference_path))
	ControlPreferences.apply_render_fps(ControlPreferences.get_render_fps(preference_path))
	var bg:=ColorRect.new()
	bg.color=Color("#071322")
	bg.theme=BroadcastTheme
	bg.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop(bg)
	var margin:=MarginContainer.new()
	menu_margin=margin
	bg.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll:=ScrollContainer.new()
	scroll.name="MainMenuScroll"
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var center:=CenterContainer.new()
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	list=VBoxContainer.new()
	list.name="CareerSelectionLayout"
	center.add_child(list)
	list.add_theme_constant_override("separation",6)
	header=glass(list,Color("#0f172aee"),Color("#506274"),12,12,5)
	header.name="CareerSelectionHeader"
	var head:=HBoxContainer.new()
	head.add_theme_constant_override("separation",10)
	menu_header_row=head
	header.add_child(head)
	logo=TextureRect.new()
	logo.name="FutbolShield"
	logo.texture=MENU_LOGO
	logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size=Vector2(48,48)
	logo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	head.add_child(logo)
	var brand:=VBoxContainer.new()
	brand.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	brand.add_theme_constant_override("separation",0)
	head.add_child(brand)
	var title:=text_label(brand,str(ProjectSettings.get_setting("application/config/brand_name","FUTBOL")),30,TEXT,true)
	fit_label(title)
	var subtitle:=text_label(brand,"EN DEĞERLİ OYUNCU  •  KARİYER",12,CYAN,true)
	fit_label(subtitle)
	var version:=text_label(head,ControlPreferences.version_label(),15,MINT,true)
	version.name="GameVersion"
	version.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var jump:=Button.new()
	jump.name="MenuSettings"
	jump.text="AYARLAR"
	jump.tooltip_text="Kontrol, hedef yardımı, maç, grafik ve test araçları"
	settings_button=jump
	jump.custom_minimum_size=Vector2(94,40)
	tune_button(jump)
	head.add_child(jump)
	var lan:=Button.new()
	lan.name="MenuLanMatch"
	lan.text="Wi-Fi 1v1"
	lan.custom_minimum_size=Vector2(92,40)
	tune_button(lan)
	lan.tooltip_text="Aynı ağda iki kişi, 11'e 11 takım maçı."
	lan.pressed.connect(func():
		DeviceProbe.benchmark_active=false
		SceneLoading.open(get_tree(),"res://lan_lobby.tscn")
	)
	head.add_child(lan)
	var choose_wrap:=MarginContainer.new()
	list.add_child(choose_wrap)
	var intro:=VBoxContainer.new()
	intro.add_theme_constant_override("separation",3)
	choose_wrap.add_child(intro)
	var choose:=text_label(intro,"KARİYERİM",27,TEXT,true)
	home_heading=choose
	choose.name="CareerSelectionTitle"
	choose.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	choose.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var hint:=text_label(intro,"Kaldığın yerden devam et veya yeni futbolcunu oluştur.",14,MUTED)
	hint.name="CareerSelectionHint"
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	fit_label(hint)
	home_body=BoxContainer.new()
	home_body.name="HomeDashboard"
	home_body.add_theme_constant_override("separation",14)
	list.add_child(home_body)
	slot_wrap=MarginContainer.new()
	slot_wrap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	home_body.add_child(slot_wrap)
	slot_column=VBoxContainer.new()
	slot_column.name="CareerSlotCards"
	slot_column.add_theme_constant_override("separation",7)
	slot_wrap.add_child(slot_column)
	for i in range(1,4):
		build_slot(i)
	build_home_navigation()
	refresh_home_selection()
	list.add_child(status)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color",Color("#ffd1b6"))
	set_status("")
	build_settings_overlay(bg)
	build_settings_controls()
	jump.pressed.connect(open_settings)
	var relayout:=func():
		var padding:=ScreenInsets.live_padding(bg.size,Vector4(24,12,24,12),Vector4(12,8,12,8))
		last_safe_padding=padding
		for side in ["left","top","right","bottom"]:
			margin.add_theme_constant_override("margin_"+side,roundi(padding[["left","top","right","bottom"].find(side)]))
		var usable:=maxf(300.0,bg.size.x-padding.x-padding.z-14.0)
		list.custom_minimum_size.x=minf(1120.0,usable)
		var card_margin:=0
		slot_wrap.add_theme_constant_override("margin_left",card_margin)
		slot_wrap.add_theme_constant_override("margin_right",card_margin)
		home_body.vertical=usable<880.0
		home_nav.columns=3 if home_body.vertical else 2
		home_nav.custom_minimum_size.x=0 if home_body.vertical else clampf(usable*0.36,310.0,460.0)
		narrow=usable<880.0
		for card in home_cards: card.custom_minimum_size.y=76 if bg.size.y<650.0 else 94
		compact_height=clampf(0.17*bg.size.y-6.0,72.0,120.0)
		var roomy:=bg.size.y>=650
		var roomy_space:=clampf((bg.size.y-650.0)/106.0,0.0,1.0)
		center.size_flags_vertical=Control.SIZE_EXPAND_FILL
		choose_wrap.add_theme_constant_override("margin_top",roundi(16.0*roomy_space))
		choose_wrap.add_theme_constant_override("margin_bottom",roundi(14.0*roomy_space))
		slot_wrap.add_theme_constant_override("margin_bottom",roundi(12.0*roomy_space))
		list.add_theme_constant_override("separation",12 if roomy else 9)
		slot_column.add_theme_constant_override("separation",10 if roomy else 7)
		header.custom_minimum_size.y=83 if roomy else 58
		logo.custom_minimum_size=Vector2.ONE*(62 if roomy else 45)
		choose.add_theme_font_size_override("font_size",32 if roomy else 26)
		layout_settings(bg.size,padding)
		for i in slot_cards:
			slot_cards[i].custom_minimum_size.y=compact_height
			slot_rows[i].vertical=narrow
	bg.resized.connect(relayout)
	safe_relayout=relayout
	relayout.call()
	set_process(OS.get_name()=="Android")

# Dedicated settings modal. There are no hidden duplicates on the main menu.
# Home shortcuts invoke the existing real screen routes. A selected occupied
# slot is required for career-only links; no dummy XP/ratings or services.
func refresh_home_selection()->void:
	home_slot=0
	if selected_home_slot>0 and not Profile.load_saved(slot_path(profile_slot_base,selected_home_slot)).is_empty():
		home_slot=selected_home_slot
	for i in range(1,4):
		if home_slot>0: break
		if not Profile.load_saved(slot_path(profile_slot_base,i)).is_empty():
			home_slot=i
			break
	for button in home_career_buttons:
		button.disabled=home_slot==0
		button.tooltip_text="Önce bir kariyer oluştur." if home_slot==0 else "%02d. kayıt için aç"%home_slot
		button.modulate=Color(1,1,1,0.48) if home_slot==0 else Color.WHITE
	for i in slot_cards:
		var panel:PanelContainer=slot_cards[i]
		var occupied:=not Profile.load_saved(slot_path(profile_slot_base,i)).is_empty()
		if i==home_slot:
			panel.add_theme_stylebox_override("panel",box(Color("#183b33ed"),Color("#15b981"),12,10,5))
		else:
			panel.add_theme_stylebox_override("panel",box(Color("#1c2938ed") if occupied else Color("#0f172ae0"),Color("#506274"),12,10,5))

func select_home_slot(i:int)->void:
	if settings_open or is_instance_valid(dialog): return
	if Profile.load_saved(slot_path(profile_slot_base,i)).is_empty(): return
	selected_home_slot=i
	refresh_home_selection()

func home_career_link(section:String)->void:
	if home_slot!=0: open_slot(home_slot,section)

func home_settings_link(target:String,expand:=false)->void:
	open_settings()
	if not settings_open: return
	var button:=settings_overlay.find_child(target,true,false) as Button
	if button==null: return
	if expand:
		var panel_name:="TestMatchForm" if target=="CustomTestMatch" else "ControlGuideText"
		var panel:=settings_overlay.find_child(panel_name,true,false) as Control
		if panel!=null and not panel.visible: button.pressed.emit()
	settings_scroll.ensure_control_visible.call_deferred(button)
	button.grab_focus()

func add_home_card(title:String,subtitle:String,node_name:String,callback:Callable,career_only:=false)->void:
	var button:=Button.new()
	button.name=node_name
	button.text=""
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size=Vector2(145,76)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.size_flags_vertical=Control.SIZE_EXPAND_FILL
	button.tooltip_text=title+" • "+subtitle
	tune_button(button)
	button.add_theme_font_size_override("font_size",15)
	button.pressed.connect(callback)
	home_nav.add_child(button)
	var content:=HBoxContainer.new()
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation",8)
	button.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left=10; content.offset_right=-10
	var icon:=TextureRect.new()
	icon.texture=load("res://assets/hud/"+str({"HomeTraining":"home_training","HomeJournal":"home_journal","HomeLan":"home_lan","HomeTest":"home_test","HomeControls":"home_controls","HomeSettings":"home_settings"}[node_name])+".svg")
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(32,32)
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	content.add_child(icon)
	var words:=VBoxContainer.new()
	words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	content.add_child(words)
	var heading:=text_label(words,title,14,TEXT,true)
	heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var sub:=text_label(words,subtitle,11,MUTED)
	sub.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sub.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	home_cards.append(button)
	if career_only: home_career_buttons.append(button)

func build_home_navigation()->void:
	home_nav=GridContainer.new()
	home_nav.name="HomeNavigation"
	home_nav.columns=2
	home_nav.add_theme_constant_override("h_separation",9)
	home_nav.add_theme_constant_override("v_separation",9)
	home_body.add_child(home_nav)
	add_home_card("HAFTALIK ANTRENMAN","Gelişim ve saha çalışması","HomeTraining",home_career_link.bind("training"),true)
	add_home_card("KARİYER GÜNLÜĞÜ","Sezon ve maç geçmişi","HomeJournal",home_career_link.bind("journey"),true)
	add_home_card("WI-FI 1v1","Yerel ağda karşılaş","HomeLan",func():
		DeviceProbe.benchmark_active=false
		SceneLoading.open(get_tree(),"res://lan_lobby.tscn"))
	add_home_card("ÖZEL TEST MAÇI","Kayıtsız maç kur","HomeTest",home_settings_link.bind("CustomTestMatch",true))
	add_home_card("KONTROLLER","Dokunmatik rehber","HomeControls",home_settings_link.bind("ControlGuide",true))
	add_home_card("AYARLAR","Grafik ve oyun tercihi","HomeSettings",open_settings)

func build_settings_overlay(bg:Control)->void:
	settings_overlay=ColorRect.new()
	settings_overlay.name="SettingsOverlay"
	settings_overlay.color=Color("#020a13d9")
	settings_overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	bg.add_child(settings_overlay)
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_safe=MarginContainer.new()
	settings_safe.mouse_filter=Control.MOUSE_FILTER_IGNORE
	settings_overlay.add_child(settings_safe)
	settings_safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	settings_safe.add_child(center)
	settings_window=glass(center,Color("#0c1e30"),Color("#55afcd"),16,18,12)
	settings_window.name="SettingsModal"
	var frame:=VBoxContainer.new()
	frame.add_theme_constant_override("separation",9)
	settings_window.add_child(frame)
	var heading:=HBoxContainer.new()
	frame.add_child(heading)
	var title:=text_label(heading,"AYARLAR",24,CYAN,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	settings_close_button=Button.new()
	settings_close_button.name="CloseSettings"
	settings_close_button.text="KAPAT"
	settings_close_button.custom_minimum_size=Vector2(110,44)
	tune_button(settings_close_button,true)
	heading.add_child(settings_close_button)
	settings_close_button.pressed.connect(close_settings)
	control_layout_button=Button.new()
	control_layout_button.name="OpenControlLayout"
	control_layout_button.text="TUŞ YERLEŞİMİ"
	control_layout_button.custom_minimum_size=Vector2(132,44)
	tune_button(control_layout_button)
	heading.add_child(control_layout_button)
	heading.move_child(control_layout_button,1)
	control_layout_button.pressed.connect(open_control_layout)
	var hint:=text_label(frame,"Değişiklikler otomatik kaydedilir. Kariyerin etkilenmez.",13,MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var scroll:=ScrollContainer.new()
	scroll.name="SettingsModalScroll"
	settings_scroll=scroll
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.follow_focus=true
	frame.add_child(scroll)
	settings_content=VBoxContainer.new()
	settings_content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	settings_content.add_theme_constant_override("separation",7)
	scroll.add_child(settings_content)
	settings_status_row=VBoxContainer.new()
	frame.add_child(settings_status_row)
	settings_status_row.add_child(settings_status)
	settings_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	settings_status.add_theme_color_override("font_color",Color("#ffd1b6"))
	settings_status.hide()
	control_layout_editor=TouchLayoutEditor.new()
	settings_overlay.add_child(control_layout_editor)
	control_layout_editor.closed.connect(func(): settings_safe.show(); control_layout_button.grab_focus())
	settings_overlay.hide()

func settings_section(parent:Node,heading:String,node_name:String)->VBoxContainer:
	var panel:=glass(parent,Color("#10263bef"),Color("#375b72"),10,13,11)
	panel.name=node_name
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",6)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_child(content)
	text_label(content,heading,15,CYAN,true)
	return content

func set_assist_setting(index:int,kind:String,choice:OptionButton)->void:
	var result:=ControlPreferences.set_assist(kind,choice.get_item_id(index),preference_path)
	if result!=OK:
		choice.select(ControlPreferences.get_assist(kind,preference_path))
	set_status("Yardım düzeyi kaydedilemedi." if result!=OK else "")

func build_settings_controls()->void:
	menu_settings=glass(settings_content,Color.TRANSPARENT,Color.TRANSPARENT,0,0,0)
	menu_settings.name="MenuSettingsPanel"
	settings_columns=BoxContainer.new()
	settings_columns.add_theme_constant_override("separation",12)
	menu_settings.add_child(settings_columns)
	var left:=VBoxContainer.new()
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation",12)
	settings_columns.add_child(left)
	var right:=VBoxContainer.new()
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation",12)
	settings_columns.add_child(right)
	var controls:=settings_section(left,"KONTROLLER","SettingsControls")
	var options:=HBoxContainer.new()
	options.add_theme_constant_override("separation",7)
	controls.add_child(options)
	text_label(options,"Tuş boyutu",14,MUTED,true)
	var slider:=HSlider.new()
	slider.name="TouchButtonSize"
	slider.min_value=ControlPreferences.MIN_PERCENT
	slider.max_value=ControlPreferences.MAX_PERCENT
	slider.step=5
	slider.value=ControlPreferences.get_percent(preference_path)
	slider.custom_minimum_size=Vector2(90,40)
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	options.add_child(slider)
	var value_label:=text_label(options,"%%%d"%roundi(slider.value),14,MINT,true)
	value_label.name="TouchButtonPercent"
	value_label.custom_minimum_size.x=45
	slider.value_changed.connect(func(value:float):
		var result:=ControlPreferences.set_percent(roundi(value),preference_path)
		if result!=OK: slider.set_value_no_signal(ControlPreferences.get_percent(preference_path))
		value_label.text="%%%d"%roundi(slider.value)
		set_status("Kontrol ayarı kaydedilemedi." if result!=OK else "")
	)
	var feel_row:=HBoxContainer.new()
	feel_row.add_theme_constant_override("separation",7)
	controls.add_child(feel_row)
	text_label(feel_row,"Oynanış hissi",14,MUTED,true)
	var selected:=OptionButton.new()
	selected.name="FeelPreset"
	selected.custom_minimum_size=Vector2(120,40)
	selected.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for preset in ControlPreferences.PRESETS: selected.add_item(preset)
	selected.select(ControlPreferences.PRESETS.find(ControlPreferences.get_preset(preference_path)))
	tune_button(selected)
	feel_row.add_child(selected)
	selected.item_selected.connect(func(index:int):
		var result:=ControlPreferences.set_preset(ControlPreferences.PRESETS[index],preference_path)
		if result!=OK: selected.select(ControlPreferences.PRESETS.find(ControlPreferences.get_preset(preference_path)))
		set_status("Kontrol ayarı kaydedilemedi." if result!=OK else "")
	)
	var assists:=settings_section(left,"HEDEF YARDIMI","SettingsAssists")
	var assist_hint:=text_label(assists,"Pas, orta ve şut için ayrı yardım düzeyi. Kapalı: yön tamamen sende.",12,MUTED)
	assist_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var assist_names:={"pass":"PAS","cross":"ORTA","shot":"ŞUT"}
	var assist_nodes:={"pass":"PassAssist","cross":"CrossAssist","shot":"ShotAssist"}
	for kind in ControlPreferences.ASSIST_KEYS:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",7)
		assists.add_child(row)
		var label:=text_label(row,assist_names[kind],14,MUTED,true)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var choice:=OptionButton.new()
		choice.name=assist_nodes[kind]
		choice.custom_minimum_size=Vector2(126,44)
		choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		choice.tooltip_text="Kapalı: yardım yok. Az ve Normal: sınırlı hedef yardımı. Otomatik: şutta kale hedefi." if kind=="shot" else "Kapalı: yardım yok. Az ve Normal: sınırlı yardım. Otomatik: yön ve güç ile takım arkadaşına kilitlenir."
		for level in range(ControlPreferences.assist_max(kind)+1):
			choice.add_item(ControlPreferences.ASSIST_LABELS[level],level)
		choice.select(ControlPreferences.get_assist(kind,preference_path))
		tune_button(choice)
		row.add_child(choice)
		choice.item_selected.connect(set_assist_setting.bind(kind,choice))
	var match_options:=settings_section(right,"MAÇ","SettingsMatch")
	var duration_row:=HBoxContainer.new()
	duration_row.add_theme_constant_override("separation",7)
	match_options.add_child(duration_row)
	text_label(duration_row,"Maç süresi",14,MUTED,true)
	var duration_choice:=OptionButton.new()
	duration_choice.name="MatchDuration"
	duration_choice.custom_minimum_size=Vector2(128,40)
	duration_choice.tooltip_text="90 futbol dakikasına karşılık aktif maç süresi"
	duration_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for minutes in MatchDuration.OPTIONS_MINUTES: duration_choice.add_item("%d dk aktif"%minutes,minutes)
	duration_choice.select(MatchDuration.OPTIONS_MINUTES.find(ControlPreferences.get_match_minutes(preference_path)))
	tune_button(duration_choice)
	duration_row.add_child(duration_choice)
	duration_choice.item_selected.connect(func(index:int):
		var result:=ControlPreferences.set_match_minutes(duration_choice.get_item_id(index),preference_path)
		if result!=OK: duration_choice.select(MatchDuration.OPTIONS_MINUTES.find(ControlPreferences.get_match_minutes(preference_path)))
		set_status("Maç süresi kaydedilemedi." if result!=OK else "")
	)
	var atmosphere_row:=HBoxContainer.new()
	atmosphere_row.add_theme_constant_override("separation",7)
	match_options.add_child(atmosphere_row)
	text_label(atmosphere_row,"Atmosfer",14,MUTED,true)
	var atmosphere_choice:=OptionButton.new()
	atmosphere_choice.name="MatchAtmosphere"
	atmosphere_choice.custom_minimum_size=Vector2(128,40)
	atmosphere_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for atmosphere_label_text in ControlPreferences.ATMOSPHERE_LABELS: atmosphere_choice.add_item(atmosphere_label_text)
	atmosphere_choice.select(ControlPreferences.ATMOSPHERE_MODES.find(ControlPreferences.get_atmosphere(preference_path)))
	tune_button(atmosphere_choice)
	atmosphere_row.add_child(atmosphere_choice)
	atmosphere_choice.item_selected.connect(func(index:int):
		var result:=ControlPreferences.set_atmosphere(ControlPreferences.ATMOSPHERE_MODES[index],preference_path)
		if result!=OK: atmosphere_choice.select(ControlPreferences.ATMOSPHERE_MODES.find(ControlPreferences.get_atmosphere(preference_path)))
		set_status("Stadyum atmosferi kaydedilemedi." if result!=OK else "")
	)
	var camera_row:=HBoxContainer.new()
	camera_row.add_theme_constant_override("separation",7)
	match_options.add_child(camera_row)
	text_label(camera_row,"Maç kamerası",14,MUTED,true)
	var camera_choice:=OptionButton.new()
	camera_choice.name="MatchCameraMode"
	camera_choice.custom_minimum_size=Vector2(120,40)
	camera_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	camera_choice.tooltip_text="Sonraki maçın varsayılan kamerası. Maç içinde üst kamera düğmesiyle geçici değiştirebilirsin."
	for camera_label in ControlPreferences.CAMERA_MODES: camera_choice.add_item(camera_label)
	camera_choice.select(ControlPreferences.get_camera_mode(preference_path))
	tune_button(camera_choice)
	camera_row.add_child(camera_choice)
	camera_choice.item_selected.connect(func(index:int):
		var result:=ControlPreferences.set_camera_mode(index,preference_path)
		if result!=OK: camera_choice.select(ControlPreferences.get_camera_mode(preference_path))
		set_status("Kamera ayarı kaydedilemedi." if result!=OK else "")
	)
	var graphics:=settings_section(right,"GRAFİK VE PERFORMANS","SettingsGraphics")
	settings_fps_row=HBoxContainer.new()
	settings_fps_row.add_theme_constant_override("separation",7)
	graphics.add_child(settings_fps_row)
	var fps_title:=text_label(settings_fps_row,"FPS üst sınırı",14,MUTED,true)
	fps_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var fps_choice:=OptionButton.new()
	fps_choice.name="RenderFPSLimit"
	menu_fps=fps_choice
	fps_choice.custom_minimum_size=Vector2(112,40)
	fps_choice.tooltip_text="Çizim FPS üst sınırı. Gerçek FPS, ekran yenileme hızı, ısınma ve donanıma bağlıdır. Fizik adımı değişmez."
	for fps in ControlPreferences.RENDER_FPS_OPTIONS:
		fps_choice.add_item("FPS: %d"%fps,fps)
	fps_choice.select(ControlPreferences.RENDER_FPS_OPTIONS.find(ControlPreferences.get_render_fps(preference_path)))
	tune_button(fps_choice)
	fps_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	settings_fps_row.add_child(fps_choice)
	fps_choice.item_selected.connect(func(index:int):
		var fps:=fps_choice.get_item_id(index)
		if ControlPreferences.set_render_fps(fps,preference_path)==OK:
			ControlPreferences.apply_render_fps(fps)
			set_status("")
		else:
			fps_choice.select(ControlPreferences.RENDER_FPS_OPTIONS.find(ControlPreferences.get_render_fps(preference_path)))
			set_status("FPS ayarı kaydedilemedi.")
	)
	var quality:=CheckButton.new()
	quality.name="GraphicsMSAA2x"
	quality.text="2× MSAA • FPS düşebilir"
	quality.tooltip_text="Deneysel kenar yumuşatma; yüksek FPS için kapalı önerilir."
	quality.custom_minimum_size.y=40
	quality.add_theme_font_override("font",Bold)
	quality.add_theme_color_override("font_color",TEXT)
	quality.set_pressed_no_signal(ControlPreferences.get_msaa_2x(preference_path))
	graphics.add_child(quality)
	quality.toggled.connect(func(enabled:bool):
		if ControlPreferences.set_msaa_2x(enabled,preference_path)==OK:
			ControlPreferences.apply_msaa(get_viewport(),enabled)
			set_status("")
		else:
			quality.set_pressed_no_signal(ControlPreferences.get_msaa_2x(preference_path))
			set_status("Grafik ayarı kaydedilemedi.")
	)
	var adaptive:=CheckButton.new()
	adaptive.name="AdaptiveGraphics"
	adaptive.text="Uyarlanır 3B kalite"
	adaptive.tooltip_text="İsteğe bağlı: FPS hedefini değiştirmeden gerekirse MSAA ve 3B çözünürlüğü azaltır."
	adaptive.custom_minimum_size.y=40
	adaptive.set_pressed_no_signal(ControlPreferences.get_adaptive_graphics(preference_path))
	graphics.add_child(adaptive)
	adaptive.toggled.connect(func(enabled:bool):
		if ControlPreferences.set_adaptive_graphics(enabled,preference_path)!=OK:
			adaptive.set_pressed_no_signal(ControlPreferences.get_adaptive_graphics(preference_path))
			set_status("Grafik ayarı kaydedilemedi.")
		else: set_status("")
	)
	var benchmark:=Button.new()
	benchmark.name="DeviceFPSBenchmark"
	benchmark.text="FPS TEST MAÇI"
	benchmark.tooltip_text="Kayıtsız tam maç; aynı oturumda 60/90/120 seç ve her hedefte maçı bitir. Sonuçlar karşılaştırılır."
	benchmark.custom_minimum_size.y=44
	tune_button(benchmark)
	graphics.add_child(benchmark)
	benchmark.pressed.connect(open_device_benchmark)
	var info:=text_label(graphics,"Gerçek FPS cihazına ve ısınmaya bağlıdır. Fizik adımı değişmez.",12,MUTED)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var tools:=settings_section(right,"YARDIM VE TEST","SettingsTools")
	footer=BoxContainer.new()
	footer.add_theme_constant_override("separation",10)
	tools.add_child(footer)
	footer.vertical=true
	var guide:=Button.new()
	guide.name="ControlGuide"
	guide.text="KONTROL REHBERİ"
	guide.custom_minimum_size.y=48
	guide.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tune_button(guide)
	footer.add_child(guide)
	var laboratory:=Button.new()
	laboratory.name="FirstTouchLab"
	laboratory.text="İlk Dokunuş Laboratuvarı\nDeneysel / Kayıtsız"
	laboratory.custom_minimum_size.y=54
	laboratory.tooltip_text="Kariyere kayıt yapmadan deneysel ilk dokunuş maçını aç"
	laboratory.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	laboratory.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tune_button(laboratory)
	laboratory.add_theme_color_override("font_color",Color("#ffe4a0"))
	footer.add_child(laboratory)
	laboratory.pressed.connect(open_first_touch_lab)
	build_test_setup(tools)
	var guide_text:=text_label(tools,"PAS: kısa normal, uzun sert; yukarı havadan, çapraz yukarı havadan ara, yana dış ayak; savunma üçte birinde aşağı uzaklaştır. ARA PAS: tut/bırak; yukarı havadan ara. ORTA: tut/kaydır/bırak. ŞUT: aşağı plase, yana dış ayak, çapraz yukarı aşırtma; yukarı kısa sert, %82 üstü güçlü şut (uzun hazırlık). Havadan uygun temas: kafa/vole/yarım vole/röveşata. Güç futbolcunun altında.\nSavunma: KAY (kayarak), MÜDAHALE (ayakta), BASKI (basılı tut). Topsuz: TOPA KOŞ (tut), joystick öncelikli; İSTE pas, KOŞU İSTE derin pas.\nDuran top: yön/temas seç, VUR tut/bırak.\nEDO bağımsız kariyer simülasyonudur; kulüplerle resmî bağlantısı yoktur.",15,MUTED)
	guide_text.name="ControlGuideText"
	guide_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	guide_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	guide_text.hide()
	guide.pressed.connect(func(): guide_text.visible=not guide_text.visible)

func build_test_setup(parent:VBoxContainer)->void:
	var button:=Button.new()
	button.name="CustomTestMatch"
	button.text="ÖZEL TEST MAÇI"
	button.custom_minimum_size.y=48
	tune_button(button,true)
	parent.add_child(button)
	var form:=VBoxContainer.new()
	form.name="TestMatchForm"
	form.hide()
	parent.add_child(form)
	button.pressed.connect(func(): form.visible=not form.visible)
	var values:=TestSetup.defaults()
	var selects:Dictionary={"role":Profile.ROLES,"foot":["Sağ","Sol"],"own_formation":TestSetup.FORMATIONS,"enemy_formation":TestSetup.FORMATIONS,"difficulty":TestSetup.DIFFICULTIES,"weather":TestSetup.WEATHER,"minutes":[4,6,8]}
	var captions:Dictionary={"role":"Mevki","ovr":"Oyuncu gücü (OVR)","age":"Yaş","height":"Boy (cm)","weight":"Kilo (kg)","foot":"Baskın ayak","weak_foot":"Zayıf ayak (1–5)","own_formation":"Takım dizilişi","enemy_formation":"Rakip dizilişi","difficulty":"Zorluk","own_rating":"Takım gücü","enemy_rating":"Rakip gücü","own_gk":"Takım kalecisi","enemy_gk":"Rakip kalecisi","weather":"Hava","minutes":"Gerçek maç süresi (dk)"}
	for key in values:
		var row:=HBoxContainer.new()
		form.add_child(row)
		var label:=text_label(row,captions[key],14,MUTED)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if selects.has(key):
			var choice:=OptionButton.new()
			for item in selects[key]: choice.add_item(str(item))
			choice.select(selects[key].find(values[key]))
			choice.custom_minimum_size=Vector2(130,40)
			row.add_child(choice)
			var selected_key:String=key
			choice.item_selected.connect(func(i:int): values[selected_key]=selects[selected_key][i])
		else:
			var spin:=SpinBox.new()
			var bounds:Vector2i={"age":Vector2i(16,40),"height":Vector2i(155,200),"weight":Vector2i(48,100),"weak_foot":Vector2i(1,5)}.get(key,Vector2i(40,99))
			spin.min_value=bounds.x
			spin.max_value=bounds.y
			spin.value=values[key]
			spin.custom_minimum_size=Vector2(115,40)
			row.add_child(spin)
			var numeric_key:String=key
			spin.value_changed.connect(func(n:float): values[numeric_key]=roundi(n))
	var start:=Button.new()
	start.name="LaunchCustomTestMatch"
	start.text="KAYITSIZ MAÇI BAŞLAT"
	start.custom_minimum_size.y=48
	tune_button(start,true)
	form.add_child(start)
	start.pressed.connect(func():
		if get_tree().get_first_node_in_group("scene_loading_overlay")!=null: return
		FirstTouchLab.clear()
		DeviceProbe.benchmark_active=false
		TestSetup.arm(values)
		if SceneLoading.open(get_tree(),"res://main.tscn")!=OK:
			TestSetup.clear()
			set_status("Özel test maçı açılamadı.")
	)

func layout_settings(extent:Vector2,padding:Vector4)->void:
	if not is_instance_valid(settings_window): return
	var sides:Array[String]=["left","top","right","bottom"]
	for i in sides.size():
		settings_safe.add_theme_constant_override("margin_"+sides[i],roundi(padding[i]))
	var window_width:=minf(1000.0,maxf(300.0,extent.x-padding.x-padding.z-18.0))
	settings_window.custom_minimum_size=Vector2(window_width,minf(510.0,maxf(240.0,extent.y-padding.y-padding.w-12.0)))
	if is_instance_valid(settings_columns):
		settings_columns.vertical=window_width<780.0

func open_settings()->void:
	if settings_open or is_instance_valid(dialog) or get_tree().get_first_node_in_group("scene_loading_overlay")!=null: return
	settings_open=true
	settings_status.text=""
	settings_status.hide()
	settings_safe.show()
	settings_scroll.scroll_vertical=0
	menu_margin.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_DISABLED
	menu_margin.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	settings_overlay.show()
	settings_close_button.grab_focus()

func open_control_layout()->void:
	if not settings_open or not is_instance_valid(control_layout_editor): return
	settings_safe.hide()
	control_layout_editor.begin_editor(preference_path)

func close_settings()->void:
	if not settings_open: return
	if is_instance_valid(control_layout_editor) and control_layout_editor.visible:
		control_layout_editor.close_editor()
		return
	# Dropdown popups must not leak across the modal transition.
	for control in settings_overlay.find_children("*","OptionButton",true,false):
		control.get_popup().hide()
	settings_overlay.hide()
	settings_open=false
	menu_margin.mouse_behavior_recursive=Control.MOUSE_BEHAVIOR_INHERITED
	menu_margin.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
	settings_button.grab_focus()

func _unhandled_key_input(event:InputEvent)->void:
	if settings_open and event.is_action_pressed("ui_cancel"):
		close_settings()
		get_viewport().set_input_as_handled()

# All text and progress values derive from the specific slot's actual files.
# Loading for presentation does not mutate the active profile/session globals.
func build_slot(i:int)->void:
	var data:=Profile.load_saved(slot_path(profile_slot_base,i))
	var occupied:=not data.is_empty()
	var state:Dictionary=Career.load_saved(slot_path(career_slot_base,i)) if occupied else {}
	var panel:=SlotGlass.new()
	panel.occupied=occupied
	panel.add_theme_stylebox_override("panel",box(Color("#1c2938ed") if occupied else Color("#0f172ae0"),Color("#506274"),12,10,5))
	slot_column.add_child(panel)
	panel.name="CareerSlot%d"%i
	panel.custom_minimum_size.y=compact_height
	slot_cards[i]=panel
	var row:=BoxContainer.new()
	row.vertical=narrow
	row.add_theme_constant_override("separation",6)
	slot_rows[i]=row
	panel.add_child(row)
	var identity:=HBoxContainer.new()
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.size_flags_stretch_ratio=1.6
	identity.add_theme_constant_override("separation",6)
	row.add_child(identity)
	var badge:=Button.new()
	badge.name="HomeSelectSlot%d"%i
	badge.text="%02d"%i
	badge.custom_minimum_size=Vector2(48,48)
	badge.tooltip_text="Kariyer kısayolları için bu kaydı seç" if occupied else "Boş kayıt"
	badge.disabled=not occupied
	tune_button(badge)
	badge.add_theme_font_size_override("font_size",22)
	identity.add_child(badge)
	badge.pressed.connect(select_home_slot.bind(i))
	var description:=VBoxContainer.new()
	description.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	description.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	description.add_theme_constant_override("separation",1)
	identity.add_child(description)
	var name_line:=text_label(description,data.first+" "+data.last if occupied else "Yeni kariyer",21,TEXT,true)
	name_line.name="SlotName%d"%i
	name_line.tooltip_text=name_line.text
	fit_label(name_line)
	var role_text:="Boş kariyer yuvası"
	if occupied:
		var gen:=Profile.rating(Career.effective_profile(data,state))
		role_text="%s  •  %d GEN  •  Seviye %d"%[ROLE_NAMES.get(data.role,data.role),gen,int(state.level)]
	var role:=text_label(description,role_text,12,MUTED,true)
	role.name="SlotRole%d"%i
	role.tooltip_text=role.text
	fit_label(role)
	var meta:=VBoxContainer.new()
	meta.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	meta.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	meta.custom_minimum_size.x=100
	meta.size_flags_stretch_ratio=0.8
	meta.add_theme_constant_override("separation",1)
	row.add_child(meta)
	var club:Dictionary=Career.club(str(state.get("club",""))) if occupied else {}
	var club_row:=HBoxContainer.new()
	club_row.add_theme_constant_override("separation",5)
	meta.add_child(club_row)
	var art:=Identity.texture_for(str(club.get("id","")))
	if art!=null:
		var crest:=TextureRect.new()
		crest.name="SlotClubCrest%d"%i
		crest.texture=art
		crest.custom_minimum_size=Vector2(22,22)
		crest.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		crest.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest.mouse_filter=Control.MOUSE_FILTER_IGNORE
		club_row.add_child(crest)
	var club_line:=text_label(club_row,str(club.get("name","Kulüp seçilmedi")) if occupied else "Kendi futbolcunu oluştur",14,CYAN,true)
	club_line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	club_line.name="SlotClub%d"%i
	club_line.tooltip_text=club_line.text
	fit_label(club_line)
	if occupied:
		var stage_text:=str({"academy":"Akademi","professional":"Profesyonel","offer":"Sözleşme teklifi","retired":"Emekli"}.get(str(state.get("stage","academy")),"Kariyer"))
		var stage_label:=text_label(meta,stage_text,11,MUTED)
		stage_label.name="SlotStage%d"%i
		stage_label.tooltip_text=stage_text
		fit_label(stage_label)
	if occupied:
		var level:=int(state.level)
		var xp:=int(state.xp)
		var goal:=Career.xp_goal(level)
		var xp_line:=text_label(meta,"XP  %d / %d"%[xp,goal] if level<99 else "XP  •  MAKSİMUM SEVİYE",11,MUTED)
		xp_line.name="SlotXPText%d"%i
		var bar:=ProgressBar.new()
		bar.name="SlotXP%d"%i
		bar.max_value=goal
		bar.value=xp if level<99 else goal
		bar.show_percentage=false
		bar.custom_minimum_size.y=7
		bar.add_theme_stylebox_override("background",box(Color("#091624"),Color("#36546b"),3,0,0))
		bar.add_theme_stylebox_override("fill",box(MINT,MINT,3,0,0))
		meta.add_child(bar)
	else:
		var hint:=text_label(meta,"Sahada kendi hikâyeni yaz",12,MUTED)
		fit_label(hint)
	var actions:=HBoxContainer.new()
	actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	actions.add_theme_constant_override("separation",8)
	row.add_child(actions)
	var play:=Button.new()
	play.name="CareerSlotPlay%d"%i
	play.text=("KARİYER ARŞİVİ  ›" if state.get("stage","")=="retired" else "DEVAM ET  ›") if occupied else "YENİ KARİYER  +"
	play.custom_minimum_size=Vector2(136,48)
	play.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tune_button(play,true)
	actions.add_child(play)
	play.pressed.connect(open_slot.bind(i))
	if occupied:
		var reset:=Button.new()
		reset.name="CareerSlotReset%d"%i
		reset.text="Sıfırla"
		reset.tooltip_text="Bu kariyerin futbolcusunu ve ilerlemesini sil"
		reset.custom_minimum_size=Vector2(62,48)
		tune_button(reset)
		reset.add_theme_font_size_override("font_size",13)
		reset.add_theme_color_override("font_color",Color("#ddb4b5"))
		reset.add_theme_color_override("font_hover_color",Color("#ffc7c7"))
		reset.add_theme_stylebox_override("normal",box(Color("#122333"),Color("#674d58"),8,10,6))
		reset.add_theme_stylebox_override("hover",box(Color("#342430"),Color("#ad6973"),8,10,6))
		reset.add_theme_stylebox_override("pressed",box(Color("#432a33"),Color("#d57e86"),8,10,6))
		actions.add_child(reset)
		reset.pressed.connect(confirm.bind(i,data.first+" "+data.last))

func refresh_slot(i:int)->void:
	var previous:PanelContainer=slot_cards[i]
	slot_column.remove_child(previous)
	previous.queue_free()
	slot_cards.erase(i)
	slot_rows.erase(i)
	build_slot(i)
	slot_column.move_child(slot_cards[i],i-1)
	refresh_home_selection()

func open_first_touch_lab()->void:
	if not settings_open: return
	if get_tree().get_first_node_in_group("scene_loading_overlay")!=null: return
	DeviceProbe.benchmark_active=false
	FirstTouchLab.arm()
	# Never call slot save/create/finish; these are only in-memory match inputs.
	Profile.current={}
	Career.session={}
	Career.current={}
	if SceneLoading.open(get_tree(),"res://main.tscn")!=OK:
		FirstTouchLab.clear()
		set_status("Test maçı açılamadı.")

func open_slot(i:int,section:String="")->void:
	if settings_open or is_instance_valid(dialog): return
	if get_tree().get_first_node_in_group("scene_loading_overlay")!=null: return
	FirstTouchLab.clear()
	DeviceProbe.benchmark_active=false
	Profile.save_path=slot_path(profile_slot_base,i)
	Career.save_path=slot_path(career_slot_base,i)
	Profile.current=Profile.load_saved(Profile.save_path)
	Career.current={}
	Career.session={}
	Career.weekly_drill_ticket={}
	if not section.is_empty() and not Profile.current.is_empty(): get_tree().set_meta("edo_home_section",section)
	else: get_tree().remove_meta("edo_home_section")
	SceneLoading.open(get_tree(),"res://creator.tscn" if Profile.current.is_empty() else "res://career.tscn")

func confirm(i:int,player_name:String)->void:
	if settings_open or is_instance_valid(dialog) or get_tree().get_first_node_in_group("scene_loading_overlay")!=null: return
	dialog=ConfirmationDialog.new()
	add_child(dialog)
	dialog.title="Kariyeri kalıcı olarak sil"
	dialog.dialog_text="%02d   %s\nBu futbolcu, kariyer ilerlemesi ve varsa devam eden maç kalıcı olarak silinecek.\nBu işlem geri alınamaz."%[i,player_name]
	dialog.ok_button_text="Kariyeri sil"
	dialog.cancel_button_text="Vazgeç"
	dialog.theme=BroadcastTheme
	tune_button(dialog.get_cancel_button(),true)
	tune_button(dialog.get_ok_button())
	dialog.get_ok_button().add_theme_color_override("font_color",Color("#ffc7c7"))
	dialog.get_ok_button().add_theme_stylebox_override("normal",box(Color("#342430"),Color("#ad6973"),8,11,6))
	dialog.get_ok_button().add_theme_stylebox_override("hover",box(Color("#432a33"),Color("#d57e86"),8,11,6))
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		var p:=slot_path(profile_slot_base,i)
		var c:=slot_path(career_slot_base,i)
		if not erase_slot(p,c):
			set_status("Kariyer silinemedi.")
			return
		set_status("")
		refresh_slot(i)
	)
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus.call_deferred()

func _process(_dt:float)->void:
	# Some Android fullscreen/system-bar changes do not emit a resize.
	var now:=Time.get_ticks_usec()
	if now<next_safe_area_us or not safe_relayout.is_valid() or get_child_count()==0: return
	next_safe_area_us=now+500000
	var background:=get_child(0) as Control
	if not is_instance_valid(background): return
	var padding:=ScreenInsets.live_padding(background.size,Vector4(24,12,24,12),Vector4(12,8,12,8))
	if not last_safe_padding.is_equal_approx(padding):
		safe_relayout.call()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if settings_open: close_settings()
		elif is_instance_valid(dialog): dialog.queue_free()

static func erase_slot(p:String,c:String)->bool:
	if DirAccess.rename_absolute(p,p+".reset")!=OK:
		return false
	if FileAccess.file_exists(c) and DirAccess.remove_absolute(c)!=OK:
		DirAccess.rename_absolute(p+".reset",p)
		return false
	DirAccess.remove_absolute(p+".reset")
	if FileAccess.file_exists(c+".match"):
		DirAccess.remove_absolute(c+".match")
	return true

func open_device_benchmark()->void:
	if not settings_open or get_tree().get_first_node_in_group("scene_loading_overlay")!=null: return
	FirstTouchLab.clear()
	Profile.current={}
	Career.session={}
	Career.current={}
	DeviceProbe.arm_benchmark("%d/%s/%s/%s"%[ControlPreferences.get_match_minutes(preference_path),ControlPreferences.get_atmosphere(preference_path),str(ControlPreferences.get_msaa_2x(preference_path)),str(ControlPreferences.get_adaptive_graphics(preference_path))])
	if SceneLoading.open(get_tree(),"res://main.tscn")!=OK:
		DeviceProbe.session_opt_in=false
		DeviceProbe.benchmark_active=false
		set_status("FPS test maçı açılamadı.")
