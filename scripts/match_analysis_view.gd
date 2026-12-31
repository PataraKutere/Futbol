extends Control
## Shared full-screen postmatch view. Created on demand only, never during
## play. No SubViewport, network, new assets, persistence or physics.
signal closed
const Analysis=preload("res://scripts/player_match_analysis.gd")
const Pitch=preload("res://scripts/match_analysis_pitch.gd")
const FONT=preload("res://assets/hud/fonts/Inter-MenuRegular.ttf")
const BOLD=preload("res://assets/hud/fonts/Inter-MenuBold.ttf")
const TEXT=Color("#eaf1fc")
const MUTED=Color("#a9bed0")
const MINT=Color("#6df1ca")
var report:Dictionary={}
var mode:="heat"
var selected:=-1
var pitch:Control
var info:Label
var detail:Label
var prev:Button
var next:Button
var tab_buttons:Dictionary={}
var body:BoxContainer
var side:VBoxContainer
var scroll:ScrollContainer
var close_button:Button
var outer:MarginContainer

func configure(value:Dictionary)->void:
	report=value.duplicate(true)
	report.data=Analysis.clean(report.get("data",{}))

func panel_style()->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color("#13273b")
	s.border_color=Color("#36576d")
	s.set_border_width_all(1)
	s.set_corner_radius_all(11)
	for n in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: s.set_content_margin(n,12)
	return s

func label(parent:Control,text:String,px:int=15,color:Color=TEXT,bold:bool=false)->Label:
	var l:=Label.new()
	l.text=text
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font",BOLD if bold else FONT)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func button(parent:Control,text:String,callback:Callable)->Button:
	var b:=Button.new()
	b.text=text
	b.custom_minimum_size=Vector2(0,40)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font",BOLD)
	b.add_theme_font_size_override("font_size",15)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("#1d6570") if state in ["pressed","hover"] else Color("#1d364b")
		style.border_color=Color("#6df1ca") if state=="focus" else Color("#496277")
		style.set_border_width_all(1)
		style.set_corner_radius_all(7)
		b.add_theme_stylebox_override(state,style)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _ready()->void:
	name="MatchAnalysisView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	z_index=100
	var backdrop:=ColorRect.new()
	backdrop.color=Color("#091523")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	outer=MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for n in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: outer.add_theme_constant_override("margin_"+["left","top","right","bottom"][n],14)
	add_child(outer)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",8)
	outer.add_child(stack)
	var top:=HBoxContainer.new()
	stack.add_child(top)
	var title:=label(top,"MAÇ ANALİZİ",25,MINT,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	close_button=button(top,"KAPAT",close)
	close_button.name="MatchAnalysisClose"
	close_button.custom_minimum_size.x=110
	close_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	var tabs:=HBoxContainer.new()
	stack.add_child(tabs)
	for key in ["heat","pass","shot"]:
		var tab:=button(tabs,{"heat":"ISI HARİTASI","pass":"PASLAR","shot":"ŞUTLAR"}[key],set_mode.bind(key))
		tab.name="AnalysisTab"+key
		tab.toggle_mode=true
		tab_buttons[key]=tab
	scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	body=BoxContainer.new()
	body.add_theme_constant_override("separation",12)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var map_box:=VBoxContainer.new()
	map_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	map_box.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(map_box)
	var map_title:=label(map_box,"HÜCUM YÖNÜ  →",14,MINT,true)
	map_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	pitch=Pitch.new()
	pitch.name="AnalysisPitch"
	pitch.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pitch.size_flags_vertical=Control.SIZE_EXPAND_FILL
	pitch.data=report.data
	map_box.add_child(pitch)
	info=label(map_box,"",14,MUTED)
	info.name="AnalysisMapInfo"
	var nav:=HBoxContainer.new()
	map_box.add_child(nav)
	prev=button(nav,"‹ ÖNCEKİ",step.bind(-1))
	prev.name="AnalysisPrevious"
	next=button(nav,"SONRAKİ ›",step.bind(1))
	next.name="AnalysisNext"
	detail=label(map_box,"",15,TEXT)
	detail.name="AnalysisEventDetails"
	var card:=PanelContainer.new()
	card.add_theme_stylebox_override("panel",panel_style())
	card.custom_minimum_size.x=280
	body.add_child(card)
	side=VBoxContainer.new()
	side.custom_minimum_size.x=250
	side.add_theme_constant_override("separation",7)
	card.add_child(side)
	label(side,"TEKNİK DİREKTÖR",20,MINT,true)
	var data:Dictionary=report.data
	if data.is_empty():
		label(side,"Bu maçta kaydedilmiş kişisel saha verisi yok.")
	else:
		var score:Array=report.get("score",[0,0])
		if score.size()==2: label(side,"Maç sonucu  %d - %d"%[score[0],score[1]],18,TEXT,true)
		for line in Analysis.coach_lines(data,report.get("stats",{}),str(report.get("kind","")),float(report.get("grade",0.0)),bool(report.get("career",false))):
			label(side,line,15,TEXT)
		label(side,"Gerçek temaslar",16,MINT,true)
		label(side,"Pas: %d/%d • Şut: %d • Şuttan gol: %d"%[data.pass_completed,data.pass_attempts,data.shot_attempts,data.goals],15)
	resized.connect(adapt)
	adapt()
	set_mode("heat")

func adapt()->void:
	if not is_instance_valid(body): return
	body.vertical=size.x<760
	if DisplayServer.get_name()!="headless" and OS.get_name()=="Android":
		var screen:=DisplayServer.screen_get_size()
		var safe:=DisplayServer.get_display_safe_area()
		if screen.x>0 and screen.y>0 and safe.size.x>0 and safe.size.y>0:
			outer.add_theme_constant_override("margin_left",maxi(14,roundi(safe.position.x*size.x/screen.x)+10))
			outer.add_theme_constant_override("margin_right",maxi(14,roundi((screen.x-safe.end.x)*size.x/screen.x)+10))
			outer.add_theme_constant_override("margin_top",maxi(14,roundi(safe.position.y*size.y/screen.y)+10))
			outer.add_theme_constant_override("margin_bottom",maxi(14,roundi((screen.y-safe.end.y)*size.y/screen.y)+10))
	pitch.custom_minimum_size.y=clampf(size.y*0.50,190,380)
	side.custom_minimum_size.x=220 if body.vertical else 250

func set_mode(value:String)->void:
	if value not in ["heat","pass","shot"]: return
	mode=value
	selected=-1
	refresh()

func step(direction:int)->void:
	var rows:Array=report.data.get("passes" if mode=="pass" else "shots",[])
	if mode=="heat" or rows.is_empty(): return
	selected=posmod(selected+1+direction,rows.size()+1)-1
	refresh()

func coordinate(p:Array)->String:
	return "—" if p.is_empty() else "%.1f, %.1f m"%[float(p[0]),float(p[1])]

func refresh()->void:
	for key in tab_buttons: tab_buttons[key].set_pressed_no_signal(key==mode)
	pitch.mode=mode
	pitch.selected=selected
	pitch.queue_redraw()
	var data:Dictionary=report.data
	prev.visible=mode!="heat"
	next.visible=mode!="heat"
	if data.is_empty():
		info.text="Ölçüm yok."
		detail.text=""
		prev.disabled=true
		next.disabled=true
		return
	if mode=="heat":
		info.text="Gerçek aktif süre: %.1f sn • Saha içi: %.1f sn • Saha dışı: %.1f sn"%[data.position_seconds,Analysis.heat_total(data),data.outside_seconds]
		detail.text="Soğuk ton = az süre • Sıcak ton = daha uzun kalış. Isı haritası gerçek fizik adımlarından oluşur."
		return
	var rows:Array=data.passes if mode=="pass" else data.shots
	var total:int=data.pass_attempts if mode=="pass" else data.shot_attempts
	prev.disabled=rows.is_empty()
	next.disabled=rows.is_empty()
	info.text="Son %d / %d gerçek temas • Kesik çizgi: amaçlanan hedef; düz ok: gerçekleşen sonuç noktası. Dışarıdaki noktalar sınırda gösterilir."%[rows.size(),total]
	if rows.is_empty():
		detail.text="Bu maçta bu tür bir temas kaydedilmedi."
	elif selected>=0:
		var row:Dictionary=rows[selected]
		detail.text="%d. kayıt • %d. dk • %s\nBaşlangıç: %s | Hedef: %s | Sonuç: %s"%[selected+1,row.minute,Analysis.result_label(row.result),coordinate(row.origin),coordinate(row.aim),coordinate(row.end)]
	else:
		detail.text="Tümü • Yeşil: başarılı/gol • Kırmızı: rakip/blok • Sarı: kaleci/direk/sekme • Mor: dışarı/ofsayt • Gri: kesildi. Tek tek görmek için SONRAKİ."

func close()->void:
	closed.emit()
	queue_free()
