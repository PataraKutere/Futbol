extends CanvasLayer
## Threaded loading overlay. Progress is the ResourceLoader's actual reported
## completion fraction. Instantiation has no percent API, so it gets a stage.
var target: String
var bar: ProgressBar
var phase: Label
var percent: Label
var running:=false
var failed:=false
var group_name:="scene_loading_overlay"
var progress_tween:Tween
var last_fraction:=-1.0
var tip:Label
var tip_age:=0.0
var tip_index:=0
const NAVY:=Color("#081622")
const GLASS:=Color("#102638")
const MINT:=Color("#71ead0")
const TITLE_FONT=preload("res://assets/hud/fonts/Inter-MenuBold.ttf")
const TEXT_FONT=preload("res://assets/hud/fonts/Inter-MenuRegular.ttf")
const LOGO=preload("res://assets/hud/menu_logo.svg")
const TRANSITION_IN:=0.16
const TRANSITION_OUT:=0.20
var mask:ColorRect
var fade_in:Tween
var fade_out:Tween
var resource_ready:=false
var reported_progress:=0.0

func panel_style(fill:Color,border:Color,radius:int=12) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left=32
	style.content_margin_right=32
	style.content_margin_top=24
	style.content_margin_bottom=24
	return style

func set_actual_progress(fraction:float) -> void:
	reported_progress=clampf(fraction,0.0,1.0)
	if absf(reported_progress-last_fraction)<0.002:
		return
	last_fraction=reported_progress
	if progress_tween and progress_tween.is_valid(): progress_tween.kill()
	progress_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	progress_tween.tween_property(bar,"value",reported_progress*100.0,0.18)

const TIPS=["Sert yerden pasta ilk dokunuşa dikkat et.","Şutu aşağı kaydırarak plase dene.","Hava topunda sarı halkayı takip edip zamanında zıpla.","Depar yorgunluğu artırır; kısa yürüyüşlerle nefeslen.","Kariyer röportajındaki kararların sahadaki hedeflere yansır."]

static func open(tree:SceneTree,path:String) -> Error:
	if tree.get_first_node_in_group("scene_loading_overlay")!=null:
		return ERR_BUSY
	var overlay=load("res://scripts/scene_loading.gd").new()
	overlay.target=path
	tree.root.add_child(overlay)
	return OK

func _ready() -> void:
	add_to_group(group_name)
	layer=100
	process_mode=Node.PROCESS_MODE_ALWAYS
	mask=ColorRect.new()
	mask.color=NAVY
	mask.modulate.a=0.0
	mask.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(mask)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	mask.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=PanelContainer.new()
	panel.custom_minimum_size.x=448
	panel.add_theme_stylebox_override("panel",panel_style(GLASS,Color("#245b60"),16))
	center.add_child(panel)
	var margin:=MarginContainer.new()
	panel.add_child(margin)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	margin.add_child(column)
	var top:=ColorRect.new()
	top.custom_minimum_size.y=3.0
	top.color=MINT
	column.add_child(top)
	var brand_row:=HBoxContainer.new()
	brand_row.name="LoadingBrandRow"
	brand_row.alignment=BoxContainer.ALIGNMENT_CENTER
	brand_row.add_theme_constant_override("separation",12)
	column.add_child(brand_row)
	var logo:=TextureRect.new()
	logo.name="LoadingEDOLogo"
	logo.texture=LOGO
	logo.custom_minimum_size=Vector2(58,58)
	logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	brand_row.add_child(logo)
	var titles:=VBoxContainer.new()
	titles.alignment=BoxContainer.ALIGNMENT_CENTER
	brand_row.add_child(titles)
	var title:=Label.new()
	title.text=str(ProjectSettings.get_setting("application/config/brand_name","FUTBOL"))
	title.add_theme_font_override("font",TITLE_FONT)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",30)
	title.add_theme_color_override("font_color",Color("#edf4ef"))
	titles.add_child(title)
	var stage:=Label.new()
	stage.name="LoadingContext"
	stage.text="YEREL MAÇ" if target=="res://lan_match.tscn" else ("MAÇ GÜNÜ" if target=="res://main.tscn" else ("SAHA ANTRENMANI" if target=="res://training.tscn" else ("FUTBOLCUNU OLUŞTUR" if target=="res://creator.tscn" else ("Wi-Fi 1v1" if target=="res://lan_lobby.tscn" else "KARİYER"))))
	stage.add_theme_font_override("font",TITLE_FONT)
	stage.add_theme_font_size_override("font_size",14)
	stage.add_theme_color_override("font_color",MINT)
	titles.add_child(stage)
	phase=Label.new()
	phase.add_theme_font_override("font",TEXT_FONT)
	phase.text="Kaynak yükleme hazırlanıyor"
	phase.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	phase.add_theme_color_override("font_color",MINT)
	column.add_child(phase)
	bar=ProgressBar.new()
	bar.max_value=100
	bar.show_percentage=false
	bar.custom_minimum_size.y=10
	var trough:=panel_style(Color("#06131d"),Color("#25525b"),5)
	trough.content_margin_left=0
	trough.content_margin_right=0
	trough.content_margin_top=0
	trough.content_margin_bottom=0
	var fill:=panel_style(MINT,MINT,5)
	fill.content_margin_left=0
	fill.content_margin_right=0
	fill.content_margin_top=0
	fill.content_margin_bottom=0
	bar.add_theme_stylebox_override("background",trough)
	bar.add_theme_stylebox_override("fill",fill)
	column.add_child(bar)
	percent=Label.new()
	percent.add_theme_font_override("font",TITLE_FONT)
	percent.text="Kaynaklar bekleniyor"
	percent.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(percent)
	tip=Label.new()
	tip.add_theme_font_override("font",TEXT_FONT)
	tip.text=TIPS[0]
	tip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size",17)
	tip.modulate=Color("#adc5cd")
	column.add_child(tip)
	bar.value_changed.connect(func(v:float):
		if running: percent.text="%%%d"%floori(v)
	)
	fade_in=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fade_in.tween_property(mask,"modulate:a",1.0,TRANSITION_IN)
	await get_tree().process_frame
	if ResourceLoader.load_threaded_request(target,"PackedScene")!=OK:
		show_failure()
		return
	running=true

func _input(event:InputEvent) -> void:
	if running or not failed:
		if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventKey or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()

func _process(dt:float) -> void:
	if not running:
		return
	tip_age+=dt
	if tip_age>=2.8:
		tip_age=0.0
		tip_index=(tip_index+1)%TIPS.size()
		tip.text=TIPS[tip_index]
	var progress:Array=[]
	var state:=ResourceLoader.load_threaded_get_status(target,progress)
	if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			set_actual_progress(float(progress[0]))
		phase.text="Saha ve oyuncu kaynakları yükleniyor" if target=="res://main.tscn" else "Kariyer kaynakları yükleniyor"
	elif state==ResourceLoader.THREAD_LOAD_LOADED:
		running=false
		resource_ready=true
		reported_progress=1.0
		if progress_tween and progress_tween.is_valid(): progress_tween.kill()
		bar.value=100
		percent.text="%100 • Kaynaklar hazır"
		phase.text="Sahne kuruluyor"
		# Cover the outgoing scene before instantiating the already loaded
		# resource. This is a short visual transition, not artificial loading.
		if fade_in and fade_in.is_running(): await fade_in.finished
		await get_tree().process_frame
		var packed:=ResourceLoader.load_threaded_get(target) as PackedScene
		if not packed or get_tree().change_scene_to_packed(packed)!=OK:
			show_failure()
			return
		await get_tree().scene_changed
		phase.text="Hazır"
		fade_out=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		fade_out.tween_property(mask,"modulate:a",0.0,TRANSITION_OUT)
		await fade_out.finished
		queue_free()
	elif state in [ResourceLoader.THREAD_LOAD_FAILED,ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
		show_failure()

func show_failure() -> void:
	running=false
	failed=true
	phase.text="Sahne yüklenemedi"
	percent.text="Dokun ve geri dön"
	var back:=Button.new()
	back.text="Geri dön"
	bar.get_parent().add_child(back)
	back.pressed.connect(queue_free)
