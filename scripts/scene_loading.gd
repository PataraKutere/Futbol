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
const TIPS=["Sert yerden pasta ilk dokunuşa dikkat et.","Şutu aşağı kaydırarak plase dene.","Hava topunda sarı halkayı takip edip zamanında zıpla.","Depar yorgunluğu artırır; kısa yürüyüşlerle nefeslen."]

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
	var bg:=ColorRect.new()
	bg.color=Color(0.03,0.08,0.14,0.96)
	bg.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	bg.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column:=VBoxContainer.new()
	column.custom_minimum_size.x=420
	column.add_theme_constant_override("separation",16)
	center.add_child(column)
	var title:=Label.new()
	title.text="FUTBOL   /   MAÇ GÜNÜ"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",30)
	column.add_child(title)
	phase=Label.new()
	phase.text="Kaynak yükleme hazırlanıyor"
	phase.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	phase.add_theme_color_override("font_color",Color("#6df1ca"))
	column.add_child(phase)
	bar=ProgressBar.new()
	bar.max_value=100
	bar.show_percentage=false
	bar.custom_minimum_size.y=12
	column.add_child(bar)
	percent=Label.new()
	percent.text="%0"
	percent.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(percent)
	tip=Label.new()
	tip.text=TIPS[0]
	tip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size",17)
	tip.modulate=Color("#adc5cd")
	column.add_child(tip)
	bar.value_changed.connect(func(v:float):
		if running: percent.text="%%%d"%floori(v)
	)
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
			var fraction:=clampf(float(progress[0]),0.0,1.0)
			if absf(fraction-last_fraction)>0.002:
				last_fraction=fraction
				if progress_tween and progress_tween.is_valid(): progress_tween.kill()
				progress_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				progress_tween.tween_property(bar,"value",fraction*100.0,0.18)
		phase.text="Saha ve oyuncu kaynakları yükleniyor"
	elif state==ResourceLoader.THREAD_LOAD_LOADED:
		running=false
		if progress_tween and progress_tween.is_valid(): progress_tween.kill()
		bar.value=100
		percent.text="%100 • Kaynaklar hazır"
		phase.text="Sahne kuruluyor"
		# Give the renderer a frame to show the real stage before instantiation.
		await get_tree().process_frame
		var packed:=ResourceLoader.load_threaded_get(target) as PackedScene
		if not packed or get_tree().change_scene_to_packed(packed)!=OK:
			show_failure()
			return
		await get_tree().scene_changed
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
