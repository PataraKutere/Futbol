extends Control
const UI=preload("res://scripts/edo_career_ui.gd")
var results_panel:PanelContainer
var result_rows_box:VBoxContainer
var result_stats_box:VBoxContainer
var trial_steps:HBoxContainer
var step_labels:Array[Label]=[]
var result_profile:Label
const SceneLoading=preload("res://scripts/scene_loading.gd")
const Profile=preload("res://scripts/profile.gd")
const Templates=preload("res://scripts/player_templates.gd")
const Player=preload("res://scripts/player.gd")
const Gauge=preload("res://scripts/creator_timing_gauge.gd")
const Career=preload("res://scripts/career.gd")
const Facility=preload("res://scripts/training_facility.gd")
const STAGE_NAMES:=["TOP SEKTİRME","PAS","ŞUT","SPRİNT","ÇEVİKLİK"]
const STAGE_HELP:=[
	"Top aşağı inerken sarı işaret yeşil alana ulaşınca SEKTİR'e bir kez dokun. Çok erken veya geç dokunursan o deneme kaçırılır. 10 ayrı düşüş.",
	"Sarı nişan hedef kapısına gelince PAS'a dokun. Hedef hareket eder; topun varışına göre isabet ölçülür. 5 deneme.",
	"Sarı nişan kalenin yeşil hedef alanına gelince ŞUT'a dokun. 5 bağımsız deneme.",
	"Başladıktan sonra 8 saniye boyunca KOŞ'a seri ayrı dokunuşlar yap. Her basıp bırakış bir adım; basılı tutmak tekrar sayılmaz.",
	"Topun hareketini izle. Yeşil hedefle aynı hizadayken YÖN DEĞİŞTİR'e bir kez dokun. Sağ ve sol dönüşler sırayla, 8 deneme."]
const QUIET_SECONDS:=0.36
const JUGGLE_LOW:=0.12
const JUGGLE_HIGH:=0.64
const SKIP_HELP:="Atlama, tamamlanmış ölçümleri korur. Kalan denemelere orta başlangıç puanı uygulanır; ücretsiz yüksek puan vermez."
var trial_started:=false
var stage_serial:=0
var quiet_remaining:=0.0
var touches:Dictionary={}
var mouse_held:=false
var key_held:Dictionary={}
var captures:Dictionary={}
var result_rows:Dictionary={}
var original_draft:Dictionary={}
var profile_path:=""
var career_path:=""
var draft_scroll:ScrollContainer
var safe_margin:MarginContainer
var body_row:BoxContainer
var preview_box:VBoxContainer
var test_panel:PanelContainer
var test_title:Label
var test_help:Label
var test_status:Label
var test_result:Label
var timing_gauge:Control
var retry_button:Button
var skip_button:Button
var back_button:Button
var back_dialog:ConfirmationDialog
var start_style:StyleBoxFlat
var active_style:StyleBoxFlat
var ready_appearance:=false
var countdown:=0.0
var juggle_scored:=false
var last_attempt_note:=""
var attempt_gap:=0.0
var practice_marker:MeshInstance3D
var training_facility:Node3D
var draft_floor:MeshInstance3D
var preview_environment:Environment
var preview_light:DirectionalLight3D
var training_shadow:MeshInstance3D
var marker_material:StandardMaterial3D
var sprint_goal:=0.0
var sprint_previous:=0.0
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
	theme=UI.theme_for()

func _ready() -> void:
	profile_path=Profile.save_path
	career_path=Career.save_path
	data=Profile.load_saved(profile_path)
	if data.is_empty():
		fresh=true
		data=Profile.defaults()
		data["weak_foot"]=3
	theme_setup()
	var bg:=ColorRect.new()
	bg.color=UI.BASE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var picture:=TextureRect.new()
	picture.texture=load("res://assets/hud/menu_stadium.webp")
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.modulate=Color(0.25,0.31,0.39,0.55)
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	safe_margin=margin
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	apply_safe_area()
	resized.connect(apply_safe_area)
	var root:=VBoxContainer.new()
	root.add_theme_constant_override("separation",12)
	margin.add_child(root)
	var top:=HBoxContainer.new()
	root.add_child(top)
	var shield:=TextureRect.new()
	shield.texture=load("res://assets/branding/edo_main_192.png")
	shield.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	shield.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shield.custom_minimum_size=Vector2(48,48)
	top.add_child(shield)
	var title:=Label.new()
	title.text="FUTBOLCU OLUŞTURMA"
	title.add_theme_font_size_override("font_size",28)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var version:=Label.new()
	version.text="Sürüm "+str(ProjectSettings.get_setting("application/config/version",""))
	version.add_theme_color_override("font_color",Color("#6df1ca"))
	version.add_theme_font_size_override("font_size",16)
	top.add_child(version)
	back_button=Button.new()
	back_button.name="CreatorBack"
	back_button.text="GERİ"
	back_button.custom_minimum_size=Vector2(86,48)
	back_button.pressed.connect(request_back)
	top.add_child(back_button)
	var body:=HBoxContainer.new()
	body_row=body
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	root.add_child(body)
	var preview_card:=PanelContainer.new()
	preview_card.name="CreatorProfileCard"
	preview_card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preview_card.size_flags_stretch_ratio=0.72
	preview_card.add_theme_stylebox_override("panel",UI.surface(8))
	body.add_child(preview_card)
	var left:=VBoxContainer.new()
	preview_box=left
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preview_card.add_child(left)
	training_label(left,"01  /  FUTBOLCU",14,UI.MINT)
	var pv:=SubViewportContainer.new()
	pv.name="CreatorLivePreview"
	pv.stretch=true
	pv.custom_minimum_size=Vector2(230,220)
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
	preview_environment=env
	stage.add_child(world)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-32,145,0)
	light.light_energy=1.45
	preview_light=light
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
	draft_floor=floor_mesh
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
	stats.name="CreatorTrialStats"
	stats.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stats.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size",20)
	stats.modulate=Color("#72eac3")
	left.add_child(stats)
	result_profile=training_label(left,"",15,UI.TEXT)
	result_profile.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	result_profile.name="CreatorFinalIdentity"
	result_profile.hide()
	var scroll:=ScrollContainer.new()
	draft_scroll=scroll
	scroll.name="CreatorDraftScroll"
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
	numeric("age","Başlangıç yaşı",16,19)
	if not fresh:
		var age_field:=fields["age"] as SpinBox
		age_field.editable=false
		age_field.tooltip_text="Başlangıç yaşı sabit; yaşın kariyer sezonlarıyla ilerler."
	numeric("height","Boy (cm)",155,200)
	numeric("weight","Kilo (kg)",48,100)
	choice("foot","Baskın ayak",["Sağ","Sol"])
	numeric("weak_foot","Zayıf ayak (1–5)",1,5)
	choice("role","Mevki",Profile.ROLES,["Santrafor","Sol kanat","Sağ kanat","Orta saha","Ön libero","Sol bek","Stoper","Sağ bek","Kaleci"])
	numeric("number","Forma numarası",1,99)
	choice_idx("face","Yüz",["Dengeli","Geniş","Uzun","Arda tipi","Osimhen tipi","Mbappé tipi","Messi tipi","Ronaldo tipi"])
	choice_idx("hair","Saç",["Kısa","Üstü hacimli","Dalgalı","Tıraşlı","Yana taralı","Kıvırcık üst","Kısa fade","Yana ayrık"])
	choice_idx("skin","Ten rengi",["Buğday","Orta koyu","Açık","Koyu"])
	choice_idx("hair_color","Saç rengi",["Siyah","Kahverengi","Kumral","Sarı"])
	choice_idx("beard","Sakal",["Otomatik","Sakalsız","Kirli sakal","Kısa tam sakal"])
	build_results_panel(body)
	build_test_panel(body)
	var bottom:=HBoxContainer.new()
	bottom.name="CreatorActionRow"
	bottom.add_theme_constant_override("separation",8)
	root.add_child(bottom)
	info=Label.new()
	info.name="CreatorTryoutInfo"
	info.text="Profil cihazında saklanır."
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(info)
	retry_button=Button.new()
	retry_button.name="CreatorRetryStage"
	retry_button.text="YENİDEN"
	retry_button.custom_minimum_size=Vector2(110,48)
	retry_button.pressed.connect(retry_stage)
	bottom.add_child(retry_button)
	retry_button.hide()
	skip_button=Button.new()
	skip_button.name="CreatorSkipStage"
	skip_button.text="ATLA"
	skip_button.custom_minimum_size=Vector2(92,48)
	skip_button.tooltip_text=SKIP_HELP
	skip_button.pressed.connect(request_skip)
	bottom.add_child(skip_button)
	skip_button.hide()
	start=Button.new()
	start.name="CreatorPrimaryAction"
	start.text="Top sektirmeye başla" if fresh else "Kaydet ve kariyere geç"
	if fresh: info.text="5 kısa test. İlk testte top yeşil aralığa inerken SEKTİR'e dokun; ekrandaki işaretleri takip et."
	start.custom_minimum_size=Vector2(230,52)
	start.add_theme_font_size_override("font_size",19)
	start_style=StyleBoxFlat.new()
	start_style.bg_color=Color("#128660")
	start_style.border_color=Color("#78e7b2")
	start_style.set_corner_radius_all(9)
	start_style.set_border_width_all(1)
	start_style.content_margin_left=14
	start_style.content_margin_right=14
	active_style=start_style.duplicate()
	active_style.bg_color=Color("#15b981")
	start.add_theme_stylebox_override("normal",start_style)
	start.add_theme_stylebox_override("hover",start_style)
	start.pressed.connect(start_match)
	bottom.add_child(start)
	rebuild()

func apply_safe_area()->void:
	if not is_instance_valid(safe_margin): return
	var left:=24
	var right:=24
	var top:=16
	var bottom:=16
	if OS.get_name()=="Android":
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if screen.x>0 and safe.size.x>0:
			left=maxi(left,ceili(safe.position.x*size.x/screen.x)+8)
			right=maxi(right,ceili((screen.x-safe.end.x)*size.x/screen.x)+8)
		if screen.y>0 and safe.size.y>0:
			top=maxi(top,ceili(safe.position.y*size.y/screen.y)+6)
			bottom=maxi(bottom,ceili((screen.y-safe.end.y)*size.y/screen.y)+6)
	for side in [["left",left],["right",right],["top",top],["bottom",bottom]]:
		safe_margin.add_theme_constant_override("margin_"+str(side[0]),int(side[1]))

func training_label(parent:Control,text:String,size_px:int,tint:Color)->Label:
	var l:=Label.new()
	l.text=text
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",tint)
	parent.add_child(l)
	return l

func build_test_panel(parent:Control)->void:
	test_panel=PanelContainer.new()
	test_panel.name="CreatorTrialGuide"
	test_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	test_panel.size_flags_stretch_ratio=0.78
	test_panel.add_theme_stylebox_override("panel",UI.surface(12,UI.CARD,UI.STROKE,12))
	parent.add_child(test_panel)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",8)
	test_panel.add_child(col)
	trial_steps=HBoxContainer.new()
	trial_steps.add_theme_constant_override("separation",4)
	col.add_child(trial_steps)
	for i in 5:
		var step:=UI.badge(trial_steps,str(i+1),UI.MUTED)
		step.get_parent().size_flags_horizontal=Control.SIZE_EXPAND_FILL
		step_labels.append(step)
	test_title=training_label(col,"SEÇMELER",24,Color("#80efcc"))
	test_title.name="CreatorTrialTitle"
	test_help=training_label(col,"",16,Color("#dbe7ed"))
	test_help.name="CreatorTrialHelp"
	test_status=training_label(col,"",23,Color("#f8e6ad"))
	test_status.name="CreatorTimingStatus"
	timing_gauge=Gauge.new()
	timing_gauge.name="CreatorTimingGauge"
	col.add_child(timing_gauge)
	test_result=training_label(col,"",15,Color("#a9c7d1"))
	test_result.name="CreatorTrialLastResult"
	result_stats_box=VBoxContainer.new()
	result_stats_box.name="CreatorFinalStats"
	result_stats_box.add_theme_constant_override("separation",5)
	col.add_child(result_stats_box)
	result_stats_box.hide()
	test_panel.hide()

func build_results_panel(parent:Control)->void:
	results_panel=PanelContainer.new()
	results_panel.name="CreatorResultsTable"
	results_panel.add_theme_stylebox_override("panel",UI.surface(10,UI.CARD,UI.ACTIVE))
	results_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	results_panel.size_flags_stretch_ratio=1.10
	parent.add_child(results_panel)
	result_rows_box=VBoxContainer.new()
	result_rows_box.add_theme_constant_override("separation",5)
	results_panel.add_child(result_rows_box)
	results_panel.hide()

func update_test_steps()->void:
	for i in step_labels.size():
		step_labels[i].text=("%d ✓"%[i+1]) if result_rows.has(i) else ("%d •"%[i+1]) if i==drill else str(i+1)
		step_labels[i].add_theme_color_override("font_color",UI.MINT if result_rows.has(i) else (UI.BLUE if i==drill else UI.MUTED))

func show_result_review()->void:
	results_panel.show()
	result_stats_box.show()
	trial_steps.hide()
	result_profile.show()
	var role_names:Dictionary={"ST":"Santrafor","LW":"Sol kanat","RW":"Sağ kanat","CM":"Orta saha","DM":"Ön libero","LB":"Sol bek","CB":"Stoper","RB":"Sağ bek","GK":"Kaleci"}
	result_profile.text="%s %s\n%s • #%d\n%d yaş • %d cm • %d kg • %s"%[data.first,data.last,role_names.get(data.role,data.role),data.number,data.age,data.height,data.weight,data.country]
	for child in result_rows_box.get_children():
		result_rows_box.remove_child(child)
		child.queue_free()
	for child in result_stats_box.get_children():
		result_stats_box.remove_child(child)
		child.queue_free()
	training_label(result_rows_box,"02  /  FİZİKSEL TESTLER",14,UI.MINT)
	for i in 5:
		var row:Dictionary=result_rows.get(i,{})
		var tile:=PanelContainer.new()
		tile.name="CreatorResultRow%d"%i
		tile.add_theme_stylebox_override("panel",UI.surface(7,Color("#172c3c")))
		result_rows_box.add_child(tile)
		var stack:=VBoxContainer.new()
		stack.add_theme_constant_override("separation",2)
		tile.add_child(stack)
		var top:=HBoxContainer.new()
		stack.add_child(top)
		var name_text:=training_label(top,STAGE_NAMES[i],14,UI.TEXT)
		name_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var value_text:="—" if not row.has("score") else ("%d adım"%int(row.score) if i==3 else "%d / %d"%[int(row.score),int(row.get("total",1))])
		var value:=training_label(top,value_text,16,UI.MINT)
		value.autowrap_mode=TextServer.AUTOWRAP_OFF
		value.name="CreatorResultValue%d"%i
		if row.get("skipped",false): training_label(stack,"Kalan denemelere orta puan",12,UI.AMBER)
		elif row.has("total"): UI.stat_bar(stack,float(row.score)*100.0/maxf(1.0,float(row.total)))
		else: training_label(stack,"8 saniyelik ölçüm",12,UI.MUTED)
	training_label(result_stats_box,"03  /  BAŞLANGIÇ ÖZELLİKLERİ",14,UI.MINT)
	var names:Dictionary={"dribble":"Top sürme","pass":"Pas","shot":"Şut","speed":"Hız","stamina":"Dayanıklılık","physical":"Fizik","defense":"Savunma"}
	for key in names:
		var row:=HBoxContainer.new()
		result_stats_box.add_child(row)
		var caption:=training_label(row,names[key],13,UI.MUTED)
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		caption.autowrap_mode=TextServer.AUTOWRAP_OFF
		var value:=training_label(row,str(data[key]),15,UI.TEXT)
		value.autowrap_mode=TextServer.AUTOWRAP_OFF
		value.name="CreatorFinalStat_"+str(key)
		UI.stat_bar(result_stats_box,float(data[key]),UI.BLUE if key in ["speed","pass","defense"] else UI.ACTIVE).name="CreatorFinalBar_"+str(key)
	# Present the actual player model instead of leaving the last exercise camera.
	preview_box.get_parent().size_flags_stretch_ratio=0.80
	var cam:=preview.get_camera_3d()
	avatar.position=Vector3.ZERO
	avatar.rotation.y=PI
	cam.position=Vector3(0,1.14,3.2)
	cam.fov=43.0
	cam.look_at(Vector3(0,0.98,0.0))
	test_result.hide()

func set_timing(text:String,ready:bool,value:float=0.0,low:float=0.0,high:float=1.0)->void:
	test_status.text=text
	test_status.modulate=Color("#66f6ac") if ready else Color.WHITE
	timing_gauge.set_position_sample(value,low,high,ready)
	if ready!=ready_appearance:
		ready_appearance=ready
		start.add_theme_stylebox_override("normal",active_style if ready else start_style)
		start.add_theme_stylebox_override("hover",active_style if ready else start_style)
	if is_instance_valid(practice_marker): marker_material.albedo_color=Color("#4fe59c") if ready else Color("#be9256")
	if is_instance_valid(ball): start.modulate=Color.WHITE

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
		card.custom_minimum_size.y=48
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
	return fresh and not trial_started and not playing and attempts==0 and drill==0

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
		elif field is SpinBox: field.set_value_no_signal(data.get(key,3))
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
	field.value=data.get(key,5 if key=="weak_foot" and not fresh else 3)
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
	if trial_started or playing or drill>0: return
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

# Main exercise actions use one fresh physical pointer press. Release captures
# are stage-tagged so a finger already on the old screen cannot start the next.
func pointer_busy()->bool:
	return mouse_held or not touches.is_empty() or not key_held.is_empty()

func button_for(action:String)->Button:
	match action:
		"primary": return start
		"skip": return skip_button
		"retry": return retry_button
		"back": return back_button
	return null

func hit_action(point:Vector2)->String:
	for action in ["primary","skip","retry","back"]:
		var b:=button_for(action)
		if is_instance_valid(b) and b.is_visible_in_tree() and b.get_global_rect().has_point(point): return action
	return ""

func input_allowed(action:String)->bool:
	var b:=button_for(action)
	return is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and not is_instance_valid(back_dialog) and (action=="back" or quiet_remaining<=0.0)

func fire_action(action:String)->void:
	match action:
		"primary": start_match()
		"skip": request_skip()
		"retry": retry_stage()
		"back": request_back()

func capture_press(id:int,action:String,was_busy:bool,point:Vector2=Vector2.INF)->void:
	if action.is_empty(): return
	get_viewport().set_input_as_handled()
	var accepted:=not was_busy and input_allowed(action)
	captures[id]={"action":action,"serial":stage_serial,"release":accepted,"point":point}
	# Timing games sample touch-down; ready/start/skip/save wait for a
	# complete tap. A held button never becomes a stream of taps.
	if accepted and action=="primary" and playing:
		captures[id].release=false
		fire_action(action)

func capture_release(id:int,action_at_release:String)->void:
	if not captures.has(id): return
	get_viewport().set_input_as_handled()
	var captured:Dictionary=captures[id]
	captures.erase(id)
	if captured.release and captured.serial==stage_serial and captured.action==action_at_release and not pointer_busy() and input_allowed(captured.action):
		fire_action(captured.action)

func _input(event:InputEvent)->void:
	if not is_instance_valid(start): return
	if is_instance_valid(back_dialog): return
	if event is InputEventScreenTouch:
		var id:int=event.index
		if event.pressed:
			var busy:=pointer_busy()
			touches[id]=true
			if quiet_remaining>0.0: quiet_remaining=QUIET_SECONDS
			capture_press(id,hit_action(event.position),busy,event.position)
		else:
			touches.erase(id)
			if event.canceled and captures.has(id):
				captures.erase(id)
				get_viewport().set_input_as_handled()
			else:
				capture_release(id,hit_action(event.position))
	elif event is InputEventScreenDrag:
		if captures.has(event.index):
			if Vector2(captures[event.index].point).distance_to(event.position)>24.0: captures[event.index].release=false
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		# Native touch may produce a synthetic mouse pair. The touch id
		# already owns action routing; form controls retain emulated mouse.
		if event.device==InputEvent.DEVICE_ID_EMULATION:
			if not hit_action(event.position).is_empty() or not captures.is_empty(): get_viewport().set_input_as_handled()
			return
		if event.pressed:
			var busy:=pointer_busy()
			mouse_held=true
			if quiet_remaining>0.0: quiet_remaining=QUIET_SECONDS
			capture_press(-20,hit_action(event.position),busy,event.position)
		else:
			mouse_held=false
			capture_release(-20,hit_action(event.position))
	elif event is InputEventMouseMotion and captures.has(-20):
		if Vector2(captures[-20].point).distance_to(event.position)>24.0: captures[-20].release=false
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.keycode in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER] and (trial_started or start.has_focus()):
		var id:int=-100-int(event.keycode)
		get_viewport().set_input_as_handled()
		if event.pressed:
			if event.echo or key_held.has(id): return
			var busy:=pointer_busy()
			key_held[id]=true
			if quiet_remaining>0.0: quiet_remaining=QUIET_SECONDS
			capture_press(id,"primary",busy)
		else:
			key_held.erase(id)
			capture_release(id,"primary")

func guard_transition()->void:
	stage_serial+=1
	quiet_remaining=QUIET_SECONDS
	start.disabled=true
	retry_button.disabled=true
	skip_button.disabled=true

func reset_pointer_tracking()->void:
	touches.clear()
	captures.clear()
	key_held.clear()
	mouse_held=false

func update_release_guard(dt:float)->void:
	if quiet_remaining>0.0 and not pointer_busy():
		quiet_remaining=maxf(0.0,quiet_remaining-dt)
	var blocked:=quiet_remaining>0.0
	if trial_started:
		start.disabled=blocked
		retry_button.disabled=blocked
		skip_button.disabled=blocked

func create_trial_ball()->void:
	if is_instance_valid(ball): return
	var source=preload("res://scripts/football.gd").new()
	source.freeze=true
	stage.add_child(source)
	ball=source.shell
	ball.reparent(stage)
	source.queue_free()
	ball.name="CreatorTryoutBall"

func show_training()->void:
	trial_started=true
	original_draft=data.duplicate(true)
	rotate_buttons.hide()
	draft_scroll.hide()
	test_panel.show()
	preview_box.get_parent().size_flags_stretch_ratio=1.22
	retry_button.show()
	skip_button.show()
	create_trial_ball()
	ensure_training_facility()
	setup_juggle_scene()
	enter_ready(0,false)

func ensure_training_facility()->void:
	if not is_instance_valid(training_facility):
		training_facility=Facility.create(-9.0)
		stage.add_child(training_facility)
	if not is_instance_valid(training_shadow):
		training_shadow=Facility.contact_shadow(avatar,Vector2(0.42,0.30))
	training_shadow.show()
	training_facility.show()
	draft_floor.hide()
	if preview_environment.background_mode!=Environment.BG_SKY: Facility.style_environment(preview_environment,preview_light)

func setup_juggle_scene()->void:
	if is_instance_valid(arena):
		arena.hide()
		free_trial_arena()
	ensure_training_facility()
	training_facility.mode("juggle")
	var cam:=preview.get_camera_3d()
	# Positive Z is in front of the facing avatar, visible from the camera.
	cam.position=Vector3(1.70,1.52,3.55)
	cam.fov=45.0
	cam.look_at(Vector3(0.10,0.83,0.25))
	avatar.position=Vector3.ZERO
	rotation_angle=PI
	avatar.rotation.y=PI
	if not is_instance_valid(practice_marker):
		practice_marker=MeshInstance3D.new()
		practice_marker.name="CreatorJuggleGroundTarget"
		var mesh:=TorusMesh.new()
		mesh.inner_radius=0.265
		mesh.outer_radius=0.33
		mesh.rings=32
		mesh.ring_segments=8
		practice_marker.mesh=mesh
		marker_material=StandardMaterial3D.new()
		marker_material.albedo_color=Color("#be9256")
		marker_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		practice_marker.material_override=marker_material
		stage.add_child(practice_marker)
	practice_marker.position=Vector3(0.18,0.02,0.54)
	practice_marker.show()
	ball.position=Vector3(0.18,1.30,0.54)
	ball.show()

func free_trial_arena()->void:
	if is_instance_valid(arena): arena.queue_free()
	arena=null
	gate=null
	cursor=null

func setup_field_scene()->void:
	if is_instance_valid(practice_marker): practice_marker.hide()
	if not is_instance_valid(arena): build_drill_arena()
	arena.show()
	ensure_training_facility()
	training_facility.mode("creator_"+str(["juggle","pass","shot","sprint","slalom"][clampi(drill,0,4)]))
	# Onboarding keeps its exact test coordinates and independent timing;
	# the camera now frames each mode rather than a generic empty pitch.
	var cam:=preview.get_camera_3d()
	match drill:
		3:
			cam.position=Vector3(5.4,6.3,5.8)
			cam.fov=49.0
			cam.look_at(Vector3(0,0.55,-4.4))
		4:
			cam.position=Vector3(0,4.8,6.7)
			cam.fov=49.0
			cam.look_at(Vector3(0,0.35,-1.4))
		_:
			cam.position=Vector3(0,6.0,8.0)
			cam.fov=51.0
			cam.look_at(Vector3(0,0.40,-4.2))
	for child in gate.get_children():
		gate.remove_child(child)
		child.queue_free()
	Facility.passing_gate(gate,0.75 if drill==4 else 0.84,1.30,Facility.MINT,true)
	avatar.rotation.y=0
	avatar.position=Vector3.ZERO
	avatar.clear_tackle()

func enter_ready(stage_index:int,with_guard:bool=true)->void:
	playing=false
	sprint_started=false
	drill=stage_index
	countdown=0.0
	attempt_gap=0.0
	flight=0.0
	elapsed=0.0
	ready_appearance=false
	start.add_theme_stylebox_override("normal",start_style)
	start.add_theme_stylebox_override("hover",start_style)
	if with_guard: guard_transition()
	update_test_steps()
	if drill>=5:
		if is_instance_valid(training_facility): training_facility.mode("creator_review")
		test_title.text="SEÇMELER TAMAMLANDI"
		test_help.text="Başlangıç özelliklerin gerçek seçme sonuçlarından hesaplandı."
		test_help.hide()
		test_title.add_theme_font_size_override("font_size",20)
		test_status.add_theme_font_size_override("font_size",34)
		test_status.text="%d GEN"%Profile.rating(data)
		test_status.modulate=UI.MINT
		timing_gauge.hide()
		stats.text="%d GEN • Hazırsın"%Profile.rating(data)
		test_result.text="Top sürme %d  •  Pas %d  •  Şut %d\nHız %d  •  Dayanıklılık %d\nFizik %d  •  Savunma %d"%[data.dribble,data.pass,data.shot,data.speed,data.stamina,data.physical,data.defense]
		var skipped:=0
		for row in result_rows.values(): skipped+=1 if row.get("skipped",false) else 0
		info.text="5 test tamamlandı. "+("%d testte kalan denemelere orta başlangıç puanı uygulandı."%skipped if skipped>0 else "Puanların kaydetmeye hazır.")
		start.text="Kaydet ve kariyere geç"
		skip_button.hide()
		retry_button.text="BAŞTAN"
		ball.hide()
		gate.hide()
		cursor.hide()
		show_result_review()
		return
	results_panel.hide()
	result_stats_box.hide()
	result_profile.hide()
	trial_steps.show()
	test_result.show()
	test_help.show()
	test_title.add_theme_font_size_override("font_size",24)
	test_status.add_theme_font_size_override("font_size",23)
	timing_gauge.show()
	skip_button.show()
	retry_button.text="YENİDEN"
	test_title.text="%d / 5 • %s"%[drill+1,STAGE_NAMES[drill]]
	test_help.text=STAGE_HELP[drill]
	test_result.text=last_attempt_note if not last_attempt_note.is_empty() else SKIP_HELP
	stats.text=STAGE_NAMES[drill]+" • Hazır"
	info.text="Hazır olduğunda ayrı başlat. Önceki dokunuşlar sayılmaz."
	start.text=["Top sektirmeye başla","Pas testine başla","Şut testine başla","Sprint testine başla","Çeviklik testine başla"][drill]
	if drill==0:
		setup_juggle_scene()
		set_timing("HAZIR",false,0.9,JUGGLE_LOW/1.4,JUGGLE_HIGH/1.4)
	else:
		setup_field_scene()
		if drill in [1,2]:
			gate.show()
			cursor.show()
			ball.show()
			next_target(true)
			set_timing("HAZIR",false,(cursor.position.x+3.6)/7.2,(gate.position.x+2.76)/7.2,(gate.position.x+4.44)/7.2)
		elif drill==3:
			gate.hide()
			cursor.hide()
			ball.hide()
			set_timing("HAZIR • 8 SANİYE",false,0,0,1)
		elif drill==4:
			gate.show()
			ball.show()
			cursor.hide()
			set_slalom_gate(true)
			set_timing("HAZIR",false,0.5,0.72,0.98)

func begin_current_stage()->void:
	playing=true
	info.text="Her dokunuş ayrı sayılır. Yeniden denemek veya atlamak için alttaki düğmeleri kullan."
	countdown=0.0
	attempt_gap=0.0
	if drill==0:
		countdown=0.85
		next_drop()
		set_timing("TOPU İZLE",false,ball.position.y/1.4,JUGGLE_LOW/1.4,JUGGLE_HIGH/1.4)
	elif drill in [1,2]:
		next_target()
	elif drill==3:
		sprint_started=true
		sprint_time=0.0
		sprint_goal=0.0
		sprint_distance=0.0
		sprint_previous=0.0
		start.text="KOŞ • Seri dokun"
		set_timing("BAŞLA!",true,0.0,0,1)
	elif drill==4:
		set_slalom_gate()

func next_drop() -> void:
	if attempts>=10:
		finish_juggling(false)
		return
	ball.position=Vector3(0.18,1.10+0.12*(attempts%3),0.54)
	vy=0
	juggle_scored=false
	start.text="SEKTİR"
	stats.text="Deneme %d/10   •   Başarılı %d" % [attempts+1,hits]
	if is_instance_valid(test_status): set_timing("TOPU İZLE",false,ball.position.y/1.4,JUGGLE_LOW/1.4,JUGGLE_HIGH/1.4)

func ready_touch() -> bool:
	return playing and drill==0 and countdown<=0.0 and attempt_gap<=0.0 and not juggle_scored and vy<0 and ball.position.y>=JUGGLE_LOW and ball.position.y<=JUGGLE_HIGH

func _process(dt:float) -> void:
	update_release_guard(dt)
	if not playing or is_instance_valid(back_dialog) or quiet_remaining>0.0: return
	if countdown>0.0:
		countdown=maxf(0.0,countdown-dt)
		return
	if attempt_gap>0.0:
		attempt_gap=maxf(0.0,attempt_gap-dt)
		return
	if drill==4:
		slalom_elapsed+=dt
		var sign_side:=1.0 if slalom_index%2==0 else -1.0
		var before:=avatar.position.x
		slalom_x=3.0*sin(slalom_elapsed*1.35)*sign_side
		ball.position.x=slalom_x
		avatar.position.x=slalom_x
		var actual:=Vector3((slalom_x-before)/maxf(dt,0.0001),0,0)
		avatar.animate(dt,actual.length(),actual)
		var aligned:=absf(slalom_x-gate.position.x)<0.75
		set_timing("ŞİMDİ YÖN DEĞİŞTİR!" if aligned else "YEŞİL HİZAYI BEKLE",aligned,(slalom_x+3.0)/6.0,(gate.position.x+2.25)/6.0,(gate.position.x+3.75)/6.0)
		if slalom_elapsed>=3.25: score_slalom(false,"Süre doldu.")
		return
	if drill==3 and sprint_started:
		sprint_time=minf(8.0,sprint_time+dt)
		var before:=sprint_distance
		sprint_distance=move_toward(sprint_distance,sprint_goal,dt*7.0)
		avatar.position.z=-sprint_distance
		var actual:=Vector3(0,0,-(sprint_distance-before)/maxf(dt,0.0001))
		avatar.animate(dt,actual.length(),actual)
		stats.text="Sprint • %.1f / 8 sn • %d adım" % [sprint_time,sprint_taps]
		set_timing("KALAN %.1f SN"%(8.0-sprint_time),true,sprint_time/8.0,0,1)
		if sprint_time>=8.0: finish_sprint(false)
		return
	if drill in [1,2]:
		step_drill(dt)
		return
	if drill!=0: return
	avatar.animate(dt,0)
	vy-=6.5*dt
	ball.position.y+=vy*dt
	ball.rotate_x(dt*3)
	stats.text="Deneme %d/10   •   Başarılı %d" % [attempts+1,hits]
	var in_window:=ready_touch()
	set_timing("ŞİMDİ SEKTİR!" if in_window else ("İYİ VURUŞ" if juggle_scored else "TOP İNERKEN BEKLE"),in_window,ball.position.y/1.4,JUGGLE_LOW/1.4,JUGGLE_HIGH/1.4)
	if ball.position.y<0.08 or (juggle_scored and vy>0 and ball.position.y>1.35):
		if not juggle_scored: last_attempt_note="Geç kaldın. Yeniden zamanla."
		attempts+=1
		test_result.text=last_attempt_note
		attempt_gap=0.20
		next_drop()

func start_match() -> void:
	if quiet_remaining>0.0 or is_instance_valid(back_dialog): return
	if not fresh or (trial_started and drill>=5):
		save_and_continue()
		return
	if not trial_started:
		var p:=Profile.clean(data)
		if p.first.is_empty() or p.last.is_empty():
			info.text="Ad ve soyad gerekli."
			return
		show_training()
		begin_current_stage()
		return
	if not playing:
		begin_current_stage()
		return
	if countdown>0.0 or attempt_gap>0.0: return
	match drill:
		0:
			if vy>=0.0 or juggle_scored: return
			if ready_touch():
				hits+=1
				juggle_scored=true
				vy=4.6
				last_attempt_note="İsabet! Topu sektirdin."
				test_result.text=last_attempt_note
				set_timing("İYİ VURUŞ",false,ball.position.y/1.4,JUGGLE_LOW/1.4,JUGGLE_HIGH/1.4)
				avatar.begin_kick(0.35)
			else:
				last_attempt_note="Erken dokundun. Yeşil aralığı bekle." if ball.position.y>JUGGLE_HIGH else "Geç kaldın."
				attempts+=1
				test_result.text=last_attempt_note
				attempt_gap=0.20
				next_drop()
		1,2:
			if flight<=0.0:
				aim_x=cursor.position.x
				flight=0.001
				avatar.begin_kick(0.4 if drill==1 else 0.85)
		3:
			if sprint_started:
				sprint_taps+=1
				sprint_goal=minf(9.0,sprint_goal+0.12)
		4:
			var aligned:=absf(slalom_x-gate.position.x)<0.75
			score_slalom(aligned,"İsabet!" if aligned else "Yeşil hizayı kaçırdın.")

func score_slalom(aligned:bool,note:String)->void:
	if aligned: slalom_hits+=1
	slalom_index+=1
	last_attempt_note=note
	test_result.text=note
	if slalom_index>=8: finish_slalom(false)
	else:
		set_slalom_gate()
		attempt_gap=0.22
		set_timing("YENİ HEDEF • BEKLE",false,0.5,(gate.position.x+2.25)/6.0,(gate.position.x+3.75)/6.0)

func finish_juggling(skipped:bool)->void:
	assign_skills()
	result_rows[0]={"score":hits,"total":10,"skipped":skipped}
	last_attempt_note=("Top kontrolü %d • %d/10 puan karşılığı"%[data.dribble,hits] if skipped else "%d/10 başarılı top sektirme."%hits)
	enter_ready(1)

func finish_ball_test(skipped:bool)->void:
	var stage_index:=drill
	result_rows[stage_index]={"score":accuracy[stage_index-1],"total":5,"skipped":skipped}
	last_attempt_note=("%s %d/5 puan karşılığı" if skipped else "%s %d/5 isabet.")%[STAGE_NAMES[stage_index],accuracy[stage_index-1]]
	data.pass=42+roundi(hits*0.5)+accuracy[0]*4
	if stage_index==2: data.shot=42+accuracy[1]*4
	turns=0
	enter_ready(stage_index+1)

func finish_sprint(skipped:bool=false) -> void:
	sprint_started=false
	var build:=clampi(roundi((data.weight-70)*0.16+(data.height-178)*0.12),-5,5)
	data.speed=clampi(40+roundi(sprint_taps*0.35)-build,35,65)
	data.stamina=clampi(42+roundi(sprint_taps*0.28),40,65)
	result_rows[3]={"score":sprint_taps,"skipped":skipped}
	last_attempt_note="Hız %d • Dayanıklılık %d"%[data.speed,data.stamina]
	enter_ready(4)

func finish_slalom(skipped:bool)->void:
	data.dribble=clampi(38+hits+slalom_hits*2,38,65)
	result_rows[4]={"score":slalom_hits,"total":8,"skipped":skipped}
	enter_ready(5)

func request_skip()->void:
	if not trial_started or drill>=5 or is_instance_valid(back_dialog): return
	back_dialog=ConfirmationDialog.new()
	back_dialog.name="CreatorSkipConfirmation"
	back_dialog.title="Testi atla?"
	back_dialog.dialog_text=SKIP_HELP
	back_dialog.ok_button_text="Kalanı atla"
	back_dialog.cancel_button_text="Devam et"
	add_child(back_dialog)
	back_dialog.confirmed.connect(confirm_skip)
	back_dialog.canceled.connect(close_back_dialog)
	back_dialog.close_requested.connect(close_back_dialog)
	back_dialog.popup_centered(Vector2i(460,210))

func confirm_skip()->void:
	close_back_dialog()
	skip_stage()

func skip_stage()->void:
	if not trial_started or drill>=5: return
	last_attempt_note="Kalan denemeler orta puanla geçildi."
	match drill:
		0:
			var complete:=attempts+(1 if juggle_scored else 0)
			hits+=floori(maxi(0,10-complete)*0.5)
			attempts=10
			finish_juggling(true)
		1,2:
			accuracy[drill-1]+=roundi(maxi(0,5-turns)*0.5)
			finish_ball_test(true)
		3:
			sprint_taps+=roundi(maxf(0.0,8.0-sprint_time)*5.0)
			finish_sprint(true)
		4:
			slalom_hits+=floori(maxi(0,8-slalom_index)*0.5)
			slalom_index=8
			finish_slalom(true)

func retry_stage()->void:
	if not trial_started: return
	if drill>=5:
		request_back()
		return
	match drill:
		0: attempts=0; hits=0; juggle_scored=false
		1,2: turns=0; accuracy[drill-1]=0
		3: sprint_taps=0; sprint_time=0.0; sprint_distance=0.0; sprint_goal=0.0
		4: slalom_index=0; slalom_hits=0; slalom_elapsed=0.0
	last_attempt_note="Bu test sıfırlandı. Önceki testlerin sonuçları korunur."
	enter_ready(drill)

func request_back()->void:
	if is_instance_valid(back_dialog): return
	if trial_started:
		back_dialog=ConfirmationDialog.new()
		back_dialog.name="CreatorResetConfirmation"
		back_dialog.title="Futbolcunu düzenlemeye dön"
		back_dialog.dialog_text="Bu taslak korunur; henüz kaydedilmemiş seçme puanları sıfırlanır."
		back_dialog.ok_button_text="Taslağa dön"
		back_dialog.cancel_button_text="Devam et"
		add_child(back_dialog)
		back_dialog.confirmed.connect(reset_to_draft)
		back_dialog.canceled.connect(close_back_dialog)
		back_dialog.close_requested.connect(close_back_dialog)
		back_dialog.popup_centered(Vector2i(460,210))
	else:
		SceneLoading.open.call_deferred(get_tree(),"res://entry.tscn" if fresh else MATCH)

func close_back_dialog()->void:
	if is_instance_valid(back_dialog): back_dialog.queue_free()
	back_dialog=null
	reset_pointer_tracking()
	guard_transition()

func reset_to_draft()->void:
	if not original_draft.is_empty(): data=original_draft.duplicate(true)
	close_back_dialog()
	playing=false
	trial_started=false
	drill=0
	attempts=0
	hits=0
	accuracy=[0,0]
	turns=0
	sprint_taps=0
	sprint_time=0.0
	sprint_started=false
	sprint_goal=0.0
	sprint_distance=0.0
	slalom_index=0
	slalom_hits=0
	slalom_elapsed=0.0
	juggle_scored=false
	result_rows.clear()
	quiet_remaining=0.0
	last_attempt_note=""
	free_trial_arena()
	if is_instance_valid(ball): ball.queue_free()
	ball=null
	if is_instance_valid(practice_marker): practice_marker.hide()
	if is_instance_valid(training_facility): training_facility.hide()
	if is_instance_valid(training_shadow): training_shadow.hide()
	draft_floor.show()
	preview_environment.background_mode=Environment.BG_COLOR
	preview_environment.background_color=Color("#142a36")
	preview_environment.ambient_light_color=Color("#d1f1ee")
	preview_environment.ambient_light_energy=0.85
	preview_light.rotation_degrees=Vector3(-32,145,0)
	preview_light.light_color=Color.WHITE
	preview_light.light_energy=1.45
	test_panel.hide()
	results_panel.hide()
	result_stats_box.hide()
	result_profile.hide()
	trial_steps.show()
	test_result.show()
	draft_scroll.show()
	rotate_buttons.show()
	preview_box.get_parent().size_flags_stretch_ratio=0.72
	retry_button.hide()
	skip_button.hide()
	start.disabled=false
	start.text="Top sektirmeye başla"
	info.text="Taslak korunuyor. Seçme testlerini yeniden başlatabilirsin."
	var cam:=preview.get_camera_3d()
	cam.position=Vector3(0,1.08,3.4)
	cam.fov=43
	cam.look_at(Vector3(0,0.95,0))
	sync_draft_fields()

func save_and_continue()->void:
	if Career.active_fixture_locked():
		info.text="Devam eden maç varken futbolcu özellikleri değiştirilemez."
		return
	if not fresh:
		var stored:=Profile.load_saved(profile_path)
		if not stored.is_empty(): data.age=stored.age
	var p:=Profile.clean(data)
	if p.first.is_empty() or p.last.is_empty():
		info.text="Ad ve soyad gerekli."
		return
	if Profile.save_path!=profile_path or Career.save_path!=career_path:
		info.text="Kariyer yuvası değişti. Geri dön ve doğru kaydı aç."
		return
	if not Profile.save(p,profile_path):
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

func build_drill_arena() -> void:
	arena=Node3D.new()
	stage.add_child(arena)
	arena.name="CreatorTryoutTargets"
	gate=Node3D.new()
	gate.name="CreatorTargetGate"
	arena.add_child(gate)
	Facility.passing_gate(gate,0.84,1.30,Facility.MINT,true)
	cursor=Facility.box(arena,"CreatorAimMarker",Vector3.ZERO,Vector3(0.22,0.024,0.72),Facility.AMBER,true)
	Facility.ring(cursor,"AimReticle",0.22,0.035,Facility.AMBER)

func next_target(ready:bool=false) -> void:
	flight=0
	elapsed=0
	ball.position=Vector3(0,0.12,-0.5)
	gate.position=Vector3([-2.3,1.6,-0.8,2.45,-1.65][turns],0,-9)
	cursor.position=Vector3(0,0.08,-8.6)
	if not ready:
		start.text="PAS" if drill==1 else "ŞUT"
		stats.text="%s   •   %d/5   •   İsabet %d" % [start.text,turns+1,accuracy[drill-1]]

func step_drill(dt:float) -> void:
	avatar.animate(dt,0)
	elapsed+=dt
	if drill==1: gate.position.x+=0.55*(sin(elapsed*1.6)-sin((elapsed-dt)*1.6))
	if flight<=0:
		cursor.position.x=3.55*sin(elapsed*(1.65 if drill==1 else 2.15))
	var aligned:=absf(cursor.position.x-gate.position.x)<=0.84
	set_timing("HEDEFE GELDİ" if aligned and flight<=0.0 else ("TOP YOLDA" if flight>0.0 else "HEDEFİ TAKİP ET"),aligned and flight<=0.0,(cursor.position.x+3.6)/7.2,(gate.position.x+2.76)/7.2,(gate.position.x+4.44)/7.2)
	if flight<=0: return
	flight+=dt
	var t:=minf(1,flight/(0.68 if drill==1 else 0.45))
	ball.position=Vector3(aim_x*t,0.12+(0.0 if drill==1 else 0.85*t+1.1*t*(1.0-t)),lerpf(-0.5,-9.0,t))
	ball.rotate_x(-dt*16)
	if t<1: return
	var hit:=absf(aim_x-gate.position.x)<=0.84
	if hit: accuracy[drill-1]+=1
	test_result.text="İsabet!" if hit else "Hedefi kaçırdın."
	turns+=1
	if turns==5:
		finish_ball_test(false)
	else:
		next_target()

func set_slalom_gate(ready:bool=false) -> void:
	slalom_elapsed=0.0
	slalom_x=0.0
	avatar.position=Vector3.ZERO
	ball.position=Vector3(0,0.12,-0.5)
	gate.position=Vector3(2.1 if slalom_index%2==0 else -2.1,0,-2.0)
	if not ready:
		stats.text="Çeviklik • %d/8 • İsabet %d" % [slalom_index+1,slalom_hits]
		start.text="YÖN DEĞİŞTİR"

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(back_dialog): close_back_dialog()
		else: request_back()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_instance_valid(start):
			reset_pointer_tracking()
			if trial_started: guard_transition()
