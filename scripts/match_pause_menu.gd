extends CanvasLayer
## Local presentation layer. The match owns the pause/exit transaction;
## this node only captures intent and remains responsive at normal wall time.
const UI=preload("res://scripts/edo_career_ui.gd")
var game:Node3D
var title:Label
var detail:Label
var main_action:Button
var second_action:Button
var warning:Label
var confirming:=false

func setup(owner_match:Node3D)->void:
	game=owner_match
	layer=95
	process_mode=Node.PROCESS_MODE_ALWAYS

func _ready()->void:
	var mask:=ColorRect.new()
	mask.name="MatchPauseMask"
	mask.color=Color("#091322db")
	mask.mouse_filter=Control.MOUSE_FILTER_STOP
	mask.theme=UI.theme_for()
	add_child(mask)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	mask.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var insets:=Vector4(24,20,24,20)
	if is_instance_valid(game.controls):
		insets.x=maxf(insets.x,float(game.controls.inset)+16.0)
		insets.z=maxf(insets.z,float(game.controls.inset)+16.0)
		insets.y=maxf(insets.y,float(game.controls.safe_top)+12.0)
		insets.w=maxf(insets.w,float(game.controls.safe_bottom)+12.0)
	for pair in [["left",insets.x],["top",insets.y],["right",insets.z],["bottom",insets.w]]:
		margin.add_theme_constant_override("margin_"+str(pair[0]),roundi(pair[1]))
	var center:=CenterContainer.new()
	margin.add_child(center)
	var panel:=PanelContainer.new()
	panel.name="PauseCard"
	panel.custom_minimum_size.x=minf(560.0,maxf(320.0,get_viewport().get_visible_rect().size.x-insets.x-insets.z))
	panel.add_theme_stylebox_override("panel",UI.surface(20,UI.CARD,UI.STROKE,15))
	center.add_child(panel)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",10)
	panel.add_child(col)
	var brand:=HBoxContainer.new()
	col.add_child(brand)
	var logo:=TextureRect.new()
	logo.texture=preload("res://assets/branding/edo_main_192.png")
	logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size=Vector2(46,46)
	brand.add_child(logo)
	var header:=Label.new()
	header.text="EDO  /  MAÇ MENÜSÜ"
	header.add_theme_color_override("font_color",UI.MINT)
	header.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	brand.add_child(header)
	UI.badge(brand,"YEREL MAÇ" if game.lan_mode else "DURAKLATILDI",UI.BLUE if game.lan_mode else UI.MINT)
	title=label(col,"",28,UI.TEXT)
	title.name="PauseTitle"
	var score:=Label.new()
	score.name="PauseScore"
	score.text="%d - %d   •   %s"%[game.score[0],game.score[1],game.match_clock_text()]
	score.add_theme_font_override("font",UI.BOLD)
	score.add_theme_font_size_override("font_size",23)
	score.add_theme_color_override("font_color",UI.TEXT)
	col.add_child(score)
	detail=label(col,"",16,UI.MUTED)
	detail.name="PauseDetail"
	main_action=Button.new()
	main_action.name="PauseContinue"
	main_action.text="MAÇA DEVAM ET"
	UI.decorate_button(main_action,true,54)
	col.add_child(main_action)
	main_action.pressed.connect(main_pressed)
	second_action=Button.new()
	second_action.name="PauseExit"
	second_action.text="MAÇTAN ÇIK"
	UI.decorate_button(second_action,false,50)
	col.add_child(second_action)
	second_action.pressed.connect(second_pressed)
	warning=label(col,"",14,UI.AMBER)
	warning.name="PauseError"
	show_options()

func label(parent:Control,text:String,pixels:int,tint:Color)->Label:
	var line:=Label.new()
	line.text=text
	line.add_theme_font_override("font",UI.BOLD if pixels>=20 else UI.REGULAR)
	line.add_theme_font_size_override("font_size",pixels)
	line.add_theme_color_override("font_color",tint)
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(line)
	return line

func show_options()->void:
	confirming=false
	title.text="MAÇ MENÜSÜ" if game.lan_mode else "MAÇ DURAKLATILDI"
	detail.text="Wi-Fi maçı karşı taraf için devam ediyor. Menüdeyken yerel girdilerin gönderilmez." if game.lan_mode else "Oyun saati, fizik, animasyon ve ses durdu. Kariyer gelişimine maç tamamlanınca veya ayrılınca dönebilirsin."
	main_action.text="MAÇA DEVAM ET"
	second_action.text="MAÇTAN ÇIK"
	warning.text=""

func show_confirmation()->void:
	confirming=true
	title.text="MAÇTAN AYRIL?"
	detail.text=game.pause_exit_consequence()
	main_action.text="VAZGEÇ"
	second_action.text="AYRILMAYI ONAYLA"
	warning.text=""

func main_pressed()->void:
	if confirming: show_options()
	else: game.close_pause_menu()

func second_pressed()->void:
	if not confirming: show_confirmation()
	else: game.confirm_pause_exit()

func show_error(text:String)->void:
	warning.text=text

func back()->void:
	if confirming: show_options()
	else: game.close_pause_menu()

func _input(event:InputEvent)->void:
	# The paused match does not receive releases. Retire touch ownership
	# without creating a new kick or losing the next fresh press.
	if event is InputEventScreenTouch and (not event.pressed or event.canceled) and is_instance_valid(game.controls):
		game.controls.cancel_finger(event.index)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back()
