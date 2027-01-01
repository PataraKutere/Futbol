extends RefCounted
## Native low-cost EDO UI design tokens; no texture blur or new rendering pass.
const BASE=Color("#0f172a")
const CARD=Color("#1c2938")
const SUBTLE=Color("#172537")
const GLASS=Color("#0f172ae8")
const GLASS_ACTIVE=Color("#126d65ed")
const CONTROL_EDGE=Color("#9db9cb")
const CONTROL_ACTIVE_EDGE=Color("#7bf5df")
const ERROR=Color("#f4a9a7")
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
	var color:=Color("#128660") if primary else CARD
	if state=="hover": color=color.lightened(0.12)
	elif state=="pressed": color=color.darkened(0.12)
	elif state=="disabled": color=Color("#24303c")
	elif state=="active": color=Color("#166951")
	elif state=="focus": color=Color.TRANSPARENT
	var s:=surface(5,color,Color("#64e6b2") if primary or state=="active" else STROKE,10)
	s.set_content_margin(SIDE_LEFT,10)
	s.set_content_margin(SIDE_RIGHT,10)
	if state=="focus" or state=="active": s.set_border_width_all(2)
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
static func decorate_button(b:BaseButton,primary:bool=false,height:float=48)->void:
	b.custom_minimum_size.y=maxf(b.custom_minimum_size.y,height)
	b.add_theme_font_override("font",BOLD if primary else REGULAR)
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state,button_style(primary,"active" if state=="hover_pressed" else state))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,TEXT)
	b.add_theme_color_override("font_disabled_color",MUTED)

static func training_focus(mode:String)->String:
	return {"pass":"PAS","shot":"ŞUT","sprint":"HIZ / DAYANIKLILIK","dribble":"TOP SÜRME / ÇALIM"}.get(mode,"GENEL GELİŞİM")

static func archetype(stats:Dictionary)->String:
	# Descriptive only: derive from the actual measured attributes, never
	# give an unearned stat or alter the saved player's underlying values.
	var groups:=[["Teknik oyun kurucu",["pass","dribble"]],["Bitirici",["shot","physical"]],["Hızlı kanat",["speed","stamina"]],["Savunma uzmanı",["defense","physical"]]]
	var best:=-INF
	var worst:=INF
	var name_text:="Dengeli futbolcu"
	for row in groups:
		var score:=(float(stats.get(row[1][0],50))+float(stats.get(row[1][1],50)))*0.5
		if score>best: best=score; name_text=row[0]
		worst=minf(worst,score)
	return "Dengeli futbolcu" if best-worst<=3.0 else name_text

static func action_glass(active:bool,strong:bool)->Array[StyleBoxFlat]:
	var outer:=surface(0,GLASS_ACTIVE if active else GLASS,CONTROL_ACTIVE_EDGE if active or strong else CONTROL_EDGE,23)
	outer.set_border_width_all(2)
	outer.shadow_color=Color(0,0,0,0.38)
	outer.shadow_size=3
	outer.shadow_offset=Vector2(0,3)
	var inner:=surface(0,Color.TRANSPARENT,Color(1,1,1,0.22),18)
	return [outer,inner]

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
