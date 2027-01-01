extends Control
const UI=preload("res://scripts/edo_career_ui.gd")
static var initial_section:String=""
var market_layout:BoxContainer
var weekly_layout:BoxContainer
const SceneLoading=preload("res://scripts/scene_loading.gd")
const MatchAnalysisView=preload("res://scripts/match_analysis_view.gd")
const FormChart=preload("res://scripts/career_form_chart.gd")
var last_match_analysis_overlay:Control
var interview_overlay:Control
var office_overlay:Control
var office_grid:GridContainer
const ControlPreferences=preload("res://scripts/control_preferences.gd")

const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const Identity=preload("res://scripts/club_identity.gd")
const ClubKits=preload("res://scripts/club_kits.gd")
const Competitions=preload("res://scripts/competitions.gd")
const Profile=preload("res://scripts/profile.gd")
const Player=preload("res://scripts/player.gd")
const UI_FONT=preload("res://assets/hud/fonts/Inter-MenuRegular.ttf")
const UI_BOLD=preload("res://assets/hud/fonts/Inter-MenuBold.ttf")
const TEXT=UI.TEXT
const MUTED=UI.MUTED
const MINT=UI.MINT
const GREEN=UI.ACTIVE
const AMBER=Color("#f5c780")
const ROSE=Color("#f4a9a7")
const BLUE=Color("#90c9fa")
const STORY_CONTEXT={
	"signing":["İMZA MASASI","Kulüp basını"],"debut":["MAÇ SONU","Taraftar"],"competition":["TAKIM OTOBÜSÜ","Kaptan"],
	"goal":["BASIN ALANI","Muhabir"],"poor":["ANALİZ ODASI","Teknik direktör"],"pressure":["TAKIM OTOBÜSÜ","Kaptan"],
	"midseason":["KARİYER DEFTERİ","Sezon değerlendirmesi"],"final":["SEZON SONU","Altyapı hocası"],
	"prematch":["OYUNCU TÜNELİ","Kaptan"],"lineup":["ANTRENMAN SAHASI","Teknik direktör"],
	"transfer":["SOYUNMA ODASI","Takım arkadaşı"],"renewal":["İMZA MASASI","Kaptan"],"halftime":["DEVRE ARASI","Teknik direktör"],
	"first_start":["MAÇ SONU","Teknik direktör"],"comeback":["SOYUNMA ODASI","Kaptan"]
}
const ROLE_NAMES=Profile.ROLE_NAMES
const STADIUM_BACKGROUND="res://assets/hud/menu_stadium.webp"
var header:BoxContainer
var dashboard:BoxContainer
var show_all_seasons:=false
var portrait_view:SubViewport
var portrait_player:CharacterBody3D
var portrait_stage:Node3D
var portrait_camera:Camera3D
var portrait_key:=""
var portrait_mask:ShaderMaterial
var safe_margin:MarginContainer
var menu_stack:VBoxContainer
var base_safe_top:=14
var base_safe_bottom:=12
var base_safe_left:=22
var base_safe_right:=22
var last_display_stamp:=""
var next_display_check:=0
const ScreenInsets=preload("res://scripts/screen_insets.gd")
var back_to_top:Button
var navigation_tabs:Dictionary={}
var active_navigation:="overview"

var content:VBoxContainer
var info:Label
var scroll:ScrollContainer
var section_links:Dictionary={}
var market_dialog:ConfirmationDialog

func _ready() -> void:
	if Profile.current.is_empty():
		Profile.current=Profile.load_saved(Profile.save_path)
	if Profile.current.is_empty():
		SceneLoading.open.call_deferred(get_tree(),"res://creator.tscn")
		return
	Career.ensure()
	theme=UI.theme_for()
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var bg:=ColorRect.new()
	bg.name="CareerStadiumFallback"
	bg.color=UI.BASE
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if ResourceLoader.exists(STADIUM_BACKGROUND):
		var picture:=TextureRect.new()
		picture.name="CareerStadiumBackdrop"
		picture.texture=load(STADIUM_BACKGROUND)
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
		add_child(picture)
		picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim:=ColorRect.new()
	dim.color=Color(0.055,0.09,0.165,0.70)
	dim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	safe_margin=margin
	margin.name="CareerSafeArea"
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Android display insets are mapped to the logical viewport whenever
	# it resizes, rather than assuming a fixed 16:9 orientation.
	apply_safe_insets()
	var stack:=VBoxContainer.new()
	menu_stack=stack
	stack.add_theme_constant_override("separation",12)
	margin.add_child(stack)
	var header_card:=PanelContainer.new()
	header_card.name="CareerHeader"
	header_card.add_theme_stylebox_override("panel",glass(10,Color(0.055,0.105,0.18,0.94)))
	stack.add_child(header_card)
	header=BoxContainer.new()
	header.add_theme_constant_override("separation",12)
	header_card.add_child(header)
	scroll=ScrollContainer.new()
	scroll.name="CareerScroll"
	scroll.scroll_deadzone=10
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",12)
	scroll.add_child(content)
	var up:=button(self,"↑ Başa",jump_to.bind("overview"))
	back_to_top=up
	up.name="CareerBackToTop"
	up.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	up.z_index=20
	apply_safe_insets()
	# Keep the longstanding scene-level jump button index for native tests.
	move_child(up,2)
	up.hide()
	scroll.get_v_scroll_bar().value_changed.connect(func(value):
		up.visible=value>120
		sync_navigation_to_scroll())
	resized.connect(apply_responsive)
	last_display_stamp=ScreenInsets.display_stamp()
	set_process(OS.get_name()=="Android")
	render()
	var first_section:=str(get_tree().get_meta("edo_home_section",initial_section))
	if get_tree().has_meta("edo_home_section"): get_tree().remove_meta("edo_home_section")
	initial_section=""
	if first_section=="journal": first_section="journey"
	if not first_section.is_empty(): jump_to.call_deferred(first_section)

func glass(padding:float=14.0,background:Color=Color(0.11,0.16,0.22,0.94))->StyleBoxFlat:
	var style:=UI.surface(padding,background,UI.STROKE,13)
	style.shadow_color=Color(0,0.02,0.06,0.3)
	style.shadow_size=4
	style.shadow_offset=Vector2(0,3)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_content_margin(side,padding)
	return style

func label(parent:Control,value:String,px:int=16,color:Color=TEXT)->Label:
	var l:=Label.new()
	l.text=value
	l.add_theme_font_override("font",UI_BOLD if px>=20 else UI_FONT)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func one_line(parent:Control,value:String,px:int=16,color:Color=TEXT)->Label:
	var l:=label(parent,value,px,color)
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.tooltip_text=value
	return l

func button(parent:Control,value:String,callback:Callable,primary:bool=false)->Button:
	var b:=Button.new()
	b.text=value
	UI.decorate_button(b,primary,40)
	b.add_theme_font_size_override("font_size",16)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func panel(parent:Control,weight:float=1.0,padding:float=14.0,subtle:bool=false)->VBoxContainer:
	var box:=PanelContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio=weight
	box.add_theme_stylebox_override("panel",glass(padding,Color(0.08,0.14,0.20,0.89) if subtle else Color(0.11,0.16,0.22,0.96)))
	parent.add_child(box)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",7)
	box.add_child(col)
	return col

func section(parent:Control,title:String)->Label:
	return label(parent,title,14,MINT)

func divider(parent:Control)->void:
	var line:=ColorRect.new()
	line.color=Color("#617e9e45")
	line.custom_minimum_size.y=1
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

func meter(parent:Control,value:float,maximum:float,fill:Color=MINT)->ProgressBar:
	var bar:=ProgressBar.new()
	bar.max_value=maxf(1.0,maximum)
	bar.value=value
	bar.show_percentage=false
	bar.custom_minimum_size.y=8
	var base:=StyleBoxFlat.new()
	base.bg_color=Color("#233751")
	base.set_corner_radius_all(4)
	var accent:=StyleBoxFlat.new()
	accent.bg_color=fill
	accent.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background",base)
	bar.add_theme_stylebox_override("fill",accent)
	parent.add_child(bar)
	return bar

func metric(parent:Control,value:String,title:String)->Label:
	var cell:=panel(parent,1,6,true)
	var amount:=label(cell,value,22,TEXT)
	amount.autowrap_mode=TextServer.AUTOWRAP_OFF
	amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var caption:=label(cell,title,13,MUTED)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return amount

func pair_labels(parent:Control,caption:String,value:String)->void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	parent.add_child(row)
	var left:=label(row,caption,14,MUTED)
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var right:=label(row,value,15,TEXT)
	right.autowrap_mode=TextServer.AUTOWRAP_OFF
	right.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

# Only verified authentic art is displayed as a crest. Missing art receives
# plain abbreviation text, never a newly invented shield.
func badge(parent:Control,club_data:Dictionary,extent:float=58)->Control:
	var id:=str(club_data.get("id",""))
	var art:=Identity.texture_for(id)
	if art!=null:
		var crest:=TextureRect.new()
		crest.name="ClubCrest"
		crest.texture=art
		crest.tooltip_text=str(club_data.get("name",""))+(" • bayrak" if Identity.artwork_kind(id)=="national_flag" else (" • EDO özgün arma" if Identity.artwork_kind(id)=="custom_crest" else " • kulüp arması"))
		crest.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		crest.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest.custom_minimum_size=Vector2.ONE*extent
		crest.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		crest.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		crest.mouse_filter=Control.MOUSE_FILTER_IGNORE
		parent.add_child(crest)
		return crest
	var short_name:=str(club_data.get("short",str(club_data.get("name","")).left(3).to_upper()))
	var mark:=label(parent,short_name,roundi(extent*0.27),MUTED)
	mark.name="ClubTextOnly"
	mark.custom_minimum_size=Vector2.ONE*extent
	mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	mark.tooltip_text=str(club_data.get("name",""))+" • Arma mevcut değil"
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return mark

func build_portrait(p:Dictionary,club_data:Dictionary)->void:
	var key:="%s:%s:%s:%s:%s:%s:%s:%s:%s"%[p.get("face"),p.get("skin"),p.get("hair"),p.get("hair_color"),p.get("height"),p.get("weight"),p.get("role"),p.get("number"),club_data.get("id","")]
	if is_instance_valid(portrait_view) and key==portrait_key: return
	portrait_key=key
	if not is_instance_valid(portrait_view):
		portrait_view=SubViewport.new()
		portrait_view.name="CareerPortraitRender"
		portrait_view.own_world_3d=true
		portrait_view.size=Vector2i(256,256)
		portrait_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(portrait_view)
		portrait_stage=Node3D.new()
		portrait_view.add_child(portrait_stage)
		var world:=WorldEnvironment.new()
		var env:=Environment.new()
		env.background_mode=Environment.BG_COLOR
		env.background_color=Color("#20334d")
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color("#e5e9f8")
		env.ambient_light_energy=0.85
		world.environment=env
		portrait_stage.add_child(world)
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=Vector3(-32,145,0)
		light.light_energy=1.25
		portrait_stage.add_child(light)
		portrait_camera=Camera3D.new()
		portrait_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		portrait_stage.add_child(portrait_camera)
		portrait_camera.current=true
		var shader:=Shader.new()
		shader.code="shader_type canvas_item; void fragment(){vec4 px=texture(TEXTURE,UV);float mask=1.0-smoothstep(0.485,0.5,length(UV-vec2(0.5)));COLOR=vec4(px.rgb,px.a*mask);}"
		portrait_mask=ShaderMaterial.new()
		portrait_mask.shader=shader
	if is_instance_valid(portrait_player):
		portrait_stage.remove_child(portrait_player)
		portrait_player.queue_free()
	portrait_player=Player.new()
	var kit_color:=Color(str(club_data.get("color","#2982c9")))
	portrait_player.setup(0,Vector3.ZERO,p.get("role","ST")=="GK",int(p.get("number",9)),Profile.clean(p),kit_color,ClubKits.profile(str(club_data.get("id","")),kit_color))
	portrait_stage.add_child(portrait_player)
	portrait_player.collision_layer=0
	portrait_player.collision_mask=0
	portrait_player.rotation.y=PI
	var stature:=float(p.get("height",178))/178.0
	portrait_camera.size=0.70*stature
	portrait_camera.position=Vector3(0,1.54*stature,2.0)
	portrait_camera.look_at(Vector3(0,1.54*stature,0))
	portrait_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func avatar(parent:Control,extent:float)->TextureRect:
	var image:=TextureRect.new()
	image.texture=portrait_view.get_texture()
	image.material=portrait_mask
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size=Vector2.ONE*extent
	image.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	image.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

func apply_safe_insets()->void:
	if not is_instance_valid(safe_margin): return
	var insets:=ScreenInsets.live_padding(size,Vector4(22,14,22,12),Vector4(12,6,12,6))
	base_safe_left=ceili(insets.x)
	base_safe_top=ceili(insets.y)
	base_safe_right=ceili(insets.z)
	base_safe_bottom=ceili(insets.w)
	safe_margin.add_theme_constant_override("margin_left",base_safe_left)
	safe_margin.add_theme_constant_override("margin_right",base_safe_right)
	safe_margin.add_theme_constant_override("margin_top",base_safe_top+roundi(clampf((size.y-576.0)*0.18,0.0,34.0)))
	safe_margin.add_theme_constant_override("margin_bottom",base_safe_bottom)
	if is_instance_valid(back_to_top):
		back_to_top.offset_left=-float(base_safe_right+110)
		back_to_top.offset_right=-float(base_safe_right)
		back_to_top.offset_top=-float(base_safe_bottom+52)
		back_to_top.offset_bottom=-float(base_safe_bottom+8)

func _process(_dt:float)->void:
	var now:=Time.get_ticks_msec()
	if now<next_display_check: return
	next_display_check=now+250
	var stamp:=ScreenInsets.display_stamp()
	if stamp!=last_display_stamp:
		last_display_stamp=stamp
		apply_responsive()

func apply_responsive()->void:
	var width:=size.x
	if width<=0 and get_viewport()!=null: width=get_viewport_rect().size.x
	apply_safe_insets()
	var usable_width:=width-float(base_safe_left+base_safe_right)
	if is_instance_valid(header): header.vertical=usable_width<856.0
	if is_instance_valid(dashboard):
		dashboard.vertical=usable_width<746.0
		dashboard.custom_minimum_size.y=maxf(0.0,size.y*.736) if not dashboard.vertical else 0.0
		# Short landscape widths wrap more text. Reclaim decorative gaps
		# rather than reducing type or the 40px touch targets.
		var compact:=not dashboard.vertical and usable_width<1100.0 and size.y<=620.0
		for card in dashboard.get_children():
			if not card is PanelContainer: continue
			var surface:StyleBox=card.get_theme_stylebox("panel")
			surface.set_content_margin(SIDE_TOP,8.0 if compact else 12.0)
			surface.set_content_margin(SIDE_BOTTOM,8.0 if compact else 12.0)
			var stack:VBoxContainer=card.get_child(0)
			stack.add_theme_constant_override("separation",4 if compact else 5)
	if is_instance_valid(office_grid): office_grid.columns=3 if usable_width>=1060.0 else 1
	if is_instance_valid(market_layout): market_layout.vertical=usable_width<1080.0
	if is_instance_valid(weekly_layout): weekly_layout.vertical=usable_width<890.0
	if is_instance_valid(menu_stack):
		menu_stack.add_theme_constant_override("separation",12+roundi(clampf((size.y-576.0)*0.065,0.0,12.0)))
	if is_instance_valid(scroll): sync_navigation_to_scroll.call_deferred()

func navigation_button(parent:Control,title:String,callback:Callable,id:String,section_id:String="")->Button:
	var nav:=button(parent,title,callback)
	nav.name=id
	nav.add_theme_font_size_override("font_size",14)
	nav.custom_minimum_size=Vector2(72,44)
	nav.size_flags_horizontal=Control.SIZE_SHRINK_END
	if not section_id.is_empty():
		nav.toggle_mode=true
		var active:=glass(6,Color("#166951"))
		active.shadow_size=0
		active.border_color=Color("#6ff5b2")
		active.set_border_width_all(2)
		nav.add_theme_stylebox_override("pressed",active)
		nav.add_theme_stylebox_override("hover_pressed",active)
		nav.add_theme_color_override("font_pressed_color",Color("#e8fff5"))
		navigation_tabs[section_id]=nav
		nav.set_pressed_no_signal(active_navigation==section_id)
	return nav

func mark_navigation(section_id:String)->void:
	active_navigation=section_id
	for key in navigation_tabs:
		var nav:Button=navigation_tabs[key]
		if is_instance_valid(nav): nav.set_pressed_no_signal(str(key)==section_id and not nav.disabled)

func sync_navigation_to_scroll()->void:
	if not is_instance_valid(scroll): return
	var best:="overview"
	var best_y:=-1.0
	var top:=float(scroll.scroll_vertical)+12.0
	for key in navigation_tabs:
		var target:Variant=section_links.get(key)
		var nav:Button=navigation_tabs[key]
		if is_instance_valid(target) and not nav.disabled and target.position.y<=top and target.position.y>=best_y:
			best=str(key)
			best_y=target.position.y
	# Mark training when reaching the bottom, even on a short last panel.
	var bar:=scroll.get_v_scroll_bar()
	if top>12.0 and bar.value>=bar.max_value-bar.page-1.0 and section_links.has("training"):
		best="training"
	mark_navigation(best)

func render_header(p:Dictionary,d:Dictionary,c:Dictionary)->void:
	for child in header.get_children():
		header.remove_child(child)
		child.queue_free()
	navigation_tabs.clear()
	var identity:=HBoxContainer.new()
	identity.name="CareerHeaderIdentity"
	identity.add_theme_constant_override("separation",10)
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.size_flags_stretch_ratio=0.66
	header.add_child(identity)
	avatar(identity,46).name="CareerHeaderAvatar"
	var words:=VBoxContainer.new()
	words.add_theme_constant_override("separation",0)
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_child(words)
	label(words,"KARİYERİM",24,TEXT)
	var club_text:=str(c.get("name","Akademi seç"))
	one_line(words,str(p.first)+" "+str(p.last)+"  •  "+club_text,14,MUTED)
	var nav:=HFlowContainer.new()
	nav.name="CareerNavigation"
	nav.add_theme_constant_override("h_separation",6)
	nav.add_theme_constant_override("v_separation",6)
	nav.alignment=FlowContainer.ALIGNMENT_END
	nav.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nav.size_flags_stretch_ratio=1.95
	header.add_child(nav)
	navigation_button(nav,"Özet",jump_to.bind("overview"),"CareerJumpOverview","overview")
	var training_nav:=navigation_button(nav,"Antrenman",jump_to.bind("training"),"CareerJumpTraining","training")
	training_nav.disabled=Career.active_fixture_locked()
	navigation_button(nav,"Günlük",jump_to.bind("journey"),"CareerJumpJourney","journey").tooltip_text="Kariyer günlüğü ve maç ayrıntıları"
	var league_btn:=navigation_button(nav,"Lig",jump_to.bind("league"),"CareerJumpMarket","league")
	league_btn.tooltip_text="Lig tablosu ve sezon hedefleri"
	league_btn.disabled=d.stage not in ["professional","retired"]
	var edit_button:=navigation_button(nav,"Futbolcum",func():
		if not Career.active_fixture_locked(): SceneLoading.open(get_tree(),"res://creator.tscn"),"CareerEditProfile")
	edit_button.disabled=d.stage=="retired" or Career.active_fixture_locked()
	navigation_button(nav,"Kariyer seç",select_slot,"CareerSelectSlot")

func atmosphere_settings(parent:Control)->void:
	var atmosphere_row:=HBoxContainer.new()
	atmosphere_row.add_theme_constant_override("separation",12)
	parent.add_child(atmosphere_row)
	var atmosphere_label:=label(atmosphere_row,"Sonraki maç atmosferi",16,MUTED)
	atmosphere_label.mouse_filter=Control.MOUSE_FILTER_PASS
	atmosphere_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var atmosphere_choice:=OptionButton.new()
	atmosphere_choice.name="CareerMatchAtmosphere"
	atmosphere_choice.disabled=Career.active_fixture_locked()
	atmosphere_choice.custom_minimum_size=Vector2(170,40)
	for atmosphere_label_text in ControlPreferences.ATMOSPHERE_LABELS:
		atmosphere_choice.add_item(atmosphere_label_text)
	atmosphere_choice.select(ControlPreferences.ATMOSPHERE_MODES.find(ControlPreferences.get_atmosphere()))
	atmosphere_row.add_child(atmosphere_choice)
	atmosphere_choice.item_selected.connect(func(index:int):
		if Career.active_fixture_locked(): return
		var result:=ControlPreferences.set_atmosphere(ControlPreferences.ATMOSPHERE_MODES[index])
		if result!=OK:
			atmosphere_label.text="Stadyum atmosferi kaydedilemedi."
			atmosphere_choice.select(ControlPreferences.ATMOSPHERE_MODES.find(ControlPreferences.get_atmosphere()))
		else:
			atmosphere_label.text="Sonraki maç atmosferi"
	)

func render() -> void:
	section_links.clear()
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var d:=Career.current
	var p:=Career.effective_profile(Profile.current,d)
	var c:=Career.club(d.club)
	build_portrait(p,c)
	render_header(p,d,c)
	if Career.active_fixture_locked():
		var locked:=panel(content,1,9,true)
		locked.get_parent().name="CareerFixtureLocked"
		label(locked,"DEVAM EDEN MAÇ • GELİŞİM KİLİTLİ",18,UI.MINT)
		label(locked,"Kayıtlı karşılaşmanı bitir veya maç menüsünden ayrıl. Puan dağıtımı, profil ve antrenman bu sırada kapalı.",14,MUTED)
		if Career.session.has("resume"):
			var resume_action:=button(locked,"KAYITLI MAÇA DEVAM ET",launch,true)
			resume_action.name="CareerResumeLocked"
			resume_action.custom_minimum_size.y=48
	dashboard=BoxContainer.new()
	dashboard.name="CareerDashboard"
	dashboard.add_theme_constant_override("separation",12)
	content.add_child(dashboard)
	section_links["overview"]=dashboard
	var left:=panel(dashboard,1,12)
	left.get_parent().name="CareerProfileCard"
	left.add_theme_constant_override("separation",5)
	var middle:=panel(dashboard,1,12)
	middle.get_parent().name="CareerClubCard"
	middle.add_theme_constant_override("separation",5)
	var right:=panel(dashboard,1,12)
	right.get_parent().name="CareerEvaluationCard"
	right.add_theme_constant_override("separation",5)
	section(left,"FUTBOLCUM")
	var player_row:=HBoxContainer.new()
	player_row.add_theme_constant_override("separation",10)
	left.add_child(player_row)
	avatar(player_row,76).name="CareerPlayerAvatar"
	var player_labels:=VBoxContainer.new()
	player_labels.add_theme_constant_override("separation",1)
	player_labels.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	player_row.add_child(player_labels)
	one_line(player_labels,p.first+" "+p.last,20,TEXT).name="CareerPlayerName"
	one_line(player_labels,"%s • %d yaş • #%d" % [ROLE_NAMES.get(p.role,p.role),p.age,p.number],14,MUTED).name="CareerAge"
	var overall:=label(player_labels,"%d GEN" % Profile.rating(p),36,MINT)
	overall.autowrap_mode=TextServer.AUTOWRAP_OFF
	overall.name="CareerOverall"
	divider(left)
	pair_labels(left,"Seviye %d" % d.level,"%d gelişim puanı" % d.skill_points)
	var xp_bar:=meter(left,Career.xp_goal(d.level) if d.level>=99 else d.xp,Career.xp_goal(d.level),Color("#50cdb6"))
	xp_bar.name="CareerXPBar"
	label(left,"XP %d / %d" % [d.xp,Career.xp_goal(d.level)] if d.level<99 else "Azami seviye",13,MUTED)
	pair_labels(left,"TD güveni","%d / 100" % d.trust)
	meter(left,d.trust,100,Color("#46da8a")).name="CareerTrustBar"
	var state:=Career.selection(d)
	var status:String={"trial":"Altyapı / seçme","offer":"Sözleşme teklifi","starter":"İlk 11","bench":"Yedek kulübesi","reserve":"Rezerv kadro","retired":"Emekli"}[state]
	var lineup:=panel(left,1,7,true)
	pair_labels(lineup,"Kadro durumu",status)
	if d.stage=="professional" and int(p.age)>30:
		label(lineup,Career.Lifecycle.phase(int(p.age))+" • Hız/dayanıklılık yaşla azalır.",13,MUTED).name="CareerAgePhase"
	if d.stage=="professional":
		var comp:=Career.RoleForm.competition(d,str(p.role))
		var depth:=Career.Selection.lineup(d,str(p.role),Career.RoleForm.starter(d,str(p.role)))
		pair_labels(lineup,"Forma rekabeti","%d / %d" % [depth.score,depth.required])
		if depth.ready:
			pair_labels(lineup,"Mevki sırası","%d. aday" % depth.rank)
			label(lineup,"Son %d maç • %.1f dk* • %.1f reyting" % [depth.form.fixtures,depth.form.minutes,depth.form.grade],13,MUTED).name="CareerLineupEvidence"
			label(lineup,"*Referans oyun süresi • "+("Kulübün bu mevkiye ihtiyacı var" if depth.need else "Mevki rekabeti yüksek"),13,MUTED)
		label(lineup,"Son %d maç formu: %d/100" % [comp.samples,comp.form] if comp.uses_form else "Yeni mevki formu: %d / 3 maç" % comp.samples,13,MUTED)
	var stats:=HBoxContainer.new()
	stats.add_theme_constant_override("separation",6)
	left.add_child(stats)
	metric(stats,str(d.matches),"Pro. maç")
	metric(stats,str(d.goals),"Gol")
	metric(stats,str(d.assists),"Asist")
	if d.stage=="professional":
		label(left,"Soğukkanlılık %d/100 • Sakatlık riski %d%%" % [d.composure,roundi(float(d.injury_risk)*100)],13,MUTED)
		pair_labels(left,"Oyun içi bakiye","₺%d" % d.wallet)
		pair_labels(left,"Piyasa değeri","₺%d" % Career.market_value(Profile.current,d))
	elif d.stage=="retired":
		pair_labels(left,"Kariyer kazancı","₺%d" % d.earnings)
		pair_labels(left,"Milli maç / kupa","%d / %d" % [d.national_caps,d.trophies.size()])
	section(middle,"KULÜBÜM")
	if c.is_empty():
		label(middle,"Akademini seç",23)
	else:
		var club_row:=HBoxContainer.new()
		club_row.add_theme_constant_override("separation",10)
		middle.add_child(club_row)
		badge(club_row,c,61).name="CareerClubBadge"
		var club_words:=VBoxContainer.new()
		club_words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		club_words.add_theme_constant_override("separation",3)
		club_row.add_child(club_words)
		one_line(club_words,c.name,22,TEXT)
		one_line(club_words,str(c.get("level","Kulüp")),14,MUTED)
		divider(middle)
	if d.stage=="academy":
		section(middle,"SEÇMELER")
		for club in Career.academy_clubs():
			var chosen:bool=d.club==club.id
			button(middle,("✓ " if chosen else "")+club.name+" • "+str(club.threshold),func():if_choose(club.id),chosen).disabled=Career.active_fixture_locked()
		if not c.is_empty():
			label(middle,"Seçme: %d / 2  •  Gerekli ort. %.2f" % [d.trial_count,c.threshold],16)
			var trial_button:=button(middle,"MAÇA DEVAM ET" if Career.session.has("resume") else "SEÇME MAÇINA ÇIK",launch,true)
			trial_button.name="CareerMatchPrimary"
			trial_button.custom_minimum_size.y=52
			trial_button.disabled=not d.story_pending.is_empty() and not Career.session.has("resume")
			if d.story_pending.get("kind","")=="injury":
				label(middle,"SAĞLIK KARARI: Hafif sakatlık",20,Color("#ffcf83"))
				label(middle,"Dinlenme seçmeyi erteler; oynarsan geçici fizik ve hız kaybı olur.",16)
				button(middle,"Dinlen ve seçmeyi ertele",decide_story.bind("rest"),true)
				button(middle,"Riske rağmen oyna",decide_story.bind("play"))
			elif d.story_pending.get("kind","")=="tactics":
				label(middle,"SEÇME KARARI: Pas yaklaşımı",20,Color("#72eac3"))
				button(middle,"Risk al: baskıda kilit pas",decide_story.bind("risk"),true)
				button(middle,"Güvenli pasla topu koru",decide_story.bind("safe"))
			if not d.story_tactic.is_empty():
				label(middle,"Maç hedefi: "+("Baskıda kilit pas" if d.story_tactic=="risk" else "En az 3 pas, %75 isabet, en fazla 1 kayıp"),16,Color("#72eac3"))
	elif d.stage=="offer":
		label(middle,"İlk profesyonel sözleşme",20,Color("#72eac3"))
		label(middle,"1 sezon\nAylık oyun içi maaş: ₺%d" % c.salary,20)
		var agreement:=button(middle,"SÖZLEŞMEYİ İMZALA",accept,true)
		agreement.name="CareerMatchPrimary"
		agreement.custom_minimum_size.y=52
	elif d.stage=="retired":
		section(middle,"KARİYER TAMAMLANDI")
		label(middle,"%d yaşında emekli oldun" % int(d.retirement.age),23,MINT).name="CareerRetiredSummary"
		label(middle,"%d sezon • %d profesyonel maç • %d gol • %d asist" % [int(d.retirement.season),d.matches,d.goals,d.assists],17,TEXT)
		label(middle,"Bu yuva artık bir kariyer arşivi. Geçmiş maç ve sezon verilerin korunur.",15,MUTED)
		var archive_button:=button(middle,"KARİYER GEÇMİŞİ",jump_to.bind("journey"),true)
		archive_button.name="CareerRetiredHistory"
		archive_button.custom_minimum_size.y=52
	else:
		pair_labels(middle,"Sözleşme","%d sezon • ₺%d/ay" % [d.contract.get("seasons",1),d.contract.get("salary",0)])
		if d.league.finished and not Career.session.has("resume"):
			section(middle,"SEZON SONU")
			label(middle,"Sezon tamamlandı",22,MINT)
			if Career.Lifecycle.must_retire(Profile.current,d):
				label(middle,"Futbolculuk yaş sınırına geldin. Kariyer kayıtların silinmez.",16,MUTED)
				button(middle,"KARİYERİ TAMAMLA",review_retirement,true).name="CareerRetireButton"
			else:
				label(middle,"Transfer dönemi açıldı. Sözleşme tekliflerini değerlendirebilirsin.",16,MUTED)
				var market_button:=button(middle,"TRANSFER TEKLİFLERİ",jump_to.bind("market"),true)
				market_button.name="CareerMatchPrimary"
				market_button.custom_minimum_size.y=52
				if Career.Lifecycle.can_retire(Profile.current,d):
					button(middle,"Emekliliği değerlendir",review_retirement).name="CareerRetireButton"
		else:
			var resume:=Career.session.has("resume")
			var fixture:Dictionary=Career.session if resume else League.next_fixture(d.league,d.club)
			var enemy:=Identity.identity(str(fixture.get("opponent","")))
			var opponent_label:=str(enemy.get("name",fixture.get("opponent_name","")))
			var is_reserve:bool=state=="reserve" if not resume else fixture.get("kind","")=="reserve"
			var fixture_card:=panel(middle,1,8,true)
			fixture_card.get_parent().name="CareerNextFixture"
			section(fixture_card,"DEVAM EDEN MAÇ" if resume else "SIRADAKİ MAÇ")
			var duel:=HBoxContainer.new()
			duel.add_theme_constant_override("separation",8)
			fixture_card.add_child(duel)
			var match_club:=c
			if fixture.get("kind","")=="national":
				match_club=Identity.identity(str(fixture.get("country",p.country)))
			badge(duel,match_club,34)
			var versus:=label(duel,"VS",15,MUTED)
			versus.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			versus.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			if not opponent_label.is_empty():
				var opponent_data:=enemy.duplicate()
				opponent_data["name"]=opponent_label
				opponent_data["color"]=str(fixture.get("enemy_color",enemy.get("color","#9baec4")))
				badge(duel,opponent_data,34)
			elif is_reserve:
				label(duel,"Rezerv",16,TEXT)
			var opponent_text:=label(fixture_card,"Rezerv takımı" if is_reserve else ("Rakip: "+opponent_label if not opponent_label.is_empty() else "Rakip bilgisi yok"),18,TEXT)
			opponent_text.name="CareerFixtureOpponent"
			opponent_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			var match_context:=""
			if not is_reserve:
				if fixture.has("label"):
					match_context=str(fixture.label)
				elif fixture.has("week"):
					match_context="Hafta %d / %d • %s" % [fixture.week,League.WEEKS,"Ev sahibi" if fixture.get("home",true) else "Deplasman"]
			if match_context.is_empty():
				match_context="Forma rekabeti" if is_reserve else "Maç oturumu"
			var context_label:=label(fixture_card,match_context,14,MUTED)
			context_label.name="CareerFixtureContext"
			context_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			var sports_context:Dictionary=fixture.get("context",{})
			var match_hint:="Rezerv maçları teknik direktör güvenini etkiler." if is_reserve else ("Kaldığın maçtan devam et." if resume else "Sonuç doğrudan lig tablosuna işlenir.")
			if not sports_context.is_empty() and not is_reserve and not resume:
				var opponent_form:Dictionary=sports_context.get("opponent_form",{})
				var form_results:Array=opponent_form.get("results",[])
				var recent_text:String="Son maç yok" if form_results.is_empty() else " ".join(PackedStringArray(form_results))
				match_hint=str(sports_context.get("stake","Lig maçı"))+" • Rakip formu: "+recent_text
			var match_button:=button(middle,"REZERV MAÇINA ÇIK" if is_reserve and not resume else "MAÇA DEVAM ET",launch,true)
			match_button.name="CareerMatchPrimary"
			match_button.custom_minimum_size.y=52
			match_button.add_theme_font_size_override("font_size",18)
			match_button.disabled=not d.story_pending.is_empty() and not resume
			if is_reserve and not resume and d.story_pending.is_empty():
				button(middle,"A takımın haftasını simüle et",review_reserve_week).name="CareerReserveAdvance"
			var stakes:=label(middle,match_hint,13,MINT if not sports_context.is_empty() and not resume else MUTED)
			stakes.name="CareerFixtureStakes"
			stakes.max_lines_visible=2
			stakes.tooltip_text=match_hint
			if d.story_pending.get("kind","")=="injury":
				label(middle,"SAĞLIK KARARI: Hafif sakatlık",20,Color("#ffcf83"))
				label(middle,"Dinlenirsen lig maçı sensiz simüle edilir. Oynarsan geçici olarak hız, fizik ve dayanıklılık düşer; risk artar.",16)
				button(middle,"Dinlen ve maçı kaçır",decide_story.bind("rest"),true)
				button(middle,"Riske rağmen oyna",decide_story.bind("play"))
			elif d.story_pending.get("kind","")=="tactics":
				label(middle,"TAKTİK KARARI",20,Color("#72eac3"))
				label(middle,"Bir sonraki lig maçındaki gerçek pas performansın güvenini ve soğukkanlılığını değiştirecek.",16)
				button(middle,"Risk al: baskıda kilit pas",decide_story.bind("risk"),true)
				button(middle,"Güvenli pasla topu koru",decide_story.bind("safe"))
			if not d.story_tactic.is_empty():
				label(middle,"Maç hedefi: "+("Baskıda kilit pas" if d.story_tactic=="risk" else "En az 3 pas, %75 isabet ve en fazla 1 kayıp"),16,Color("#72eac3"))
	if d.stage=="professional" and Career.national_callup(Profile.current,d).get("status","")=="invited":
		button(middle,"MİLLİ TAKIM DAVETİN VAR",jump_to.bind("competitions")).name="CareerCallupNotice"
	if d.stage in ["academy","professional"] and not c.is_empty() and (d.stage=="academy" or not d.league.get("finished",false)):
		var task:=Career.RoleForm.assignment(str(p.role),str(Career.session.get("kind",state)) if Career.session.has("resume") else state)
		var objective_card:=panel(middle,1,10,true)
		section(objective_card,"TD GÖREVİ")
		var coach_task:=label(objective_card,str(task.title),17,TEXT)
		coach_task.name="CareerRoleTask"
		label(objective_card,"%s: %d • Pozisyon kalitesi: ≥%d/100" % [task.metric,task.target,task.zone],14,MUTED)
	section(right,"SON DEĞERLENDİRME")
	var last:Dictionary=d.last
	var e:Dictionary=last.get("stats",{})
	var has_duration:=e.has("seconds")
	# Legacy matches may have a real saved rating without a duration field.
	# Do not invent 0 minutes or erase that evidence.
	var played:=float(e.get("seconds",0.0))>=1.0 if has_duration else float(last.get("rating",0.0))>0.0
	if last.is_empty():
		var empty:=panel(right,1,12,true)
		label(empty,"İlk maç bekleniyor",24,TEXT).name="CareerEvaluationEmpty"
		label(empty,"Sahaya çıktığında maç puanın, katkın ve teknik direktör değerlendirmen burada yer alacak.",15,MUTED)
	elif not played:
		var unused:=panel(right,1,12,true)
		label(unused,"Süre almadın" if has_duration else "Süre bilgisi yok",24,TEXT).name="CareerEvaluationNoMinutes"
		var score:Array=last.get("score",[])
		if score.size()>=2:
			label(unused,"Takım skoru  %d - %d"%[score[0],score[1]],20,MINT).name="CareerLastScore"
		label(unused,"Bu maçta kişisel performans puanı veya saha istatistiği oluşmadı.",15,MUTED)
		var previous_feedback:=str(d.get("coach_feedback",""))
		if not previous_feedback.is_empty(): label(unused,previous_feedback,14,TEXT)
	else:
		var grade_row:=HBoxContainer.new()
		grade_row.add_theme_constant_override("separation",8)
		right.add_child(grade_row)
		var rating_words:=VBoxContainer.new()
		rating_words.add_theme_constant_override("separation",1)
		rating_words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grade_row.add_child(rating_words)
		label(rating_words,"MAÇ PUANI",12,MUTED)
		var grade_line:=HBoxContainer.new()
		grade_line.add_theme_constant_override("separation",3)
		rating_words.add_child(grade_line)
		var grade:=label(grade_line,"%.1f" % last.rating,40,MINT)
		grade.autowrap_mode=TextServer.AUTOWRAP_OFF
		grade.name="CareerLastRating"
		var grade_scale:=label(grade_line,"/ 10",18,MUTED)
		grade_scale.name="CareerRatingScale"
		grade_scale.autowrap_mode=TextServer.AUTOWRAP_OFF
		grade_scale.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
		grade_row.add_child(VSeparator.new())
		var result_words:=VBoxContainer.new()
		result_words.add_theme_constant_override("separation",1)
		result_words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grade_row.add_child(result_words)
		label(result_words,"SKOR",12,MUTED)
		var score:Array=last.get("score",[])
		label(result_words,"%d - %d" % [score[0],score[1]] if score.size()>=2 else "—",25,TEXT).name="CareerLastScore"
		if score.size()>=2:
			var result_text:="GALİBİYET" if int(score[0])>int(score[1]) else ("NORMAL SÜRE BERABERE" if score[0]==score[1] and not last.get("penalties",[]).is_empty() else ("BERABERLİK" if score[0]==score[1] else "MAĞLUBİYET"))
			var result_ink:=MINT if score[0]>score[1] else (MUTED if score[0]==score[1] else ROSE)
			label(result_words,result_text,12,result_ink).name="CareerLastOutcome"
		divider(right)
		var numbers:=GridContainer.new()
		numbers.columns=3
		numbers.add_theme_constant_override("h_separation",6)
		numbers.add_theme_constant_override("v_separation",5)
		right.add_child(numbers)
		metric(numbers,str(roundi(float(e.get("seconds",0))*90/240)) if has_duration else "—","Dk").name="CareerMatchMinutes"
		metric(numbers,str(e.get("goals",0)),"Gol").name="CareerMatchGoals"
		metric(numbers,str(e.get("assists",0)),"Asist").name="CareerMatchAssists"
		var attempts:=int(e.get("pass_attempts",0))
		var passes:=metric(numbers,"%d/%d"%[e.get("pass_completed",0),attempts] if attempts>0 else "—","Pas")
		passes.name="CareerMatchPasses"
		passes.tooltip_text="Tamamlanan / denenen pas" if attempts>0 else "Pas denemesi yok"
		metric(numbers,str(e.get("shots",0)),"Şut").name="CareerMatchShots"
		var recoveries:=metric(numbers,str(e.get("recoveries",0)),"Top kazanma")
		recoveries.name="CareerMatchRecoveries"
		var role_result:Dictionary=last.get("role_objective",{})
		if not role_result.is_empty() and bool(role_result.get("measured",false)):
			var role_label:=label(right,"Pozisyon alma: %d/100 • %s" % [role_result.position,"Görev tamamlandı" if role_result.passed else "Görev gelişiyor"],14,MINT)
			role_label.name="CareerPositionResult"
		label(right,"Güven %+d  •  +%d XP  •  +%d gelişim puanı" % [last.get("trust_change",0),last.get("xp",0),last.get("earned_points",0)],14,MINT)
		label(right,"Kayıp %d • xG %.2f • Kilit pas %d" % [e.get("losses",0),e.get("xg",0.0),e.get("key_passes",0)],13,MUTED)
		var feedback:=str(d.get("coach_feedback",""))
		var microcard:Dictionary=last.get("microcard",{})
		if not feedback.is_empty() or not microcard.is_empty():
			var coach:=panel(right,1,7,true)
			if not feedback.is_empty():
				section(coach,"TEKNİK DİREKTÖR")
				var feedback_preview:=label(coach,feedback,14,TEXT)
				feedback_preview.max_lines_visible=2
				feedback_preview.tooltip_text=feedback
			if not microcard.is_empty():
				if not feedback.is_empty(): divider(coach)
				var preview:=button(coach,"MAÇ SONU NOTU  ›",jump_to.bind("last_review"))
				preview.name="CareerLockerRoomLink"
				preview.custom_minimum_size.y=40
				preview.tooltip_text=str(microcard.source)+" • "+str(microcard.text)
	var scene_pending:=Career.Interview.pending(d)
	if not scene_pending.is_empty() and Career.session.is_empty() and d.stage!="retired":
		var event:Dictionary=Career.Interview.events()[scene_pending.event_id]
		button(right,"RÖPORTAJ • "+str(event.title),open_interview,true).name="CareerInterviewButton"
	apply_responsive()
	atmosphere_settings(content)
	if d.stage=="professional":
		var competitions:=panel(content)
		section_links["competitions"]=competitions.get_parent()
		label(competitions,"KUPALAR VE MİLLİ TAKIM",24)
		for kind in ["club_cup","national"]:
			var comp:Dictionary=d[kind]
			var is_national:bool=kind=="national"
			var card:=panel(competitions)
			label(card,("Milli kupa" if is_national else "Kulüp kupası")+" • "+Competitions.status_text(comp),21,Color("#72eac3"))
			if is_national:
				var national:=Career.national_selection(Profile.current,d)
				if not national.legacy:
					label(card,"Mevki aday puanı %d/%d • %d/3 maç • %.1f/6 dk* • form %.1f/6,7" % [national.score,national.target,national.form.appearances,national.form.minutes,national.form.grade],16,Color("#adc5cd")).name="CareerNationalSelection"
					label(card,"*Referans oyun süresi • "+("Davet eşiği geçildi" if national.eligible else "Kadro için performansını güçlendir"),13,MUTED)
			var fixture:=Career.competition_fixture(kind,Profile.current,d)
			var callup:=Career.national_callup(Profile.current,d) if is_national else {}
			if is_national and callup.get("status","")=="invited":
				label(card,"%s • milli takım daveti"%callup.country,18,MINT).name="CareerCallupStatus"
				var yes:=button(card,"Daveti kabul et",decide_callup.bind(true),true)
				yes.name="CareerCallupAccept"
				yes.disabled=Career.active_fixture_locked()
				var no:=button(card,"Bu sezon daveti reddet",confirm_callup_decline)
				no.name="CareerCallupDecline"
				no.disabled=Career.active_fixture_locked()
			elif is_national and callup.get("status","")=="declined":
				label(card,"%s • bu sezon milli takım daveti reddedildi."%callup.country,16,MUTED).name="CareerCallupStatus"
			elif not fixture.is_empty():
				label(card,fixture.label+" • "+fixture.opponent_name,18)
				var competition_action:=button(card,"Milli maça çık" if is_national else "Kupa maçına çık",launch_competition.bind(kind),true)
				competition_action.name="CareerCompetition_"+kind
				competition_action.disabled=Career.active_fixture_locked()
			elif comp.status=="active":
				if is_national and comp.country.is_empty():
					label(card,"Davet: en az 64 GEN, 65 güven, 6,7 sezon ortalaması ve 4. hafta.",16,Color("#adc5cd"))
				else:
					var waits: Array=[4,8,12] if is_national else [2,6,10]
					label(card,"Sonraki tur lig haftası %d tamamlanınca açılır." % waits[clampi(int(comp.round),0,2)],16)
			if not comp.history.is_empty():
				var last_game:Dictionary=comp.history[-1]
				label(card,"Son maç %d - %d" % [last_game.score[0],last_game.score[1]]+(" • Penaltılar %d-%d (sim.)" % [last_game.penalties[0],last_game.penalties[1]] if not last_game.penalties.is_empty() else ""),16)
		label(competitions,"Milli maç %d  •  Gol %d  •  Asist %d" % [d.national_caps,d.national_goals,d.national_assists],18)
		label(competitions,"Ödül ve kupalar: %d" % d.trophies.size(),21)
		for award in d.trophies.slice(-8):
			label(competitions,"%d. sezon • %s" % [award.season,award.title],17,Color("#72eac3"))
	if d.stage=="professional" and not d.league.finished:
		var management:=panel(content)
		section(management,"MENAJER VE SÖZLEŞME")
		render_agent_priority(management,d)
		label(management,"Menajerin sezon sonu yalnızca geçerli teklifleri seçtiğin önceliğe göre karşılaştırır.",15,MUTED)
		if not d.get("loan",{}).is_empty():
			label(management,"Kiralık oyuncu • Bonservis: %s • %d. sezon sonunda dönüş"%[Career.club(d.loan.parent).name,d.loan.season],17,MINT).name="CareerActiveLoan"
	if d.stage=="professional" and d.league.finished and not Career.Lifecycle.must_retire(Profile.current,d):
		var market:=panel(content)
		section_links["market"]=market.get_parent()
		label(market,"TRANSFER VE SÖZLEŞME DÖNEMİ",24)
		market_layout=BoxContainer.new()
		market_layout.name="CareerTransferLayout"
		market_layout.add_theme_constant_override("separation",10)
		market.add_child(market_layout)
		market_layout.vertical=size.x-base_safe_left-base_safe_right<1080
		var profile_rail:=panel(market_layout,0.77,10,true)
		section(profile_rail,"01  /  FUTBOLCU PROFİLİ")
		var identity:=HBoxContainer.new()
		profile_rail.add_child(identity)
		avatar(identity,58)
		var player_words:=VBoxContainer.new()
		player_words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		identity.add_child(player_words)
		label(player_words,p.first+" "+p.last,19,TEXT)
		label(player_words,ROLE_NAMES.get(p.role,p.role),14,MUTED)
		label(profile_rail,"%d GEN"%Profile.rating(p),34,MINT).name="CareerTransferOverall"
		pair_labels(profile_rail,"TD güveni","%d/100"%d.trust)
		meter(profile_rail,d.trust,100)
		pair_labels(profile_rail,"XP","%d / %d"%[d.xp,Career.xp_goal(d.level)])
		meter(profile_rail,d.xp,Career.xp_goal(d.level),UI.BLUE)
		divider(profile_rail)
		section(profile_rail,"MEVCUT SÖZLEŞME")
		label(profile_rail,"₺%d / ay"%int(d.contract.get("salary",0)),22,TEXT).name="CareerCurrentSalary"
		label(profile_rail,"%d sezon • %s"%[int(d.contract.get("seasons",1)),c.name],14,MUTED)
		var form_rail:=panel(market_layout,0.9,10,true)
		section(form_rail,"02  /  SEZON FORMU")
		var tracker:=Career.SeasonJourney.tracker_for(d,str(p.role))
		var summary:=Career.SeasonJourney.evaluate(tracker,true) if not tracker.is_empty() else {}
		var grade_available:=not summary.is_empty() and int(summary.rated)>0
		label(form_rail,"%.1f / 10"%Career.season_average(d) if grade_available else "—",34,MINT).name="CareerTransferFormAverage"
		if not tracker.is_empty() and not tracker.entries.is_empty():
			var chart:=FormChart.new()
			chart.name="CareerTransferFormChart"
			form_rail.add_child(chart)
			chart.setup(tracker,float(summary.goals.grade))
			label(form_rail,"Son 3 / önceki 3 maç: "+("%+.1f"%float(summary.trend) if summary.trend!=null else "6 ölçümlü maç bekleniyor"),13,MUTED)
		else: label(form_rail,"Henüz ölçümlü maç kaydı yok.",15,MUTED)
		var scout:=Career.RoleForm.scouting(d)
		if scout.samples>0:
			pair_labels(form_rail,"Mevki performansı","%d / 100"%scout.points)
			meter(form_rail,scout.points,100,UI.BLUE)
			label(form_rail,"%d ölçümlü maç • %d görev"%[scout.samples,scout.tasks],14,MUTED)
		var offers_rail:=panel(market_layout,1.65,10,true)
		section(offers_rail,"03  /  TRANSFER & SÖZLEŞME")
		render_agent_priority(offers_rail,d)
		var advice:=Career.agent_advice(Profile.current,d)
		if not advice.is_empty():
			var manager_card:=panel(offers_rail,1,8,true)
			section(manager_card,"MENAJERİN ÖNERİSİ")
			label(manager_card,"Menajer önerisi: %s • %s"%[Career.club(advice.club).name,advice.reason],16,MINT).name="CareerAgentAdvice"
		for offer in Career.offers(Profile.current,d):
			var offer_panel:=panel(offers_rail,1,8)
			var club_data:=Career.club(offer.club)
			var heading:String={"stay":"Mevcut sözleşmeye devam","renew":"Sözleşmeni yenile","transfer":"Transfer teklifi","loan":"Kiralık transfer","return":"Bonservis kulübüne dönüş"}.get(offer.kind,"Teklif")
			var offer_key:=str(offer.id).replace(":","_")
			offer_panel.get_parent().name="CareerOffer_"+offer_key
			var offer_header:=HBoxContainer.new()
			offer_header.add_theme_constant_override("separation",12)
			offer_panel.add_child(offer_header)
			badge(offer_header,club_data,58)
			var offer_words:=VBoxContainer.new()
			offer_words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			offer_header.add_child(offer_words)
			section(offer_words,heading.to_upper())
			label(offer_words,club_data.name,25,TEXT)
			if advice.get("id","")==offer.id:
				label(offer_words,"MENAJERİN ÖNERİSİ",14,MINT)
			var evaluation_gen:=Profile.rating(Career.effective_profile(Profile.current,d))
			# UI derives a real score from exactly the same function used by
			# the career's existing recommendation; it is not transfer odds.
			var evaluation:=Career.Management.assess_offer(offer,d,Profile.current,evaluation_gen)
			var evaluation_text:="Toplam sözleşme: ₺%d"%int(evaluation.contract_total) if evaluation.priority=="earnings" else "Menajer puanı: %+.1f"%float(evaluation.score)
			var eval_label:=label(offer_panel,evaluation_text+" • GEN / rekabet %+d"%int(evaluation.headroom),16,MINT)
			eval_label.name="CareerOfferScore_"+offer_key
			divider(offer_panel)
			if offer.kind=="transfer" and int(offer.get("scout",{}).get("samples",0))>=3:
				label(offer_panel,"Mevki performansın izleme barajını geçti.",16,Color("#72eac3"))
			if offer.kind=="loan":
				label(offer_panel,loan_terms(offer),16,MUTED).name="CareerLoanTerms_"+str(offer.id).replace(":","_")
			var recent:Dictionary=offer.get("recent",{})
			if recent.has("form") and int(recent.form.fixtures)>0:
				label(offer_panel,"Son %d maç %.1f reyting (hedef %.1f) • %s" % [recent.form.appearances,recent.form.grade,recent.target,"Mevki ihtiyacı" if recent.need else "Rekabetçi kadro"],15,MUTED)
			var expectation:=Career.Depth.expectation_text(offer)
			if not expectation.is_empty():
				label(offer_panel,expectation,16,MINT).name="CareerMarketExpectation_"+str(offer.id).replace(":","_")
			var contract_row:=GridContainer.new()
			contract_row.columns=3
			contract_row.add_theme_constant_override("h_separation",8)
			offer_panel.add_child(contract_row)
			metric(contract_row,str(offer.years),"Sezon").name="OfferYears_"+offer_key
			metric(contract_row,"₺%d"%offer.salary,"Aylık maaş").name="OfferSalary_"+offer_key
			metric(contract_row,"₺%d"%offer.bonus,"İmza primi").name="OfferBonus_"+offer_key
			var delta:int=int(offer.salary)-int(d.contract.get("salary",0))
			label(offer_panel,"Mevcut maaşa göre %+d ₺/ay"%delta,17,MINT if delta>=0 else ROSE).name="OfferSalaryDelta_"+offer_key
			label(offer_panel,"Yeni kulüpte güven yeniden hesaplanır" if offer.kind in ["transfer","loan","return"] else "Kulüp ve güven korunur",15,MUTED)
			var actions_row:=VBoxContainer.new()
			actions_row.add_theme_constant_override("separation",5)
			offer_panel.add_child(actions_row)
			var review:=button(actions_row,"Teklifi incele",review_market.bind(offer.id),true)
			review.custom_minimum_size.y=48
			review.name="ContractReview_"+str(offer.id).replace(":","_")
			review.disabled=not Career.session.is_empty()
			if offer.kind=="transfer":
				var counter_btn:=button(actions_row,"%10 daha iste",review_counter.bind(offer.id))
				counter_btn.custom_minimum_size.y=48
				counter_btn.name="ContractCounter_"+offer_key
				counter_btn.disabled=offer.get("negotiated",false) or Career.active_fixture_locked()
				var options_row:=HBoxContainer.new()
				options_row.add_theme_constant_override("separation",5)
				actions_row.add_child(options_row)
				var safe_counter:=button(options_row,"%5 maaş iste",review_counter.bind(offer.id,"salary5"))
				safe_counter.name="ContractCounterSafe_"+offer_key
				safe_counter.custom_minimum_size.y=48
				safe_counter.disabled=counter_btn.disabled
				var duration_counter:=button(options_row,"+1 sezon iste",review_counter.bind(offer.id,"duration"))
				duration_counter.name="ContractCounterDuration_"+offer_key
				duration_counter.custom_minimum_size.y=48
				duration_counter.disabled=counter_btn.disabled or int(offer.years)>=4
				var decline:=button(actions_row,"Reddet",review_rejection.bind(offer.id))
				decline.custom_minimum_size.y=48
				decline.disabled=not Career.session.is_empty()
				if offer.get("negotiated",false):
					var negotiation:=panel(offer_panel,1,8,true)
					label(negotiation,"KARŞI TEKLİF KABUL EDİLDİ" if offer.get("counter_accepted",false) else "KARŞI TEKLİF REDDEDİLDİ",15,MINT if offer.get("counter_accepted",false) else AMBER).name="CareerNegotiation_"+offer_key
					var request:String={"salary5":"%5 maaş artışı","salary10":"%10 maaş artışı","duration":"+1 sezon sözleşme"}.get(offer.get("counter_mode","salary10"),"%10 maaş artışı")
					label(negotiation,"İstek: "+request+" • "+("Güncel şartlar yukarıda. İmzalama kararın ayrı." if offer.get("counter_accepted",false) else "İlk teklif hâlâ geçerli. İmzalamak zorunda değilsin."),14,MUTED)
	if d.stage in ["professional","retired"]:
		var league_panel:=panel(content)
		section_links["league"]=league_panel.get_parent()
		label(league_panel,"LİG TABLOSU  •  %d. SEZON" % d.league.season,24)
		var target:=Career.Depth.objective_text(d)
		if not target.is_empty():
			label(league_panel,"Sezon hedefi: "+target,17,MINT).name="CareerSeasonObjective"
		var promise:=Career.Depth.promise_text(d.get("contract_promise",{}))
		if not promise.is_empty():
			label(league_panel,promise,16,MUTED).name="CareerContractPromise"
		var table:=GridContainer.new()
		table.columns=9
		table.add_theme_constant_override("h_separation",12)
		table.add_theme_constant_override("v_separation",4)
		league_panel.add_child(table)
		for col in ["#", "Takım","O","G","B","M","A","Y","P"]:
			label(table,col,17,Color("#adc5cd"))
		var standings:=League.standings(d.league)
		for i in range(standings.size()):
			var data:Dictionary=standings[i]
			var own:bool=data.id==d.club
			var team_name:String=Career.club(d.club).name if own else League.opponent(data.id).get("name","")
			var ink:=Color("#72eac3") if own else Color("#e8f4f0")
			for entry in [i+1,team_name,data.played,data.wins,data.draws,data.losses,data.gf,data.ga,data.points]:
				var cell:=label(table,str(entry),17,ink)
				cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if not d.previous_season.is_empty():
			label(league_panel,"Önceki sezon: %d. sıra • %d puan" % [d.previous_season.rank,d.previous_season.points],17)
		if not d.transfers.is_empty():
			label(league_panel,"TRANSFER GEÇMİŞİ",20)
			for entry in d.transfers.slice(-5):
				label(league_panel,"%d. sezon: %s → %s | ₺%d/ay%s" % [entry.season,Career.club(entry.from).get("name",entry.from),Career.club(entry.to).get("name",entry.to),entry.salary,{"loan":" • kiralık","return":" • kiradan dönüş"}.get(entry.get("kind",""),"")],16)
		if not d.league.history.is_empty():
			label(league_panel,"Son haftanın diğer maçları",19)
			for game in d.league.history[-1]:
				if d.club in [game.home,game.away]:
					continue
				label(league_panel,"%s  %d - %d  %s" % [League.opponent(game.home).get("name",""),game.hs,game.as,League.opponent(game.away).get("name","")],16)
	var journey:=panel(content)
	section_links["journey"]=journey.get_parent()
	label(journey,"KARİYER YOLCULUĞU",24)
	if d.stage in ["professional","retired"]: render_career_office(journey,d,p)
	if d.stage in ["professional","retired"]: render_season_journey(journey,d,str(p.role))
	var archived:Array=d.get("season_archive",[])
	if not archived.is_empty():
		var seasons:=panel(journey,1,12,true)
		section(seasons,"SEZON GEÇMİŞİ")
		if archived.size()>6:
			button(seasons,"Son altı sezonu göster" if show_all_seasons else "Kayıtlı tüm sezonları göster (%d)" % archived.size(),toggle_season_archive).name="CareerToggleSeasonHistory"
		var displayed:=archived if show_all_seasons else archived.slice(-6)
		var tracked_seasons:=Career.SeasonJourney.clean_archive(d.get("season_journey_archive",[]))
		for entry in displayed:
			var appearances_text:=" • %d kişisel maç" % int(entry.matches) if entry.get("appearances_known",false) else ""
			var rating_text:=" • %.1f ort." % float(entry.average) if entry.get("average_known",false) else ""
			var objective_text:String={"passed":" • Hedef başarılı","missed":" • Hedef kaçtı","insufficient":" • Katılım yetersiz"}.get(str(entry.get("objective","")),"")
			label(seasons,"%d. sezon • %s • %d. sıra / %d puan%s%s%s" % [entry.season,Career.club(entry.club).get("name",entry.club),entry.rank,entry.points,appearances_text,rating_text,objective_text],16,TEXT).name="CareerArchivedSeason"+str(entry.season)
			for tracked in tracked_seasons:
				if int(tracked.season)==int(entry.season) and str(tracked.club)==str(entry.club):
					var review:=Career.SeasonJourney.evaluate(tracked,true)
					label(seasons,"Kişisel hedef • %s • %d/%d görev • %s" % [ROLE_NAMES.get(tracked.role,tracked.role),review.tasks_passed,review.goals.tasks,season_review_label(review.status)],15,MUTED).name="CareerArchivedPersonal"+str(entry.season)
					break
	if not d.last.is_empty():
		var full_review:=panel(journey,1,12,true)
		section_links["last_review"]=full_review.get_parent()
		section(full_review,"SON MAÇIN AYRINTILARI")
		var previous_stats:Dictionary=d.last.stats
		if Career.PlayerMatchAnalysis.has_measurement(previous_stats.get("match_analysis",{})):
			button(full_review,"Maç analizi • Isı haritası / Pas / Şut",open_last_match_analysis,true).name="LastMatchAnalysisButton"
		else: label(full_review,"Bu maçta kişisel saha haritası kaydedilmemiş.",15,MUTED)
		var previous_role:Dictionary=d.last.get("role_objective",{})
		if not previous_role.is_empty() and bool(previous_role.get("measured",false)):
			label(full_review,"%s: %d/%d • Forma puanı %d" % [previous_role.metric,previous_role.actual,previous_role.target,previous_role.points],16,MUTED)
		if not str(d.get("coach_feedback","")).is_empty():
			label(full_review,str(d.coach_feedback),16,TEXT)
		if int(previous_stats.get("pressured_passes",0))>0:
			label(full_review,"Baskı altında pas %d/%d" % [previous_stats.get("pressured_completed",0),previous_stats.get("pressured_passes",0)],16,MUTED)
		var previous_penalties:Array=d.last.get("penalties",[])
		if not previous_penalties.is_empty():
			label(full_review,"Penaltılar (simüle): %d-%d" % [previous_penalties[0],previous_penalties[1]],16,MUTED)
		if int(d.last.get("wages",0))+int(d.last.get("bonus",0))>0:
			label(full_review,"Maaş ₺%d • Prim ₺%d" % [d.last.get("wages",0),d.last.get("bonus",0)],16,MUTED)
		var last_microcard:Dictionary=d.last.get("microcard",{})
		if not last_microcard.is_empty():
			var locker:=panel(full_review,1,12,true)
			section(locker,"MAÇ SONU • "+str(last_microcard.source))
			label(locker,str(last_microcard.context),15,MUTED)
			label(locker,str(last_microcard.text),19,TEXT).name="CareerLockerRoomMessage"
	if d.milestones.is_empty():
		label(journey,"İlk hedef: akademi seçmelerini başarıyla tamamla.",17,Color("#adc5cd"))
	else:
		for milestone in d.milestones:
			label(journey,"✓ "+str(milestone.title),17,Color("#72eac3"))
	if not d.story_history.is_empty():
		label(journey,"Karar günlüğü",19)
		for entry in d.story_history.slice(-4):
			label(journey,str(entry.text),16,Color("#adc5cd"))
	var interview_story:=Career.Interview.for_state(d)
	var interview_journal:=panel(journey,1,12,true)
	section_links["story_journal"]=interview_journal.get_parent()
	section(interview_journal,"YÜKSELİŞ • KARİYER HİKÂYESİ")
	# Keep lifecycle narrative in the scrollable story journal so the match
	# dashboard retains its compact landscape layout at every viewport.
	var chapter:=Career.Lifecycle.chapter(p,d,str(c.get("name","")))
	label(interview_journal,str(chapter.title),15,TEXT).name="CareerStoryChapter"
	label(interview_journal,str(chapter.text)+" "+Career.Lifecycle.chapter_context(d),13,MUTED).name="CareerStoryContext"
	var sentiment:=HBoxContainer.new()
	sentiment.add_theme_constant_override("separation",8)
	interview_journal.add_child(sentiment)
	story_meter(panel(sentiment,1,7,true),"Taraftar",int(interview_story.fans),MINT)
	story_meter(panel(sentiment,1,7,true),"Medya tansiyonu",int(interview_story.media),AMBER)
	var settings:=HBoxContainer.new()
	settings.name="CareerStoryModeRow"
	settings.add_theme_constant_override("separation",12)
	interview_journal.add_child(settings)
	# AUTOWRAP_WORD_SMART has a one-pixel horizontal minimum. When the
	# expanding option takes the entire HBox, the label wraps one glyph
	# per line and forces the option to inherit a hundreds-pixel height.
	var frequency:=label(settings,"Sahne sıklığı",15,MUTED)
	frequency.name="CareerStoryModeCaption"
	frequency.autowrap_mode=TextServer.AUTOWRAP_OFF
	frequency.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frequency.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var story_mode:=OptionButton.new()
	story_mode.name="CareerInterviewMode"
	story_mode.custom_minimum_size=Vector2(235,44)
	story_mode.size_flags_horizontal=Control.SIZE_SHRINK_END
	story_mode.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	story_mode.tooltip_text="Kariyer röportajlarının ve hikâye sahnelerinin gösterilme sıklığı."
	for text in ["Tüm sahneler","Sadece önemli sahneler","Kapalı"]: story_mode.add_item(text)
	story_mode.select(Career.Interview.MODES.find(interview_story.mode))
	story_mode.disabled=not Career.session.is_empty() or d.stage=="retired"
	settings.add_child(story_mode)
	story_mode.item_selected.connect(func(index:int):
		if Career.set_interview_mode(Career.Interview.MODES[index]): render.call_deferred())
	if not interview_story.promise.is_empty():
		label(interview_journal,"SAHA HEDEFİ • "+Career.Interview.goal_text(interview_story.promise.goal),16,MINT)
	if not interview_story.pending.is_empty() and Career.session.is_empty():
		button(interview_journal,"Röportajı aç",open_interview,true).name="CareerJournalInterviewButton"
	elif d.stage!="retired" and Career.session.is_empty() and not Career.Interview.briefing_id(d,Career.selection(d)).is_empty():
		# Optional narrative actions belong in the accessible story journal;
		# don't add a fourth row to the fixed-height match dashboard.
		button(interview_journal,"MAÇ BRİFİNGİ • İSTEĞE BAĞLI",open_briefing).name="CareerBriefingButton"
	section(interview_journal,"SON SAHNE KAYITLARI")
	var entries:Array=interview_story.history.slice(-6)
	if entries.is_empty(): label(interview_journal,"Henüz bir sahne kaydı yok.",15,MUTED)
	for index in range(entries.size()-1,-1,-1):
		story_timeline(interview_journal,entries[index],index)
	if d.press_history.size()>1:
		label(journey,"Önceki maçlardan",19)
		for entry in d.press_history.slice(maxi(0,d.press_history.size()-4),d.press_history.size()-1):
			label(journey,str(entry.source)+" • "+str(entry.context),15,Color("#adc5cd"))
			label(journey,str(entry.text),16)
	var drill_panel:=panel(content)
	section_links["training"]=drill_panel.get_parent()
	label(drill_panel,"HAFTALIK ANTRENMAN",24)
	var drill_last:Dictionary=d.get("weekly_training_last",{})
	var can_reward:=Career.weekly_drill_available(d)
	var can_practice:=Career.weekly_drill_access(d)
	var drill_names:Dictionary={"pass":"Koşuya pas","shot":"Kaleciyi geç","sprint":"Hızlan ve kes","dribble":"Koni slalomu"}
	var drill_help:Dictionary={"pass":"Hareketli takım arkadaşının önüne zamanlı pas.","shot":"Boş köşeyi seç, gücü ayarla, hareketli kaleciyi geç.","sprint":"Deparla ilk kapıyı geç, hız kes ve yön değiştir.","dribble":"İki kapılı slalom; gerçek top kontrolü ve çalım."}
	var this_week:bool=not drill_last.is_empty() and drill_last.get("week_key","")==Career.weekly_drill_week_key(d)
	weekly_layout=BoxContainer.new()
	weekly_layout.name="CareerWeeklyLayout"
	weekly_layout.add_theme_constant_override("separation",10)
	weekly_layout.vertical=size.x-base_safe_left-base_safe_right<890
	drill_panel.add_child(weekly_layout)
	var modes:=panel(weekly_layout,1.65,10,true)
	section(modes,"01  /  ÇALIŞMA SEÇİMİ")
	var grid_modes:=GridContainer.new()
	grid_modes.columns=2
	grid_modes.add_theme_constant_override("h_separation",8)
	grid_modes.add_theme_constant_override("v_separation",8)
	modes.add_child(grid_modes)
	var ids:Dictionary={"pass":"WeeklyDrillButton","shot":"WeeklyShotButton","sprint":"WeeklySprintButton","dribble":"WeeklyDribbleButton"}
	for mode in Career.WEEKLY_DRILL_MODES:
		var tile:=panel(grid_modes,1,9,true)
		tile.get_parent().name="WeeklyMode_"+mode
		label(tile,str(drill_names[mode]).to_upper(),18,TEXT)
		label(tile,str(drill_help[mode]),14,MUTED)
		var focus_text:=UI.badge(tile,UI.training_focus(mode),UI.BLUE)
		focus_text.tooltip_text="Bu çalışmanın beceri odağı; ödül genel XP olarak işlenir."
		focus_text.name="WeeklyAttribute_"+mode
		var reward_text:="HAZIR • +%d XP"%int(Career.WEEKLY_DRILL_ATTEMPTS*Career.WEEKLY_DRILL_XP_PER_HIT) if can_reward and int(d.level)<99 else ("TAMAMLANDI • +0 XP" if this_week and drill_last.get("mode","")==mode else "SERBEST • +0 XP")
		if not can_practice: reward_text="KAPALI"
		UI.badge(tile,reward_text,UI.MINT if can_reward and can_practice else UI.MUTED).name="WeeklyRewardBadge_"+mode
		var caption:String=drill_names[mode]+(" • XP kazan" if can_reward else " • Serbest çalışma")
		var drill_button:=button(tile,caption,launch_weekly_drill.bind(mode,not can_reward),can_reward)
		drill_button.custom_minimum_size.y=48
		drill_button.name=ids[mode] if can_reward else ids[mode]+"Practice"
		drill_button.disabled=not can_practice
		if can_reward:
			var free_button:=button(tile,drill_names[mode]+" • Serbest çalışma",launch_weekly_drill.bind(mode,true))
			free_button.custom_minimum_size.y=48
			free_button.name=ids[mode]+"Practice"
			free_button.disabled=not can_practice
	var reward:=panel(weekly_layout,0.86,12,true)
	section(reward,"02  /  HAFTA HEDEFİ")
	var reward_status:="Bu haftanın ödüllü çalışması hazır: en çok 30 XP." if can_reward else ("Bu haftanın ödülü alındı • tekrarlar +0 XP." if this_week else "Şu anda ödüllü çalışma kapalı.")
	if d.stage=="retired": reward_status="Kariyer tamamlandı. Antrenman sonuçları arşivde korunuyor."
	if int(d.level)>=99 and can_reward: reward_status="Azami seviye: çalışma tamamlanabilir, XP kazanılmaz."
	label(reward,reward_status,16,MINT if can_reward else MUTED).name="WeeklyRewardStatus"
	label(reward,"+%d XP"% (Career.WEEKLY_DRILL_ATTEMPTS*Career.WEEKLY_DRILL_XP_PER_HIT if can_reward and int(d.level)<99 else 0),35,MINT).name="WeeklyMaximumReward"
	label(reward,"Azami yeni haftalık ödül",13,MUTED)
	var rules:=GridContainer.new()
	rules.columns=2
	rules.add_theme_constant_override("h_separation",5)
	reward.add_child(rules)
	metric(rules,"%d sn"%Career.WEEKLY_DRILL_MAX_SECONDS,"Süre sınırı")
	metric(rules,str(Career.WEEKLY_DRILL_ATTEMPTS),"Hedef")
	label(reward,"Her isabet +5 XP. Süre dolarsa tamamlanmayan çalışma XP vermez.",14,MUTED)
	divider(reward)
	section(reward,"SERBEST ÇALIŞMA")
	label(reward,"Ödülsüz tekrar • haftalık hakkını korur.",15,TEXT)
	if not drill_last.is_empty():
		var last_text:="Bu hafta" if this_week else "Son ödüllü çalışma (geçmiş hafta)"
		label(reward,"%s: %s • %d / %d hedef • +%d XP"%[last_text,drill_names.get(drill_last.get("mode","pass"),"Pas hedefi"),drill_last.hits,drill_last.attempts,drill_last.xp],15,MINT).name="WeeklyLastResult"
		meter(reward,drill_last.hits,Career.WEEKLY_DRILL_ATTEMPTS,UI.ACTIVE).name="WeeklyResultProgress"
	if not can_practice and d.stage!="retired":
		label(reward,"Kulüp seçimi, sakatlık, bekleyen kariyer kararı veya aktif maç antrenmanı engelleyebilir.",14,UI.AMBER)
	var training_panel:=panel(content)
	label(training_panel,"FUTBOLCU GELİŞİMİ   •   %d puan" % d.skill_points,24)
	label(training_panel,"Maç performansından kazandığın puanları özelliklerine dağıt. Üç anlamlı maçtaki istikrarlı performans da özellik gelişimi sağlar.",17,Color("#adc5cd"))
	label(training_panel,"Gelişim değerlendirmesi: %d / %d maç" % [d.growth_window.size(),Career.GROWTH_MATCHES],17,Color("#72eac3"))
	var grid:=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",8)
	training_panel.add_child(grid)
	var names: Dictionary={"speed":"Hız","shot":"Şut","pass":"Pas","dribble":"Top sürme","defense":"Savunma","stamina":"Dayanıklılık","physical":"Fizik"}
	for key in Career.SKILL_KEYS:
		var value:int=p.get(key,60)
		var cost:=Career.training_cost(Profile.current,key,d)
		var title_text:String="%s  %d  →  %d   (%d puan)" % [names[key],value,value+1,cost] if cost>0 else "%s  %d  •  %s" % [names[key],value,"ARŞİV" if d.stage=="retired" else ("TAVAN" if int(p.age)>30 else "MAKS")]
		var upgrade:=button(grid,title_text,train.bind(key))
		upgrade.name="CareerSkillUpgrade_"+key
		upgrade.disabled=cost<=0 or d.skill_points<cost or Career.active_fixture_locked()
	info=label(content,d.message,17,Color("#adc5cd"))
	animate_cards()
	sync_navigation_to_scroll.call_deferred()

func lineup_summary(state:Dictionary,role:String)->String:
	var depth:=Career.Selection.lineup(state,role,Career.RoleForm.starter(state,role))
	var form:Dictionary=depth.form
	if not depth.ready: return "İlk 11 değerlendirmesi için mevki bazlı gerçek maç örnekleri birikiyor. Şimdilik güven ve mevcut seçim kuralı geçerli."
	var missing:=PackedStringArray()
	if int(state.trust)<58: missing.append("TD güveni ≥58")
	if int(form.appearances)<2: missing.append("en az 2 maç")
	if float(form.minutes)<4.0: missing.append("en az 4 referans dk")
	if int(form.measured)<2: missing.append("2 mevki ölçümü")
	if float(form.grade)<6.1: missing.append("reyting ≥6,1")
	if int(depth.score)<int(depth.required): missing.append("rekabet puanı ≥%d"%int(depth.required))
	return "İlk 11 koşulları karşılanıyor." if missing.is_empty() else "Eksik: "+", ".join(missing)+"."

func render_career_office(parent:Control,state:Dictionary,p:Dictionary)->void:
	var office:=panel(parent,1,10,true)
	section_links["office"]=office.get_parent()
	section(office,"KARİYER OFİSİ  /  MENAJER • BASIN • FORMA")
	var model:=Career.Office.for_state(state)
	var locked:bool=Career.active_fixture_locked() or state.stage=="retired"
	var columns:=GridContainer.new()
	columns.name="CareerOfficeLayout"
	office_grid=columns
	columns.columns=3 if size.x-base_safe_left-base_safe_right>=1060 else 1
	columns.add_theme_constant_override("h_separation",8)
	columns.add_theme_constant_override("v_separation",8)
	office.add_child(columns)
	var agent:=panel(columns,1,9,true)
	section(agent,"MENAJER TOPLANTISI")
	var priority:String=Career.Management.PRIORITY_NAMES[Career.Management.PRIORITIES.find(Career.Management.clean_priority(state.get("agent_priority","minutes")))]
	label(agent,"Öncelik: "+priority,18,TEXT).name="CareerOfficePriority"
	label(agent,"Menajerinin gerçek transfer tekliflerini hangi hedefe göre değerlendireceğini belirle.",14,MUTED)
	var advice:=Career.agent_advice(Profile.current,state)
	if not advice.is_empty():
		label(agent,"Güncel öneri: "+Career.club(advice.club).name+" • "+str(advice.reason),14,MINT).name="CareerOfficeRecommendation"
	var agent_btn:=button(agent,"MENAJERLE GÖRÜŞ",open_office.bind("agent"))
	agent_btn.name="CareerOfficeAgent"
	agent_btn.custom_minimum_size.y=48
	agent_btn.disabled=locked or not Career.Office.can_agent(state)
	if not Career.Office.can_agent(state): label(agent,"Bu haftanın görüşmesi tamamlandı.",13,MUTED)
	var press:=panel(columns,1,9,true)
	section(press,"BASIN TOPLANTISI")
	var prompt:=Career.Office.press_prompt(state)
	label(press,prompt if not prompt.is_empty() else "Ölçümlü lig maçı sonrası, hikâye röportajı yoksa basın toplantısı açılır. Tüm sahneler açık olmalı.",15,TEXT).name="CareerOfficePressStatus"
	var press_btn:=button(press,"BASIN KARŞISINA ÇIK",open_office.bind("press"))
	press_btn.name="CareerOfficePress"
	press_btn.custom_minimum_size.y=48
	press_btn.disabled=locked or not Career.Office.can_press(state)
	var coach:=panel(columns,1,9,true)
	section(coach,"İLK 11 REKABETİ")
	var depth:=Career.Selection.lineup(state,str(p.role),Career.RoleForm.starter(state,str(p.role)))
	label(coach,"%d / %d"%[depth.score,depth.required],27,MINT).name="CareerOfficeLineupScore"
	meter(coach,depth.score,maxi(1,int(depth.required)),UI.ACTIVE)
	if depth.ready:
		label(coach,"Mevki adayı %d • güven %d • form %.1f • görev %d/100"%[depth.rank,state.trust,depth.form.grade,depth.form.points],13,MUTED)
	label(coach,lineup_summary(state,str(p.role)),14,MUTED).name="CareerOfficeLineupEvidence"
	var plan:Dictionary=model.coach
	if not plan.is_empty():
		label(coach,"HEDEF • "+str(Career.Office.GOALS[plan.goal]),15,UI.BLUE)
		label(coach,"%d/2 başarı • Son tarih %d. hafta"%[plan.hits,plan.end],15,MINT).name="CareerOfficePlanProgress"
		meter(coach,plan.hits,2)
	var coach_btn:=button(coach,"TEKNİK DİREKTÖRLE GÖRÜŞ",open_office.bind("coach"))
	coach_btn.name="CareerOfficeCoach"
	coach_btn.custom_minimum_size.y=48
	coach_btn.disabled=locked or not Career.Office.can_coach(state)
	if not model.history.is_empty():
		var history:=panel(office,1,8,true)
		section(history,"GÖRÜŞME GEÇMİŞİ")
		for item in model.history.slice(-4):
			label(history,str(item.text),14,TEXT)

func close_office()->void:
	if is_instance_valid(office_overlay):
		office_overlay.hide()
		office_overlay.queue_free()
		office_overlay=null

func answer_office(kind:String,stamp_id:String,choice:String)->void:
	if not is_instance_valid(office_overlay): return
	var ok:=false
	match kind:
		"agent": ok=Career.choose_agent_meeting(stamp_id,choice)
		"press": ok=Career.choose_press_conference(stamp_id,choice)
		"coach": ok=Career.choose_coach_plan(stamp_id,choice)
	if ok:
		close_office()
		render()
		jump_to.call_deferred("office")
	else:
		var error:=office_overlay.find_child("OfficeError",true,false) as Label
		if error: error.text="Görüşme artık geçerli değil veya maç devam ediyor."

func open_office(kind:String)->bool:
	if is_instance_valid(office_overlay) or is_instance_valid(interview_overlay) or Career.active_fixture_locked(): return false
	var state:=Career.current
	match kind:
		"agent": if not Career.Office.can_agent(state): return false
		"press": if not Career.Office.can_press(state): return false
		"coach": if not Career.Office.can_coach(state): return false
		_: return false
	var overlay:=Control.new()
	overlay.name="CareerOfficeOverlay"
	overlay.z_index=35
	overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	office_overlay=overlay
	var backdrop:=ColorRect.new()
	backdrop.color=Color("#0b1523ed")
	backdrop.mouse_filter=Control.MOUSE_FILTER_STOP
	overlay.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	overlay.add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for pair in [["left",base_safe_left+10],["right",base_safe_right+10],["top",base_safe_top+10],["bottom",base_safe_bottom+10]]:
		margin.add_theme_constant_override("margin_"+str(pair[0]),int(pair[1]))
	var col:=panel(margin,1,12)
	var header:=HBoxContainer.new()
	col.add_child(header)
	var title:=label(header,{"agent":"MENAJER TOPLANTISI","press":"BASIN TOPLANTISI","coach":"İLK 11 GÖRÜŞMESİ"}[kind],24,UI.TEXT)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var close:=button(header,"KAPAT",close_office)
	close.name="OfficeClose"
	close.custom_minimum_size=Vector2(100,48)
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	divider(col)
	var body_scroll:=ScrollContainer.new()
	body_scroll.name="OfficeScroll"
	body_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.scroll_deadzone=10
	col.add_child(body_scroll)
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",7)
	body_scroll.add_child(body)
	var stamp_id:=Career.Office.stamp(state)
	var choices:Array=[]
	match kind:
		"agent":
			label(body,"Menajer: Şu anki sözleşmeni değiştirmeden sonraki tekliflerde sana neyin öncelikli olduğunu soruyorum.",17,TEXT)
			choices=[["minutes","FORMA ŞANSI","Mevki rekabeti ve oynamaya elverişli teklif öne çıkar."],["earnings","KAZANÇ","Toplam sözleşme maaşı ve imza primi öne çıkar."],["development","GELİŞİM","Mevki rekabeti ve sözleşme güvencesi birlikte değerlendirilir."]]
		"press":
			label(body,Career.Office.press_prompt(state),18,TEXT)
			var story:=Career.Interview.for_state(state)
			for key in Career.Office.PRESS:
				var e:Dictionary=Career.Office.PRESS[key]
				choices.append([key,str(e.title).to_upper(),"%s • Taraftar %+d • Medya %+d • Soğukkanlılık %+d"%[e.text,clampi(int(story.fans)+int(e.fans),0,100)-int(story.fans),clampi(int(story.media)+int(e.media),0,100)-int(story.media),clampi(int(state.composure)+int(e.composure),0,100)-int(state.composure)]])
		"coach":
			label(body,lineup_summary(state,str(Profile.current.role)),17,TEXT)
			label(body,"Önümüzdeki 3 lig haftasında iki gerçek başarı hedefle. Başarı güven +3; yeterli ölçümle kaçırırsan -2. Yeterli süre yoksa ceza yok. İlk 11 garanti değil.",15,MUTED)
			for key in Career.Office.goals_for(str(Profile.current.role)):
				choices.append([key,str(Career.Office.GOALS[key]).to_upper(),"İki ölçümlü başarı gerekli. Puanlar yalnızca oynadığın lig maçından hesaplanır."])
	for item in choices:
		var tile:=panel(body,1,7,true)
		var choose:=button(tile,str(item[1]),answer_office.bind(kind,stamp_id,str(item[0])))
		choose.name="OfficeChoice_"+str(item[0])
		choose.custom_minimum_size.y=48
		label(tile,str(item[2]),14,MUTED)
	enable_interview_scroll(body)
	divider(col)
	label(col,"Kapatırsan hiçbir karar verilmez.",14,MUTED)
	label(col,"",14,AMBER).name="OfficeError"
	return true

func toggle_season_archive()->void:
	show_all_seasons=not show_all_seasons
	render()
	jump_to.call_deferred("journey")

func season_review_label(status:String)->String:
	return {"active":"Devam ediyor","passed":"Başarıldı","missed":"Hedef gerçekleşmedi","insufficient":"Yeterli kişisel katılım yok"}.get(status,"Değerlendirme yok")

func render_season_journey(parent:Control,state:Dictionary,current_role:String)->void:
	var card:=panel(parent,1,12,true)
	card.get_parent().name="CareerPersonalSeasonCard"
	section(card,"KİŞİSEL SEZON HEDEFİ VE FORM")
	var tracker:=Career.SeasonJourney.tracker_for(state,current_role)
	if tracker.is_empty():
		label(card,"Bu sezonun maç bazlı kişisel form verisi kaydedilmemiş.",15,MUTED).name="CareerSeasonNoData"
		return
	var report:=Career.SeasonJourney.evaluate(tracker,bool(state.league.get("finished",false)))
	var target:Dictionary=report.goals
	var status:=season_review_label(str(report.status))
	var tone:=MINT if report.status=="passed" or (report.status=="active" and report.achieved) else (Color("#e9c76e") if report.status!="active" else TEXT)
	label(card,"%d. sezon • %s • %s" % [tracker.season,ROLE_NAMES.get(tracker.role,tracker.role),status],20,tone).name="CareerPersonalSeasonStatus"
	if int(tracker.start_week)>1:
		label(card,"Takip %d. haftadan başladı; önceki haftalara kişisel veri eklenmedi." % tracker.start_week,14,MUTED).name="CareerSeasonPartialCoverage"
	if str(tracker.role)!=current_role:
		label(card,"Hedef sezon başındaki mevkiye bağlı; diğer mevki maçları grafikte mor görünür.",14,MUTED)
	label(card,str(target.role_title)+" • Tamamlanan mevki görevleri",17,TEXT)
	pair_labels(card,"En az 25 sn* • hedef mevkide maç", "%d / %d" % [report.role_rated,target.appearances])
	meter(card,report.role_rated,target.appearances).name="CareerSeasonAppearanceProgress"
	pair_labels(card,str(target.metric)+" • görev başarısı","%d / %d" % [report.tasks_passed,target.tasks])
	meter(card,report.tasks_passed,target.tasks).name="CareerSeasonTaskProgress"
	pair_labels(card,"Hedef mevkide ort. reyting",("%0.1f" % report.average if int(report.role_rated)>0 else "—")+" / %.1f"%target.grade)
	meter(card,report.average,target.grade).name="CareerSeasonRatingProgress"
	label(card,"*Referans oyun süresi; 4/6/8 dk maçlarının reytingleri aynı ölçekle kayıtlı.",13,MUTED)
	label(card,"%d lig haftası • %d kişisel maç • %d ölçülen mevki görevi" % [report.fixtures,report.appearances,report.position_measured],14,MUTED).name="CareerSeasonEvidence"
	if report.status!="active":
		var meaning:="Lig sezonu tamamlandı. Kişisel hedef sonuçları bu gerçek maç kayıtlarından hesaplandı."
		if report.status=="insufficient": meaning="Katılım veya mevki ölçümü hedefi değerlendirmek için yetersizdi; eksik reytingler sıfır sayılmaz."
		label(card,meaning,14,MUTED)
	divider(card)
	section(card,"LİG FORM GRAFİĞİ")
	var trend:Variant=report.trend
	label(card,"Son 3 maç / önceki 3 maç reyting farkı: "+("%+.1f"%float(trend) if trend!=null else "6 ölçümlü maç bekleniyor"),15,TEXT).name="CareerSeasonTrend"
	if int(report.rated)==0:
		label(card,"İlk ölçümlü lig maçından sonra form grafiği oluşur.",15,MUTED).name="CareerSeasonFirstSample"
	if not tracker.entries.is_empty():
		var chart:=FormChart.new()
		chart.name="CareerSeasonFormChart"
		card.add_child(chart)
		chart.setup(tracker,float(target.grade))
		label(card,"Yeşil: hedef mevki • Mor: diğer mevki • Altın kesik çizgi: reyting hedefi • D: dinlenme • R: rezerv • H: hükmen • Y: süre almadı • K: kısa süre • ?: ölçüm yok",13,MUTED)
		var latest:Array=tracker.entries.slice(-3)
		var texts:=PackedStringArray()
		for item in latest:
			var display:="Hükmen yenilgi" if item.kind=="forfeit" else ("Dinlendi" if item.kind=="rest" else ("Rezervde kaldı" if item.kind=="reserve_skip" else ("Süre almadı" if float(item.seconds)<1.0 else ("Kısa süre" if float(item.seconds)<25.0 else ("Ölçüm yok" if float(item.grade)<3.0 else "%.1f"%float(item.grade))))))
			texts.append("%d. hafta: %s" % [item.week,display])
		label(card,"Son haftalar • "+"  |  ".join(texts),14,MUTED).name="CareerSeasonRecentWeeks"

func animate_cards() -> void:
	var card_index:=0
	for child in content.get_children():
		if not child is Control or card_index>=7:
			continue
		child.modulate.a=0.0
		child.scale=Vector2(0.985,0.965)
		var fade:=child.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fade.tween_property(child,"modulate:a",1.0,0.24).set_delay(0.045*card_index)
		fade.tween_property(child,"scale",Vector2.ONE,0.27).set_delay(0.045*card_index)
		card_index+=1

# Context labels identify the actual authored scene; no substitute
# narrative, simulated results or new save fields are introduced.
func scene_context(event_id:String)->Array:
	return STORY_CONTEXT.get(event_id,["KARİYER HİKÂYESİ","Kulüp"])

func story_meter(parent:Control,title:String,value:int,accent:Color)->void:
	pair_labels(parent,title,"%d / 100"%value)
	meter(parent,value,100,accent)

func story_effect(parent:Control,name_text:String,delta:int)->Label:
	var cell:=label(parent,"%s %+d"%[name_text,delta],13,MINT if delta>0 else (ROSE if delta<0 else MUTED))
	cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return cell

func story_timeline(parent:Control,entry:Dictionary,index:int)->void:
	var card:=panel(parent,1,8,true)
	card.get_parent().name="CareerJournalEntry%d"%index
	var context:=scene_context(str(entry.event_id))
	var top:=HBoxContainer.new()
	card.add_child(top)
	var kind:String={"choice":"KARAR","skip":"ATLANDI","result":"SAHA SONUCU"}.get(entry.kind,"KAYIT")
	var heading:=label(top,"%s  •  %s"%[kind,context[0]],13,MINT if entry.kind=="result" else (MUTED if entry.kind=="skip" else BLUE))
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var text_label:=label(card,str(entry.text),17,TEXT)
	text_label.name="CareerJournalEntryText%d"%index

func enable_interview_scroll(node:Node)->void:
	if node is Control and not node is BaseButton and node.mouse_filter==Control.MOUSE_FILTER_STOP:
		node.mouse_filter=Control.MOUSE_FILTER_PASS
	for child in node.get_children(): enable_interview_scroll(child)

func close_interview()->void:
	if is_instance_valid(interview_overlay):
		interview_overlay.hide()
		interview_overlay.queue_free()
		interview_overlay=null

func answer_interview(stamp:String,choice:String)->void:
	if not is_instance_valid(interview_overlay): return
	if Career.choose_interview(stamp,choice):
		close_interview()
		render()
	elif is_instance_valid(interview_overlay):
		var warning:=interview_overlay.find_child("InterviewError",true,false) as Label
		if warning!=null: warning.text="Karar kaydedilemedi. Tekrar dene."

func open_briefing()->bool:
	return Career.prepare_briefing() and open_interview()

func open_interview()->bool:
	if is_instance_valid(interview_overlay) or not Career.session.is_empty(): return false
	var state:=Career.current
	var pending:=Career.Interview.pending(state)
	if pending.is_empty(): return false
	var event:Dictionary=Career.Interview.events()[pending.event_id]
	var story:=Career.Interview.for_state(state)
	var overlay:=Control.new()
	overlay.name="CareerInterviewOverlay"
	overlay.z_index=35
	overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	interview_overlay=overlay
	var backdrop:=ColorRect.new()
	backdrop.color=Color(0.017,0.031,0.065,0.88)
	backdrop.mouse_filter=Control.MOUSE_FILTER_STOP
	overlay.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Safe-area card, pinned header/footer, independently scrollable dialog
	# body. Landscape uses a scene context rail and full-size response tiles.
	var margin:=MarginContainer.new()
	margin.name="InterviewSafeArea"
	overlay.add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for key in ["left","right","top","bottom"]:
		var inset:int={"left":base_safe_left,"right":base_safe_right,"top":base_safe_top,"bottom":base_safe_bottom}[key]
		margin.add_theme_constant_override("margin_"+key,inset+8)
	var column:=panel(margin,1,12)
	column.get_parent().name="InterviewCard"
	column.add_theme_constant_override("separation",7)
	var top:=HBoxContainer.new()
	top.add_theme_constant_override("separation",10)
	column.add_child(top)
	badge(top,Career.club(state.club),48)
	var words:=VBoxContainer.new()
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",2)
	top.add_child(words)
	var context:=scene_context(str(pending.event_id))
	section(words,"%s  /  %s"%[context[0],event.arc]).name="InterviewSceneContext"
	label(words,str(event.title),27)
	var close:=button(top,"KAPAT",close_interview)
	close.name="InterviewClose"
	close.size_flags_horizontal=Control.SIZE_SHRINK_END
	close.custom_minimum_size=Vector2(100,44)
	divider(column)
	var body_scroll:=ScrollContainer.new()
	body_scroll.name="InterviewBodyScroll"
	body_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body_scroll.scroll_deadzone=10
	column.add_child(body_scroll)
	var body:=BoxContainer.new()
	body.name="InterviewBody"
	body.vertical=get_viewport_rect().size.x<750
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	body_scroll.add_child(body)
	var scene:=panel(body,0.82,10,true)
	var club_line:=HBoxContainer.new()
	scene.add_child(club_line)
	avatar(club_line,52).name="InterviewPlayerPortrait"
	var scene_words:=VBoxContainer.new()
	scene_words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	club_line.add_child(scene_words)
	section(scene_words,str(context[1]).to_upper())
	label(scene_words,str(Career.club(state.club).get("name","Kariyer")),16)
	var prompt:=Career.Interview.scene_prompt(event,story)
	if pending.event_id in ["prematch","lineup"]:
		var fixture:=Career.League.next_fixture(state.league,state.club)
		var opponent:=Career.League.opponent(str(fixture.get("opponent","")))
		if not opponent.is_empty():
			prompt+="\nRakip: %s • %s • %d. hafta."%[opponent.name,"Ev sahibi" if fixture.home else "Deplasman",fixture.week]
	label(scene,prompt,18,TEXT).name="InterviewQuestion"
	divider(scene)
	story_meter(scene,"TD güveni",int(state.trust),MINT)
	story_meter(scene,"Soğukkanlılık",int(state.composure),BLUE)
	story_meter(scene,"Taraftar",int(story.fans),MINT)
	story_meter(scene,"Medya tansiyonu",int(story.media),AMBER)
	var choices:=VBoxContainer.new()
	choices.name="InterviewResponses"
	choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	choices.size_flags_stretch_ratio=1.5
	choices.add_theme_constant_override("separation",5)
	body.add_child(choices)
	section(choices,"YANITINI SEÇ  •  DEĞERLERE ETKİSİ")
	for choice in event.choices:
		var strip:=panel(choices,1,6,true)
		strip.add_theme_constant_override("separation",3)
		var e:Dictionary=choice.effects
		var reply:=button(strip,str(choice.label)+"  ›",answer_interview.bind(str(pending.stamp),str(choice.id)))
		reply.name="InterviewChoice_"+str(choice.id)
		reply.custom_minimum_size.y=42
		reply.alignment=HORIZONTAL_ALIGNMENT_LEFT
		reply.tooltip_text=str(choice.text)
		label(strip,str(choice.text),15,TEXT).name="InterviewQuote_"+str(choice.id)
		# Display the true bounded delta, not the nominal +N when already capped.
		var effects:=GridContainer.new()
		effects.columns=4
		effects.add_theme_constant_override("h_separation",4)
		strip.add_child(effects)
		var now:Dictionary={"trust":state.trust,"composure":state.composure,"fans":story.fans,"media":story.media}
		for key in ["trust","composure","fans","media"]:
			var value:=story_effect(effects,{"trust":"Güven","composure":"Soğukkanlılık","fans":"Taraftar","media":"Medya"}[key],clampi(int(now[key])+int(e[key]),0,100)-int(now[key]))
			value.name="InterviewEffect_"+str(choice.id)+"_"+key
		if not str(choice.goal).is_empty() and story.promise.is_empty():
			label(strip,"SAHA HEDEFİ • "+Career.Interview.goal_text(choice.goal)+" (+10 XP)",13,AMBER)
	enable_interview_scroll(body)
	divider(column)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",12)
	column.add_child(actions)
	var note:=label(actions,"Kapatırsan yanıt bekler. Atlarsan hiçbir değer değişmez.",14,MUTED)
	note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var err:=label(actions,"",13,AMBER)
	err.name="InterviewError"
	var skip:=button(actions,"ATLA • ETKİ YOK",answer_interview.bind(str(pending.stamp),"skip"))
	skip.name="InterviewSkip"
	skip.size_flags_horizontal=Control.SIZE_SHRINK_END
	skip.custom_minimum_size=Vector2(174,44)
	# UI-only short fade, no video or match scene load.
	overlay.modulate.a=0
	overlay.create_tween().tween_property(overlay,"modulate:a",1.0,0.18)
	return true

func decide_story(choice:String) -> void:
	if Career.choose_story(choice):
		render()
	else:
		info.text="Karar kaydedilemedi."

func jump_to(section:String) -> void:
	var target:Variant=section_links.get(section)
	if is_instance_valid(target) and is_instance_valid(scroll):
		if section=="overview": scroll_to_heading(section)
		else: scroll_to_heading.call_deferred(section)

func scroll_to_heading(section:String)->void:
	var target:Variant=section_links.get(section)
	if not is_instance_valid(target) or not is_instance_valid(scroll): return
	# These panels are direct content children; scroll to their heading,
	# not the bottom of a tall panel (ensure_control_visible can do that).
	scroll.scroll_vertical=0 if section=="overview" else maxi(0,roundi(target.get_global_rect().position.y-content.get_global_rect().position.y))
	if navigation_tabs.has(section): mark_navigation(section)
	else: sync_navigation_to_scroll()

func render_agent_priority(parent:Control,state:Dictionary)->void:
	var choice:=OptionButton.new()
	choice.name="CareerAgentPriority"
	choice.custom_minimum_size.y=44
	choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for display_name in Career.Management.PRIORITY_NAMES: choice.add_item(display_name)
	choice.select(Career.Management.PRIORITIES.find(Career.Management.clean_priority(state.get("agent_priority","minutes"))))
	choice.disabled=not Career.session.is_empty()
	parent.add_child(choice)
	choice.item_selected.connect(func(index:int):
		if Career.set_agent_priority(Career.Management.PRIORITIES[index]):
			# Defer to avoid freeing an OptionButton while its signal is active.
			render.call_deferred()
		else:
			info.text="Menajer önceliği kaydedilemedi.")

func loan_terms(offer:Dictionary)->String:
	return "1 sezon kiralık • Bonservis: %s • Mevki rekabeti %d puan daha düşük. %s"%[Career.club(offer.parent).name,int(offer.depth_relief),"Ana sözleşme %d sezona uzatılır."%offer.parent_remaining if offer.parent_extension else "Ana sözleşme süresi korunur."]

func decide_callup(accept:bool)->void:
	if Career.decide_callup(Profile.current,accept):
		render()
	else:
		info.text="Milli takım daveti artık geçerli değil."

func confirm_callup_decline()->void:
	show_market_dialog("Milli takım daveti","Bu sezonun milli kupa davetini reddedersin. Gelecek sezon performansına göre yeniden değerlendirilirsin.","Reddet",decide_callup.bind(false))

func current_market_offer(id:String) -> Dictionary:
	for offer in Career.offers(Profile.current,Career.current):
		if offer.id==id:
			return offer
	return {}

func review_reserve_week()->void:
	show_market_dialog("Lig haftasını ilerlet","A takımın sıradaki lig maçını sen olmadan simüle eder. Bu maça kişisel puanın, golün veya XP'n yazılmaz. Rezerv maçına çıkarak forma için çalışmaya devam edebilirsin.","Haftayı simüle et",finish_reserve_week)

func finish_reserve_week()->void:
	if Career.advance_reserve_week():
		render()
	else:
		info.text="Lig haftası şu anda ilerletilemiyor."

func review_retirement()->void:
	if not Career.Lifecycle.can_retire(Profile.current,Career.current) or not Career.session.is_empty():
		return
	var age:=Career.Lifecycle.age(Profile.current,Career.current)
	show_market_dialog("Futbol kariyerini tamamla","%d yaşında emekliliği onaylıyorsun. Bu yuvada yeni maç veya sözleşme açılmaz; geçmişin, kazancın ve kupaların saklanır. Yeni kariyer için diğer yuvaları kullanabilirsin."%age,"Kariyeri tamamla",finish_retirement)

func finish_retirement()->void:
	if Career.retire(Profile.current):
		render()
	else:
		info.text="Emeklilik kararı bu aşamada geçerli değil."

func review_market(id:String) -> void:
	var offer:=current_market_offer(id)
	if offer.is_empty() or not Career.session.is_empty():
		info.text="Teklif artık geçerli değil veya aktif maç var."
		return
	var current_salary:int=int(Career.current.contract.get("salary",0))
	var terms:="%s\n%d sezon • ₺%d / ay (%+d ₺/ay)\nİmza primi: ₺%d\n%s\nOnay yeni sezonu başlatır." % [Career.club(offer.club).get("name",offer.club),offer.years,offer.salary,int(offer.salary)-current_salary,offer.bonus,"Yeni kulüpte teknik direktör güveni yeniden hesaplanır." if offer.kind in ["transfer","loan","return"] else "Mevcut kulüpte kalırsın."]
	if offer.kind=="loan": terms+="\n"+loan_terms(offer)+" Sonraki sezon bonservis kulübüne dönüş yapılır."
	elif offer.kind=="return": terms+="\nKiralık süre tamamlandı. Ana sözleşmenin kalan süresi ve maaşı geri yüklenir."
	var expectation:=Career.Depth.expectation_text(offer)
	if not expectation.is_empty():
		terms+="\n"+expectation
	show_market_dialog("Sözleşmeyi onayla",terms,"İmzala",accept_market.bind(id))

func review_counter(id:String,mode:String="salary10")->void:
	var offer:=current_market_offer(id)
	if offer.is_empty() or offer.kind!="transfer" or offer.get("negotiated",false) or Career.active_fixture_locked(): return
	var request:String={"salary5":"%5 maaş artışı • gereken sezon ort. 6,6 ve güven 60","salary10":"%10 maaş artışı • gereken sezon ort. 6,9 ve güven 65","duration":"+1 sezon • gereken sezon ort. 6,7 ve güven 62"}.get(mode,"")
	if request.is_empty(): return
	var terms:="%s\nGüncel teklif: ₺%d / ay • %d sezon\nKarşı teklif: %s.\nHer kulübe yalnızca bir karşı teklif. Reddedilirse ilk teklif geçerli kalır. Bu işlem sözleşme imzalamaz."%[Career.club(offer.club).name,offer.salary,offer.years,request]
	show_market_dialog("Menajer görüşmesi",terms,"Karşı teklif gönder",counter.bind(id,mode))

func review_rejection(id:String) -> void:
	var offer:=current_market_offer(id)
	if offer.is_empty() or offer.kind!="transfer" or not Career.session.is_empty():
		return
	show_market_dialog("Transfer teklifini reddet","%s teklifi bu sezon yeniden gösterilmeyecek. Mevcut sözleşmeni etkilemez." % Career.club(offer.club).get("name",offer.club),"Reddet",reject_market.bind(id))

func show_market_dialog(heading:String,terms:String,ok_text:String,on_confirm:Callable) -> void:
	if is_instance_valid(market_dialog):
		market_dialog.queue_free()
	var dialog:=ConfirmationDialog.new()
	dialog.name="MarketDecisionDialog"
	dialog.title=heading
	dialog.dialog_text=terms
	dialog.ok_button_text=ok_text
	dialog.cancel_button_text="Vazgeç"
	var modal_theme:=theme.duplicate()
	modal_theme.set_stylebox("panel","AcceptDialog",glass(20,Color("#10243a")))
	modal_theme.set_font("font","Label",UI_FONT)
	modal_theme.set_font_size("font_size","Label",17)
	modal_theme.set_color("font_color","Label",TEXT)
	dialog.theme=modal_theme
	dialog.get_label().autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	dialog.get_label().custom_minimum_size.x=420
	add_child(dialog)
	dialog.get_ok_button().custom_minimum_size.y=44
	dialog.get_cancel_button().custom_minimum_size.y=44
	market_dialog=dialog
	dialog.confirmed.connect(on_confirm)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(mini(660,roundi(get_viewport_rect().size.x)-base_safe_left-base_safe_right-32),0))

func accept_market(id:String) -> void:
	if Career.accept_contract(Profile.current,id):
		render()
	else:
		info.text="Teklif artık geçerli değil."

func counter(id:String,mode:String="salary10") -> void:
	if Career.negotiate_terms(Profile.current,id,mode):
		render()
	else:
		info.text="Karşı teklif yapılamadı."

func reject_market(id:String) -> void:
	if Career.decline_transfer(Profile.current,id):
		render()
	else:
		info.text="Teklif reddedilemedi."

func train(key:String) -> void:
	if Career.train(Profile.current,key):
		render()
	else:
		info.text="Yeterli puan yok veya antrenman şu an kullanılamıyor."

func if_choose(id:String) -> void:
	if Career.choose(id):
		render()
	else:
		info.text="Akademi seçimi kaydedilemedi."

func accept() -> void:
	if Career.sign_offer():
		render()
	else:
		info.text="Sözleşme kaydedilemedi."

func launch_competition(kind:String) -> void:
	if Career.session.has("resume"):
		SceneLoading.open(get_tree(),"res://main.tscn")
		return
	if Career.begin_competition(kind,Profile.current):
		SceneLoading.open(get_tree(),"res://main.tscn")
	else:
		info.text="Turnuva maçı henüz açılmadı."

func launch() -> void:
	if Career.session.has("resume"):
		SceneLoading.open(get_tree(),"res://main.tscn")
		return
	if Career.begin():
		SceneLoading.open(get_tree(),"res://main.tscn")
	else:
		info.text="Maç başlatılamadı."

func select_slot()->void:
	SceneLoading.open.call_deferred(get_tree(),"res://entry.tscn")

func open_last_match_analysis()->bool:
	if is_instance_valid(last_match_analysis_overlay): return false
	var previous:Dictionary=Career.current.get("last",{})
	var stats:Dictionary=previous.get("stats",{})
	var data:=Career.PlayerMatchAnalysis.clean(stats.get("match_analysis",{}))
	if data.is_empty(): return false
	last_match_analysis_overlay=MatchAnalysisView.new()
	last_match_analysis_overlay.configure({"data":data,"stats":stats,"kind":str(previous.get("kind","")),"grade":float(previous.get("rating",0.0)),"career":true,"score":previous.get("score",[0,0])})
	last_match_analysis_overlay.closed.connect(func():last_match_analysis_overlay=null)
	add_child(last_match_analysis_overlay)
	return true

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(office_overlay): close_office()
		elif is_instance_valid(interview_overlay): close_interview()
		elif is_instance_valid(last_match_analysis_overlay): last_match_analysis_overlay.close()
		else: select_slot()

func _enter_tree()->void:
	get_tree().node_added.connect(allow_scroll)

func allow_scroll(node:Node)->void:
	if is_instance_valid(content) and node is Control and content.is_ancestor_of(node) and node.mouse_filter==Control.MOUSE_FILTER_STOP:
		node.mouse_filter=Control.MOUSE_FILTER_PASS


func launch_weekly_drill(mode:String="pass",practice:bool=false) -> void:
	# A failed loading overlay can return here without instantiating training.
	# Discard only an unconsumed ticket while still on this career scene.
	if get_tree().get_first_node_in_group("scene_loading_overlay")!=null:
		return
	Career.cancel_weekly_drill(Career.weekly_drill_ticket.duplicate(true))
	var ticket:=Career.begin_weekly_drill(mode,practice)
	if ticket.is_empty():
		return
	if SceneLoading.open(get_tree(),"res://training.tscn")!=OK:
		Career.cancel_weekly_drill(ticket)
