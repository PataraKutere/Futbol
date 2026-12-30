extends Node
const SceneLoading=preload("res://scripts/scene_loading.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const ControlPreferences=preload("res://scripts/control_preferences.gd")
const MatchDuration=preload("res://scripts/match_duration.gd")
const FirstTouchLab=preload("res://scripts/first_touch_lab.gd")
const BroadcastTheme=preload("res://assets/hud/broadcast_theme.tres")
var dialog:ConfirmationDialog
var status:=Label.new()

static func slot_path(base:String,n:int)->String:
	return base if n==1 else base.get_basename()+"_"+str(n)+".json"

func _ready()->void:
	ControlPreferences.apply_msaa(get_viewport(),ControlPreferences.get_msaa_2x())
	ControlPreferences.apply_render_fps(ControlPreferences.get_render_fps())
	var bg:=ColorRect.new()
	bg.color=Color("#091c29")
	bg.theme=BroadcastTheme
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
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
	var list:=VBoxContainer.new()
	center.add_child(list)
	list.add_theme_constant_override("separation",7)
	var header:=HBoxContainer.new()
	list.add_child(header)
	var title:=Label.new()
	title.text="FUTBOL    /    Kariyer seç"
	title.add_theme_font_size_override("font_size",32)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var version:=Label.new()
	version.name="GameVersion"
	version.text=ControlPreferences.version_label()
	version.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	version.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	version.add_theme_color_override("font_color",Color("#6df1ca"))
	version.add_theme_font_size_override("font_size",17)
	var fps_choice:=OptionButton.new()
	fps_choice.name="RenderFPSLimit"
	fps_choice.custom_minimum_size=Vector2(116,40)
	fps_choice.tooltip_text="Çizim FPS üst sınırı. Gerçek FPS, ekran yenileme hızı, ısınma ve donanıma bağlıdır. Fizik adımı değişmez."
	for fps in ControlPreferences.RENDER_FPS_OPTIONS:
		fps_choice.add_item("FPS: %d"%fps,fps)
	fps_choice.select(ControlPreferences.RENDER_FPS_OPTIONS.find(ControlPreferences.get_render_fps()))
	header.add_child(fps_choice)
	fps_choice.item_selected.connect(func(index:int):
		var fps:=fps_choice.get_item_id(index)
		if ControlPreferences.set_render_fps(fps)==OK:
			ControlPreferences.apply_render_fps(fps)
			status.text=""
		else:
			fps_choice.select(ControlPreferences.RENDER_FPS_OPTIONS.find(ControlPreferences.get_render_fps()))
			status.text="FPS ayarı kaydedilemedi."
	)
	header.add_child(version)
	for i in range(1,4):
		var row:=HBoxContainer.new()
		list.add_child(row)
		var data:=Profile.load_saved(slot_path(Profile.FILE,i))
		var play:=Button.new()
		play.custom_minimum_size=Vector2(380,62)
		play.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		play.add_theme_font_size_override("font_size",21)
		play.text="%02d    %s"%[i,"Sıfırdan başla" if data.is_empty() else data.first+" "+data.last+"   •   Devam et"]
		play.clip_text=true
		play.modulate=Color("#70ead1")
		row.add_child(play)
		play.pressed.connect(open_slot.bind(i))
		if not data.is_empty():
			var reset:=Button.new()
			reset.text="Kariyeri sıfırla"
			reset.custom_minimum_size=Vector2(162,48)
			row.add_child(reset)
			reset.pressed.connect(confirm.bind(i,play,reset))
	var options:=HBoxContainer.new()
	options.add_theme_constant_override("separation",14)
	list.add_child(options)
	var description:=Label.new()
	description.text="Dokunmatik tuş boyutu"
	description.add_theme_font_size_override("font_size",18)
	options.add_child(description)
	var slider:=HSlider.new()
	slider.name="TouchButtonSize"
	slider.min_value=ControlPreferences.MIN_PERCENT
	slider.max_value=ControlPreferences.MAX_PERCENT
	slider.step=5
	slider.value=ControlPreferences.get_percent()
	slider.custom_minimum_size=Vector2(190,40)
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	options.add_child(slider)
	var value_label:=Label.new()
	value_label.name="TouchButtonPercent"
	value_label.text="%%%d"%roundi(slider.value)
	value_label.custom_minimum_size.x=52
	value_label.add_theme_color_override("font_color",Color("#6df1ca"))
	options.add_child(value_label)
	slider.value_changed.connect(func(value:float):
		value_label.text="%%%d"%roundi(value)
		if ControlPreferences.set_percent(roundi(value))!=OK:
			status.text="Kontrol ayarı kaydedilemedi."
		else:
			status.text=""
	)
	var feel_row:=HBoxContainer.new()
	feel_row.add_theme_constant_override("separation",14)
	list.add_child(feel_row)
	var feel_title:=Label.new()
	feel_title.text="Oynanış hissi"
	feel_title.add_theme_font_size_override("font_size",18)
	feel_row.add_child(feel_title)
	var selected:=OptionButton.new()
	selected.name="FeelPreset"
	selected.custom_minimum_size=Vector2(190,40)
	selected.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for preset in ControlPreferences.PRESETS:
		selected.add_item(preset)
	selected.select(ControlPreferences.PRESETS.find(ControlPreferences.get_preset()))
	feel_row.add_child(selected)
	var explanation:=Label.new()
	explanation.text="Kamera ve tuş geri bildirimi"
	explanation.add_theme_color_override("font_color",Color("#a8d2d1"))
	explanation.add_theme_font_size_override("font_size",14)
	feel_row.add_child(explanation)
	selected.item_selected.connect(func(index:int):
		var result:=ControlPreferences.set_preset(ControlPreferences.PRESETS[index])
		status.text="Kontrol ayarı kaydedilemedi." if result!=OK else ""
	)
	# Landscape mobile has ample horizontal space but a short viewport.
	# Put both next-match settings on one row, retaining their 40px touch
	# targets and all existing controls without any vertical clipping.
	var match_options:=BoxContainer.new()
	match_options.add_theme_constant_override("separation",22)
	list.add_child(match_options)
	var duration_row:=HBoxContainer.new()
	duration_row.add_theme_constant_override("separation",14)
	duration_row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	match_options.add_child(duration_row)
	var duration_title:=Label.new()
	duration_title.text="Sonraki maç • 90 futbol dk"
	duration_title.add_theme_font_size_override("font_size",18)
	duration_row.add_child(duration_title)
	var duration_choice:=OptionButton.new()
	duration_choice.name="MatchDuration"
	duration_choice.custom_minimum_size=Vector2(190,40)
	duration_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for minutes in MatchDuration.OPTIONS_MINUTES:
		duration_choice.add_item("%d dk aktif%s"%[minutes," (varsayılan)" if minutes==4 else ""],minutes)
	duration_choice.select(MatchDuration.OPTIONS_MINUTES.find(ControlPreferences.get_match_minutes()))
	duration_row.add_child(duration_choice)
	duration_choice.item_selected.connect(func(index:int):
		var result:=ControlPreferences.set_match_minutes(duration_choice.get_item_id(index))
		status.text="Maç süresi kaydedilemedi." if result!=OK else ""
	)
	var atmosphere_row:=HBoxContainer.new()
	atmosphere_row.add_theme_constant_override("separation",14)
	atmosphere_row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	match_options.add_child(atmosphere_row)
	var atmosphere_label:=Label.new()
	atmosphere_label.text="Stadyum atmosferi"
	atmosphere_label.add_theme_font_size_override("font_size",18)
	atmosphere_row.add_child(atmosphere_label)
	var atmosphere_choice:=OptionButton.new()
	atmosphere_choice.name="MatchAtmosphere"
	atmosphere_choice.custom_minimum_size=Vector2(190,40)
	atmosphere_choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for atmosphere_label_text in ControlPreferences.ATMOSPHERE_LABELS:
		atmosphere_choice.add_item(atmosphere_label_text)
	atmosphere_choice.select(ControlPreferences.ATMOSPHERE_MODES.find(ControlPreferences.get_atmosphere()))
	atmosphere_row.add_child(atmosphere_choice)
	atmosphere_choice.item_selected.connect(func(index:int):
		var result:=ControlPreferences.set_atmosphere(ControlPreferences.ATMOSPHERE_MODES[index])
		status.text="Stadyum atmosferi kaydedilemedi." if result!=OK else ""
	)
	var quality:=CheckButton.new()
	quality.name="GraphicsMSAA2x"
	quality.text="2× MSAA (FPS düşebilir)"
	quality.tooltip_text="Deneysel kenar yumuşatma; yüksek FPS için kapalı önerilir."
	quality.custom_minimum_size.y=40
	quality.set_pressed_no_signal(ControlPreferences.get_msaa_2x())
	feel_row.add_child(quality)
	quality.toggled.connect(func(enabled:bool):
		if ControlPreferences.set_msaa_2x(enabled)==OK:
			ControlPreferences.apply_msaa(get_viewport(),enabled)
			status.text=""
		else:
			quality.set_pressed_no_signal(ControlPreferences.get_msaa_2x())
			status.text="Grafik ayarı kaydedilemedi."
	)
	var footer:=BoxContainer.new()
	footer.add_theme_constant_override("separation",12)
	list.add_child(footer)
	var guide:=Button.new()
	guide.name="ControlGuide"
	guide.text="Kontroller • nasıl oynanır?"
	guide.custom_minimum_size.y=48
	guide.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(guide)
	var guide_text:=Label.new()
	guide_text.name="ControlGuideText"
	guide_text.text="Hücum: kısa PAS normal, uzun PAS sert; ARA PAS • ORTA. Şut ve ortayı basılı tutup bırak.\nSavunma: KAY (kayarak), MÜDAHALE (ayakta), BASKI (basılı tut).\nTop sende değilken TOPA KOŞ’u tut; joystick öncelikli. İSTE: pas, KOŞU İSTE: derin pas.\nDuran top: yönü/temas noktasını seç; VUR tuşunu basılı tutup bırak."
	guide_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	guide_text.custom_minimum_size.x=340
	guide_text.add_theme_color_override("font_color",Color("#b8d9e1"))
	guide_text.hide()
	list.add_child(guide_text)
	guide.pressed.connect(func(): guide_text.visible=not guide_text.visible)
	var laboratory:=Button.new()
	laboratory.name="FirstTouchLab"
	laboratory.text="İlk Dokunuş Laboratuvarı • Deneysel / Kayıtsız"
	laboratory.custom_minimum_size=Vector2(380,48)
	laboratory.add_theme_font_size_override("font_size",16)
	laboratory.modulate=Color("#ffe4a0")
	laboratory.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(laboratory)
	laboratory.pressed.connect(open_first_touch_lab)
	list.add_child(status)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var relayout:=func():
		var padding:=Vector4(24,12,24,12)
		if OS.get_name()=="Android":
			var safe:=DisplayServer.get_display_safe_area()
			var screen:=DisplayServer.screen_get_size()
			if screen.x>0 and screen.y>0 and safe.size.x>0 and safe.size.y>0:
				var scale:=bg.size/Vector2(screen)
				padding=Vector4(maxf(24,safe.position.x*scale.x+12),maxf(12,safe.position.y*scale.y+8),maxf(24,(screen.x-safe.end.x)*scale.x+12),maxf(12,(screen.y-safe.end.y)*scale.y+8))
		for side in ["left","top","right","bottom"]:
			margin.add_theme_constant_override("margin_"+side,roundi(padding[["left","top","right","bottom"].find(side)]))
		# Narrow landscapes stack the two next-match settings while leaving the menu vertically scrollable.
		match_options.vertical=bg.size.x-padding.x-padding.z<950
		footer.vertical=bg.size.x-padding.x-padding.z<750
	bg.resized.connect(relayout)
	relayout.call()

func open_first_touch_lab()->void:
	if get_tree().get_first_node_in_group("scene_loading_overlay")!=null: return
	FirstTouchLab.arm()
	# Never call slot save/create/finish; these are only in-memory match inputs.
	Profile.current={}
	Career.session={}
	Career.current={}
	if SceneLoading.open(get_tree(),"res://main.tscn")!=OK:
		FirstTouchLab.clear()
		status.text="Test maçı açılamadı."

func open_slot(i:int)->void:
	FirstTouchLab.clear()
	Profile.save_path=slot_path(Profile.FILE,i)
	Career.save_path=slot_path(Career.FILE,i)
	Profile.current=Profile.load_saved(Profile.save_path)
	Career.current={}
	Career.session={}
	SceneLoading.open(get_tree(),"res://creator.tscn" if Profile.current.is_empty() else "res://career.tscn")

func confirm(i:int,play:Button,reset:Button)->void:
	dialog=ConfirmationDialog.new()
	add_child(dialog)
	dialog.title="Kariyeri sıfırla"
	dialog.dialog_text=play.text+"\nBu futbolcu ve tüm ilerlemesi silinecek."
	dialog.ok_button_text="Sil"
	dialog.cancel_button_text="Vazgeç"
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		var p:=slot_path(Profile.FILE,i)
		var c:=slot_path(Career.FILE,i)
		if not erase_slot(p,c):
			status.text="Kariyer silinemedi."
			return
		play.text="%02d    Sıfırdan başla"%i
		reset.queue_free()
	)
	dialog.popup_centered()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(dialog):
		dialog.queue_free()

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
