extends Control
const SceneLoading=preload("res://scripts/scene_loading.gd")
const Profile=preload("res://scripts/profile.gd")
const Templates=preload("res://scripts/player_templates.gd")
const Player=preload("res://scripts/player.gd")
const MATCH="res://career.tscn"
var data:Dictionary
var preview:SubViewport
var stage:Node3D
var avatar:CharacterBody3D
var stats:Label
var info:Label
var fields:Dictionary={}
var form:GridContainer
var draft_panel:VBoxContainer
var choice_values:Dictionary={}
var syncing_fields:=false
var draft_rng:=RandomNumberGenerator.new()
var rotation_angle:=PI
var fresh:=false
var playing:=false
var attempts:=0
var hits:=0
var vy:=0.0
var ball:Node3D
var start:Button
var drill:=0
var slalom_index:=0
var slalom_hits:=0
var slalom_x:=0.0
var slalom_elapsed:=0.0
var sprint_taps:=0
var sprint_time:=0.0
var sprint_started:=false
var sprint_distance:=0.0
var turns:=0
var accuracy:=[0,0]
var arena:Node3D
var gate:Node3D
var cursor:Node3D
var elapsed:=0.0
var flight:=0.0
var aim_x:=0.0
var rotate_buttons:HBoxContainer
var touch_id:=-1

func theme_setup() -> void:
	var t:=Theme.new()
	t.default_font_size=18
	t.set_color("font_color","Label",Color("#e8f4f0"))
	t.set_color("font_color","Button",Color("#e8f4f0"))
	for kind in ["Button","OptionButton","LineEdit","SpinBox"]:
		t.set_color("font_color",kind,Color("#e8f4f0"))
		for state in ["normal","hover","pressed","focus"]:
			var s:=StyleBoxFlat.new()
			s.bg_color=Color("#162d39") if state=="normal" else Color("#254750")
			s.set_corner_radius_all(8)
			s.content_margin_left=12
			s.content_margin_right=12
			s.content_margin_top=7
			s.content_margin_bottom=7
			t.set_stylebox(state,kind,s)
	theme=t

func _ready() -> void:
	data=Profile.load_saved(Profile.save_path)
	if data.is_empty():
		fresh=true
		data=Profile.defaults()
	theme_setup()
	var bg:=ColorRect.new()
	bg.color=Color("#0b1923")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var padding:=32
	if OS.get_name()=="Android":
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if screen.x>0 and safe.size.x>0:
			padding=maxi(32,ceili(maxi(safe.position.x,screen.x-safe.end.x)*size.x/screen.x)+12)
	for side in ["left","right"]:
		margin.add_theme_constant_override("margin_"+side,padding)
	margin.add_theme_constant_override("margin_top",20)
	margin.add_theme_constant_override("margin_bottom",20)
	var root:=VBoxContainer.new()
	root.add_theme_constant_override("separation",12)
	margin.add_child(root)
	var top:=HBoxContainer.new()
	root.add_child(top)
	var title:=Label.new()
	title.text=str(ProjectSettings.get_setting("application/config/brand_name","FUTBOL"))+"  /  Futbolcunu oluştur"
	title.add_theme_font_size_override("font_size",28)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var version:=Label.new()
	version.text="Sürüm "+str(ProjectSettings.get_setting("application/config/version",""))
	version.add_theme_color_override("font_color",Color("#6df1ca"))
	version.add_theme_font_size_override("font_size",16)
	top.add_child(version)
	var body:=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",24)
	root.add_child(body)
	var left:=VBoxContainer.new()
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio=0.72
	body.add_child(left)
	var pv:=SubViewportContainer.new()
	pv.stretch=true
	pv.custom_minimum_size=Vector2(300,230)
	pv.size_flags_vertical=Control.SIZE_EXPAND_FILL
	pv.mouse_filter=Control.MOUSE_FILTER_STOP
	pv.gui_input.connect(rotate_preview)
	left.add_child(pv)
	preview=SubViewport.new()
	preview.own_world_3d=true
	preview.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	preview.size=Vector2i(400,400)
	pv.add_child(preview)
	stage=Node3D.new()
	preview.add_child(stage)
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#142a36")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#d1f1ee")
	env.ambient_light_energy=0.85
	world.environment=env
	stage.add_child(world)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-32,145,0)
	light.light_energy=1.45
	stage.add_child(light)
	var floor_mesh:=MeshInstance3D.new()
	var disc:=CylinderMesh.new()
	disc.top_radius=0.85
	disc.bottom_radius=0.93
	disc.height=0.09
	floor_mesh.mesh=disc
	floor_mesh.position.y=-0.045
	var floor_mat:=StandardMaterial3D.new()
	floor_mat.albedo_color=Color("#264c4a")
	floor_mesh.material_override=floor_mat
	stage.add_child(floor_mesh)
	var camera:=Camera3D.new()
	camera.position=Vector3(0,1.08,3.4)
	camera.fov=43
	stage.add_child(camera)
	camera.look_at(Vector3(0,0.95,0))
	camera.current=true
	var rotation_controls:=HBoxContainer.new()
	rotate_buttons=rotation_controls
	left.add_child(rotation_controls)
	for direction in [-1,1]:
		var b:=Button.new()
		b.text="‹" if direction==-1 else "›"
		b.custom_minimum_size=Vector2(65,42)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): rotation_angle+=direction*0.45; avatar.rotation.y=rotation_angle)
		rotation_controls.add_child(b)
	stats=Label.new()
	stats.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size",20)
	stats.modulate=Color("#72eac3")
	left.add_child(stats)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio=1.28
	body.add_child(scroll)
	draft_rng.randomize()
	draft_panel=VBoxContainer.new()
	draft_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	draft_panel.add_theme_constant_override("separation",10)
	scroll.add_child(draft_panel)
	if fresh: build_draft_options()
	form=GridContainer.new()
	form.columns=2
	form.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("h_separation",14)
	form.add_theme_constant_override("v_separation",10)
	draft_panel.add_child(form)
	line_field("first","Ad")
	line_field("last","Soyad")
	choice("country","Milliyet",Profile.COUNTRIES)
	numeric("age","Yaş",16,19)
	numeric("height","Boy (cm)",155,200)
	numeric("weight","Kilo (kg)",48,100)
	choice("foot","Baskın ayak",["Sağ","Sol"])
	choice("role","Mevki",Profile.ROLES,["Santrafor","Sol kanat","Sağ kanat","Orta saha","Ön libero","Sol bek","Stoper","Sağ bek","Kaleci"])
	numeric("number","Forma numarası",1,99)
	choice_idx("face","Yüz",["Dengeli","Geniş","Uzun","Arda tipi","Osimhen tipi","Mbappé tipi","Messi tipi","Ronaldo tipi"])
	choice_idx("hair","Saç",["Kısa","Üstü hacimli","Dalgalı","Tıraşlı","Yana taralı","Kıvırcık üst","Kısa fade","Yana ayrık"])
	choice_idx("skin","Ten rengi",["Buğday","Orta koyu","Açık","Koyu"])
	choice_idx("hair_color","Saç rengi",["Siyah","Kahverengi","Kumral","Sarı"])
	choice_idx("beard","Sakal",["Otomatik","Sakalsız","Kirli sakal","Kısa tam sakal"])
	var bottom:=HBoxContainer.new()
	root.add_child(bottom)
	info=Label.new()
	info.text="Profil cihazında saklanır."
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(info)
	start=Button.new()
	start.text="Top sektirmeye başla" if fresh else "Kaydet ve kariyere geç"
	if fresh: info.text="10 deneme • Top inerken yeşil anda dokun."
	start.custom_minimum_size=Vector2(242,52)
	start.pressed.connect(start_match)
	bottom.add_child(start)
	rebuild()

func build_draft_options() -> void:
	var heading:=Label.new()
	heading.text="FUTBOLCU ŞABLONLARI"
	heading.add_theme_color_override("font_color",Color("#76e7bc"))
	heading.add_theme_font_size_override("font_size",19)
	draft_panel.add_child(heading)
	var cards:=GridContainer.new()
	cards.columns=2
	cards.add_theme_constant_override("h_separation",8)
	cards.add_theme_constant_override("v_separation",7)
	draft_panel.add_child(cards)
	for pair in [["arda","Arda Turan"],["osimhen","Victor Osimhen"],["mbappe","Kylian Mbappé"],["messi","Lionel Messi"],["ronaldo","Cristiano Ronaldo"]]:
		var id:String=pair[0]
		var card:=Button.new()
		card.name="CreatorTemplate_"+id
		card.text=pair[1]
		card.custom_minimum_size.y=43
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.pressed.connect(func(): apply_template(id))
		cards.add_child(card)
	var random:=Button.new()
	random.name="CreatorRandomEverything"
	random.text="TÜMÜNÜ RASTGELE OLUŞTUR"
	random.custom_minimum_size.y=48
	random.add_theme_color_override("font_color",Color("#76e7bc"))
	random.pressed.connect(randomize_draft)
	draft_panel.add_child(random)
	var hint:=Label.new()
	hint.text="Şablonlar düzenlenebilir görünüm ve beden örnekleridir. Başlangıç yeteneklerin seçmelerde belirlenir."
	hint.add_theme_font_size_override("font_size",14)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	draft_panel.add_child(hint)

func can_replace_draft() -> bool:
	return fresh and not playing and attempts==0 and drill==0

func apply_template(id:String) -> bool:
	if not can_replace_draft(): return false
	var replacement:=Templates.make(id)
	if replacement.is_empty(): return false
	data=replacement
	sync_draft_fields()
	return true

func randomize_draft() -> bool:
	if not can_replace_draft(): return false
	data=Templates.random_profile(draft_rng)
	sync_draft_fields()
	return true

func sync_draft_fields() -> void:
	syncing_fields=true
	for key in fields:
		var field:Control=fields[key]
		if field is LineEdit: field.text=data[key]
		elif field is SpinBox: field.set_value_no_signal(data[key])
		elif field is OptionButton:
			field.select(choice_values[key].find(data[key]) if choice_values.has(key) else int(data[key]))
	syncing_fields=false
	rebuild()

func cell(title:String) -> VBoxContainer:
	var v:=VBoxContainer.new()
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var text:=Label.new()
	text.text=title
	text.modulate=Color("#adc5cd")
	v.add_child(text)
	form.add_child(v)
	return v

func line_field(key:String,title:String) -> void:
	var e:=LineEdit.new()
	e.text=data[key]
	e.placeholder_text=title+" gir"
	e.max_length=24
	e.custom_minimum_size.y=43
	e.text_changed.connect(func(value): data[key]=value)
	cell(title).add_child(e)
	fields[key]=e

func numeric(key:String,title:String,lo:int,hi:int) -> void:
	var field:=SpinBox.new()
	field.min_value=lo
	field.max_value=hi
	field.step=1
	field.value=data[key]
	field.custom_minimum_size.y=43
	field.value_changed.connect(func(value): data[key]=int(value); changed(key))
	cell(title).add_child(field)
	fields[key]=field

func choice(key:String,title:String,values:Array,labels:Array=[]) -> void:
	var field:=OptionButton.new()
	for i in values.size():
		field.add_item(str(values[i] if labels.is_empty() else labels[i]))
	choice_values[key]=values
	field.select(values.find(data[key]))
	field.custom_minimum_size.y=43
	field.item_selected.connect(func(index): data[key]=values[index]; changed(key))
	cell(title).add_child(field)
	fields[key]=field

func choice_idx(key:String,title:String,values:Array) -> void:
	var field:=OptionButton.new()
	for value in values:
		field.add_item(value)
	field.select(data[key])
	field.custom_minimum_size.y=43
	field.item_selected.connect(func(index): data[key]=index; changed(key))
	cell(title).add_child(field)
	fields[key]=field

func changed(key:String) -> void:
	if syncing_fields: return
	if key in ["height","weight","number","face","hair","skin","hair_color","beard","role","foot"]:
		rebuild()
	else:
		refresh_rating()

func refresh_rating() -> void:
	if fresh and attempts<10:
		stats.text="İlk seçme • Top sektirme"
		return
	stats.text="%s   •   %d GEN" % [data.role,Profile.rating(data)]

func rebuild() -> void:
	if is_instance_valid(avatar):
		stage.remove_child(avatar)
		avatar.queue_free()
	avatar=Player.new()
	avatar.setup(0,Vector3.ZERO,data.role=="GK",int(data.number),Profile.clean(data))
	stage.add_child(avatar)
	avatar.collision_layer=0
	avatar.collision_mask=0
	avatar.rotation.y=rotation_angle
	refresh_rating()

func rotate_preview(event:InputEvent) -> void:
	if playing or drill>0: return
	if event is InputEventScreenTouch:
		touch_id=event.index if event.pressed else -1
	elif event is InputEventScreenDrag and event.index==touch_id:
		rotation_angle+=event.relative.x*0.016
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		rotation_angle+=event.relative.x*0.016
	if is_instance_valid(avatar):
		avatar.rotation.y=rotation_angle

func assign_skills() -> void:
	var build:=clampi(roundi((data.weight-70)*0.16+(data.height-178)*0.12),-5,5)
	data.speed=52-build
	data.physical=51+build
	data.defense=49
	data.stamina=52
	data.dribble=42+hits*2
	data.pass=46+hits
	data.shot=48+roundi(hits*0.6)

func next_drop() -> void:
	if attempts>=10:
		playing=false
		ball.hide()
		assign_skills()
		refresh_rating()
		stats.text="Top kontrolü   •   %d" % data.dribble
		info.text="%d/10 başarılı • Sırada 5 pas ve 5 şut var." % hits
		start.text="Pas testine geç"
		return
	ball.position=Vector3(0.15,1.1+0.18*(attempts%4),-0.46)
	vy=0
	start.text="SEKTİR"

func ready_touch() -> bool:
	return vy<0 and ball.position.y>=0.12 and ball.position.y<=0.64

func _process(dt:float) -> void:
	if drill==4:
		slalom_elapsed+=dt
		slalom_x=3.0*sin(slalom_elapsed*2.1)
		ball.position.x=slalom_x
		avatar.position.x=slalom_x
		avatar.animate(dt,0)
		start.modulate=Color("54ffad") if absf(slalom_x-gate.position.x)<0.75 else Color.WHITE
		return
	if drill==3 and sprint_started:
		sprint_time+=dt
		stats.text="Sprint • %.1f / 8 sn • %d adım" % [sprint_time,sprint_taps]
		avatar.animate(dt,0)
		if sprint_time>=8.0:
			finish_sprint()
		return
	if drill in [1,2]:
		step_drill(dt)
		return
	if not playing: return
	avatar.animate(dt,0)
	vy-=6.5*dt
	ball.position.y+=vy*dt
	ball.rotate_x(dt*3)
	stats.text="Deneme %d/10   •   Başarılı %d" % [attempts+1,hits]
	start.modulate=Color("54ffad") if ready_touch() else Color.WHITE
	if ball.position.y<0.08 or (vy>0 and ball.position.y>1.35):
		start.modulate=Color.WHITE
		attempts+=1
		next_drop()

func start_match() -> void:
	if fresh and drill==4:
		if absf(slalom_x-gate.position.x)<0.75:
			slalom_hits+=1
		slalom_index+=1
		if slalom_index>=8:
			drill=5
			data.dribble=clampi(38+hits+slalom_hits*2,38,65)
			stats.text="Çalım %d/8 • GEN %d" % [slalom_hits,Profile.rating(data)]
			info.text="Seçmeler tamamlandı."
			start.modulate=Color.WHITE
			start.text="Kaydet ve kariyere geç"
		else:
			set_slalom_gate()
		return
	if fresh and drill==3:
		if not sprint_started:
			sprint_started=true
			start.text="KOŞ • Seri dokun"
		else:
			sprint_taps+=1
			sprint_distance=minf(9.0,sprint_distance+0.12)
			avatar.position.z=-sprint_distance
		return
	if fresh and attempts>=10 and drill<3:
		if drill==0:
			begin_drill()
		elif flight<=0:
			aim_x=cursor.position.x
			flight=0.001
			avatar.begin_kick(0.4 if drill==1 else 0.85)
		return
	if playing:
		if vy>=0: return
		if ready_touch():
			hits+=1
			vy=4.6
			avatar.begin_kick(0.35)
		else:
			attempts+=1
			next_drop()
		return
	var p:=Profile.clean(data)
	if p.first.is_empty() or p.last.is_empty():
		info.text="Ad ve soyad gerekli."
		return
	if fresh and attempts<10:
		playing=true
		rotate_buttons.hide()
		rotation_angle=PI
		avatar.rotation.y=PI
		draft_panel.get_parent().hide()
		var source=preload("res://scripts/football.gd").new()
		source.freeze=true
		stage.add_child(source)
		ball=source.shell
		ball.reparent(stage)
		source.queue_free()
		info.text="Top ayağa inerken yeşil düğmeye dokun."
		next_drop()
		return
	if not Profile.save(p,Profile.save_path):
		info.text="Profil kaydedilemedi. Tekrar dene."
		return
	Profile.current=p
	SceneLoading.open(get_tree(),MATCH)

func prop(parent:Node3D,at:Vector3,extent:Vector3,tint:Color) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	var shape:=BoxMesh.new()
	shape.size=extent
	node.mesh=shape
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=tint
	node.material_override=mat
	parent.add_child(node)
	node.position=at
	return node

func begin_drill() -> void:
	drill=1
	arena=Node3D.new()
	stage.add_child(arena)
	var cam:=preview.get_camera_3d()
	cam.position=Vector3(0,5.4,7.5)
	cam.fov=52
	cam.look_at(Vector3(0,0,-3.8))
	avatar.rotation.y=0
	for i in 10:
		prop(arena,Vector3(0,-0.07,2-i*1.5),Vector3(22,0.1,1.5),Color("286348") if i%2 else Color("317653"))
	for side in [-1,1]:
		prop(arena,Vector3(side*3.66,1.22,-9),Vector3(0.10,2.44,0.10),Color.WHITE)
	prop(arena,Vector3(0,2.44,-9),Vector3(7.42,0.1,0.10),Color.WHITE)
	prop(arena,Vector3(0,0.02,-9),Vector3(17,0.03,0.08),Color.WHITE)
	gate=Node3D.new()
	arena.add_child(gate)
	for side in [-1,1]:
		prop(gate,Vector3(side*0.84,0.65,0),Vector3(0.09,1.3,0.09),Color("8affe0"))
	prop(gate,Vector3(0,1.3,0),Vector3(1.76,0.09,0.09),Color("8affe0"))
	cursor=prop(arena,Vector3.ZERO,Vector3(0.18,0.12,0.55),Color("ffcd52"))
	ball.show()
	next_target()

func next_target() -> void:
	flight=0
	elapsed=0
	ball.position=Vector3(0,0.12,-0.5)
	gate.position=Vector3([-2.3,1.6,-0.8,2.45,-1.65][turns],0,-9)
	cursor.position=Vector3(0,0.08,-8.6)
	start.text="PAS" if drill==1 else "ŞUT"
	stats.text="%s   •   %d/5   •   İsabet %d" % [start.text,turns+1,accuracy[drill-1]]
	info.text="Sarı işaret hedefe geldiğinde vur. Pas testinde hedef de hareket eder."

func step_drill(dt:float) -> void:
	avatar.animate(dt,0)
	elapsed+=dt
	if drill==1: gate.position.x+=0.55*(sin(elapsed*1.6)-sin((elapsed-dt)*1.6))
	if flight<=0:
		cursor.position.x=3.55*sin(elapsed*(1.65 if drill==1 else 2.15))
		return
	flight+=dt
	var t:=minf(1,flight/(0.68 if drill==1 else 0.45))
	ball.position=Vector3(aim_x*t,0.12+(0.0 if drill==1 else 0.85*t+1.1*t*(1.0-t)),lerpf(-0.5,-9.0,t))
	ball.rotate_x(-dt*16)
	if t<1: return
	if absf(aim_x-gate.position.x)<=0.84: accuracy[drill-1]+=1
	turns+=1
	if turns==5:
		turns=0
		drill+=1
	if drill<3:
		next_target()
		return
	data.pass=42+roundi(hits*0.5)+accuracy[0]*4
	data.shot=42+accuracy[1]*4
	stats.text="Pas %d/5   •   Şut %d/5   •   %d GEN" % [accuracy[0],accuracy[1],Profile.rating(data)]
	info.text="Top sürme %d   •   Pas %d   •   Şut %d" % [data.dribble,data.pass,data.shot]
	start.text="Sprint testine başla"
	info.text="8 saniye boyunca seri dokunarak hız ve dayanıklılığını göster."
	gate.hide()
	cursor.hide()
	ball.hide()

func finish_sprint() -> void:
	sprint_started=false
	drill=4
	var build:=clampi(roundi((data.weight-70)*0.16+(data.height-178)*0.12),-5,5)
	data.speed=clampi(40+roundi(sprint_taps*0.35)-build,35,65)
	data.stamina=clampi(42+roundi(sprint_taps*0.28),40,65)
	stats.text="Hız %d • Dayanıklılık %d • GEN %d" % [data.speed,data.stamina,Profile.rating(data)]
	info.text="Top hedef kapısına hizalandığında dokun. 8 yön değiştirme denemesi."
	avatar.position=Vector3.ZERO
	ball.position=Vector3(0,0.12,-0.5)
	ball.show()
	gate.show()
	set_slalom_gate()

func set_slalom_gate() -> void:
	gate.position=Vector3(2.1 if slalom_index%2==0 else -2.1,0,-2.0)
	stats.text="Çeviklik • %d/8 • İsabet %d" % [slalom_index+1,slalom_hits]
	start.text="YÖN DEĞİŞTİR"

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		SceneLoading.open.call_deferred(get_tree(),"res://entry.tscn" if Profile.current.is_empty() else "res://career.tscn")
