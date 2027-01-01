extends RefCounted
## Native low-cost EDO UI design tokens; no texture blur or new rendering pass.
const BASE=Color("#0f172a")
const CARD=Color("#1c2938")
const STROKE=Color("#506274")
const ACTIVE=Color("#15b981")
const MINT=Color("#00e676")
const TEXT=Color("#f8fafc")
const MUTED=Color("#a9b5c6")
const BLUE=Color("#8fc9ed")
const AMBER=Color("#f2c567")
const REGULAR=preload("res://assets/hud/fonts/Inter-MenuRegular.ttf")
const BOLD=preload("res://assets/hud/fonts/Inter-MenuBold.ttf")
static func surface(padding:float=12.0,fill:Color=CARD,edge:Color=STROKE,radius:int=12)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(padding)
	return s
static func button_style(primary:bool=false,state:String="normal")->StyleBoxFlat:
	var color:=Color("#128660") if primary else Color("#24364a")
	if state=="hover": color=color.lightened(0.12)
	elif state=="pressed": color=color.darkened(0.12)
	elif state=="disabled": color=Color("#24303c")
	elif state=="focus": color=Color.TRANSPARENT
	var s:=surface(7,color,Color("#64e6b2") if primary else STROKE,8)
	s.set_content_margin(SIDE_LEFT,10)
	s.set_content_margin(SIDE_RIGHT,10)
	if state=="focus": s.set_border_width_all(2)
	return s
static func theme_for()->Theme:
	var t:Theme=preload("res://assets/hud/menu_theme.tres").duplicate()
	t.default_font=REGULAR
	t.default_font_size=16
	for kind in ["Label","Button","OptionButton","LineEdit","SpinBox"]:
		t.set_color("font_color",kind,TEXT)
	for kind in ["Button","OptionButton","LineEdit","SpinBox"]:
		for state in ["normal","hover","pressed","disabled","focus"]: t.set_stylebox(state,kind,button_style(false,state))
	t.set_stylebox("panel","PanelContainer",surface())
	return t
static func decorate_button(b:Button,primary:bool=false,height:float=48)->void:
	b.custom_minimum_size.y=height
	b.add_theme_font_override("font",BOLD if primary else REGULAR)
	for state in ["normal","hover","pressed","disabled","focus"]: b.add_theme_stylebox_override(state,button_style(primary,state))
static func badge(parent:Control,text:String,tint:Color=MINT)->Label:
	var box:=PanelContainer.new()
	box.add_theme_stylebox_override("panel",surface(5,Color("#142b34"),tint,6))
	parent.add_child(box)
	var l:=Label.new()
	l.text=text
	l.add_theme_font_size_override("font_size",13)
	l.add_theme_color_override("font_color",tint)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return l
static func stat_bar(parent:Control,value:float,color:Color=ACTIVE)->ProgressBar:
	var b:=ProgressBar.new()
	b.max_value=100.0
	b.value=value
	b.show_percentage=false
	b.custom_minimum_size.y=7
	b.add_theme_stylebox_override("background",surface(0,Color("#304354"),Color.TRANSPARENT,3))
	b.add_theme_stylebox_override("fill",surface(0,color,Color.TRANSPARENT,3))
	parent.add_child(b)
	return b
