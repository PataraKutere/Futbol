extends Node3D
## Physical, bounded weekly drills. No full-match tuning is modified.
const UI=preload("res://scripts/edo_career_ui.gd")
var state_label:Label
var attempt_badges:Array[Label]=[]
var action_started:=false
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Football=preload("res://scripts/football.gd")
const Player=preload("res://scripts/player.gd")
const Tuning=preload("res://scripts/match_tuning.gd")
const Delivery=preload("res://scripts/delivery_engine.gd")
const DribbleSkill=preload("res://scripts/dribble_skill.gd")
const GroundPass=preload("res://scripts/ground_pass_profile.gd")
const AnimBridge=preload("res://scripts/player_anim_bridge.gd")
const SceneLoading=preload("res://scripts/scene_loading.gd")
const Facility=preload("res://scripts/training_facility.gd")
const TARGETS:=[Vector2(-2,-8),Vector2(3,-10),Vector2(0,-13),Vector2(-4,-11),Vector2(4,-14),Vector2(-1.5,-15)]
const HALF_GATE:=0.75
const SHOT_TARGETS:=[Vector2(-2.55,0.47),Vector2(2.55,0.47),Vector2(0,1.7),Vector2(-2.55,1.7),Vector2(2.55,1.7),Vector2(0,0.47)]
const SHOT_PLANE:=-14.0
const SHOT_HALF_WIDTH:=0.68
const SHOT_HALF_HEIGHT:=0.43
const COURSE:=[Vector2(-2,-4),Vector2(3,-7),Vector2(-3,-9),Vector2(3,-12),Vector2(-2,-15),Vector2(0,-17)]
const COURSE_RADIUS:=1.10
const COURSE_LEG_SECONDS:=9.0
const SPRINT_MIN_SPEED:=5.6
const BALANCE_MAX_SPEED:=0.85
const BALANCE_HOLD:=0.40
const BALL_HOME:=Vector3(0,Football.RADIUS+0.02,0)
# Six bounded independent stations. Each begins behind a genuine collidable cone.
const DRIBBLE_GATES:=[Vector2(-2.05,-3.2),Vector2(2.05,-3.6),Vector2(-2.35,-4.0),Vector2(2.35,-4.0),Vector2(-2.7,-4.4),Vector2(2.7,-4.4)]
const DRIBBLE_GATE_HALF:=0.83
const CONE_RADIUS:=0.36
const SETTLE_SECONDS:=0.18

var ticket:Dictionary={}
var player:CharacterBody3D
var ball:RigidBody3D
var gate:Node3D
var aim_line:MeshInstance3D
var aim:HSlider
var power:HSlider
var pass_button:Button
var quit_button:Button
var score:Label
var feedback:Label
var target_label:Label
var attempts:=0
var hits:=0
var flying:=false
var finished:=false
var saved:=false
var returning:=false
var age:=0.0
var ready_delay:=0.0
var previous:=BALL_HOME
var mode:="pass"
var practice:=false
var timed_out:=false
var elapsed:=0.0
var timer_label:Label
var timer_bar:ProgressBar
var attempt_segments:Array[ColorRect]=[]
var training_facility:Node3D
var training_panel:PanelContainer
var movement_pad:PanelContainer
var loft:HSlider
var sprint_button:Button
var sprinting:=false
var move_buttons:Dictionary={}
var course_age:=0.0
var balance_hold:=0.0
var started:=false
var cone:StaticBody3D
var skill_button:Button
var dribble_carrier:=false
var skill_move:Dictionary={}
var skill_cooldown:=0.0
var settle:=0.0
var skill_contacts:=0
var total_skill_contacts:=0
var station_contact:=false
var skill_attempts:=0
var dribble_hint:Label
var touch_move_ids:Dictionary={}
var dribble_pad_buttons:Dictionary={}
var trajectory_guide:Line2D
var trajectory_endpoint:Line2D
var target_pointer:Label
var start_hint:Label
var flight_crossing:=Vector3.INF
var preview_crossing:=Vector3.INF
var preview_points:PackedVector3Array=[]
var action_touch_ids:Dictionary={}



func _ready() -> void:
	ticket=Career.weekly_drill_ticket.duplicate(true)
	if ticket.is_empty():
		SceneLoading.open.call_deferred(get_tree(),"res://career.tscn")
		set_physics_process(false)
		return
	mode=str(ticket.get("mode","pass"))
	practice=bool(ticket.get("practice",false))
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#193e44")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#dcebe5")
	env.ambient_light_energy=0.85
	world.environment=env
	add_child(world)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-55,-35,0)
	light.light_energy=1.1
	add_child(light)
	Facility.style_environment(env,light)
	var pitch:=StaticBody3D.new()
	pitch.collision_layer=1
	pitch.collision_mask=0
	add_child(pitch)
	pitch.position=Vector3(0,-0.1,-7.5)
	var col:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(22,0.2,23)
	col.shape=shape
	pitch.add_child(col)
	# Shared visual facility, not part of the drill's physical floor.
	training_facility=Facility.create(SHOT_PLANE)
	add_child(training_facility)
	training_facility.mode(mode)
	var cam:=Camera3D.new()
	add_child(cam)
	cam.name="TrainingCamera"
	cam.position=Vector3(2.4,10.4,9.2)
	cam.look_at(Vector3(2.4,0.4,-7.4))
	cam.fov=53
	if mode=="sprint":
		# The entire six-leg course, but with both movement and target
		# clear of the two separate touch control regions.
		cam.position=Vector3(2.6,13.5,11.4)
		cam.look_at(Vector3(2.6,0.4,-8.2))
		cam.fov=51
	cam.current=true
	if mode=="dribble":
		# Keep this short station comfortably visible between the movement pad
		# and action buttons, rather than zooming to an unused full pitch.
		cam.position=Vector3(1.35,7.0,6.3)
		cam.look_at(Vector3(1.35,0.35,-2.15))
		cam.fov=52
	player=Player.new()
	var identity:=Career.effective_profile(Profile.current)
	player.setup(0,Vector3(0,0,0.7),false,int(identity.get("number",9)),identity,Color(Career.club(Career.current.club).get("color","#277bad")))
	add_child(player)
	Facility.contact_shadow(player,Vector2(0.40,0.28))
	gate=Node3D.new()
	gate.name="TrainingActiveGate"
	add_child(gate)
	if mode!="sprint":
		ball=Football.new()
		add_child(ball)
		if mode!="dribble":
			aim_line=Facility.box(self,"TrainingAimLine",Vector3.ZERO,Vector3(0.040,0.012,4),Facility.AMBER,true)
			Facility.box(aim_line,"AimTip",Vector3(0,0,-1.9),Vector3(0.21,0.01,0.10),Facility.AMBER,true)
		else:
			setup_cone()
			ball.contact_monitor=true
			ball.max_contacts_reported=4
			ball.body_entered.connect(func(body:Node):
				if body==cone and mode=="dribble" and started and not finished and ready_delay<=0.0:
					station_contact=true)
	build_ui()
	reset_attempt()

func box(parent:Node3D,at:Vector3,dimensions:Vector3,tint:Color) -> MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	var geometry:=BoxMesh.new()
	geometry.size=dimensions
	mesh.mesh=geometry
	var material:=StandardMaterial3D.new()
	material.albedo_color=tint
	mesh.material_override=material
	parent.add_child(mesh)
	mesh.position=at
	return mesh

func build_ui() -> void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	trajectory_guide=Line2D.new()
	trajectory_guide.name="EstimatedBallPath"
	trajectory_guide.width=2.25
	trajectory_guide.default_color=Color("#ebf4d3c9")
	layer.add_child(trajectory_guide)
	trajectory_endpoint=Line2D.new()
	trajectory_endpoint.name="EstimatedBallCrossing"
	trajectory_endpoint.width=2.25
	trajectory_endpoint.default_color=Color("#ebf4d3")
	layer.add_child(trajectory_endpoint)
	target_pointer=Label.new()
	target_pointer.name="ActualTargetPointer"
	target_pointer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	target_pointer.add_theme_color_override("font_color",Facility.AMBER)
	target_pointer.add_theme_color_override("font_outline_color",Color("#14251d"))
	target_pointer.add_theme_constant_override("outline_size",5)
	target_pointer.add_theme_font_size_override("font_size",16)
	layer.add_child(target_pointer)
	var panel:=PanelContainer.new()
	training_panel=panel
	panel.name="TrainingHUD"
	panel.theme=UI.theme_for()
	layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left=-330
	panel.offset_right=-16
	panel.offset_top=18
	panel.offset_bottom=-18
	if OS.get_name()=="Android":
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if screen.x>0 and safe.size.x>0:
			var inset:=maxf(16.0,float(screen.x-safe.end.x)*get_viewport().get_visible_rect().size.x/float(screen.x)+12.0)
			panel.offset_left-=inset-16
			panel.offset_right=-inset
	panel.add_theme_stylebox_override("panel",UI.surface(9,Color("#1c2938f5"),UI.STROKE))
	var scroll:=ScrollContainer.new()
	scroll.name="TrainingHUDScroll"
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var shell:=VBoxContainer.new()
	shell.add_theme_constant_override("separation",5)
	panel.add_child(shell)
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	shell.add_child(scroll)
	var v:=VBoxContainer.new()
	v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	v.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation",2)
	scroll.add_child(v)
	var header:=HBoxContainer.new()
	v.add_child(header)
	var brand:=title(header,"EDO / ANTRENMAN",12)
	brand.modulate=UI.MINT
	brand.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	state_label=UI.badge(header,"HAZIR",UI.MINT)
	state_label.name="TrainingState"
	title(v,{"pass":"PAS HEDEFİ","shot":"ŞUT BÖLGESİ","sprint":"DEPAR / DENGE","dribble":"ÇALIM PARKURU"}.get(mode,"ANTRENMAN"),21)
	timer_label=title(v,"60 sn • "+("Serbest çalışma" if practice else "Haftalık XP"),17)
	timer_bar=ProgressBar.new()
	timer_bar.name="TrainingTimerBar"
	timer_bar.min_value=0
	timer_bar.max_value=Career.WEEKLY_DRILL_MAX_SECONDS
	timer_bar.value=Career.WEEKLY_DRILL_MAX_SECONDS
	timer_bar.show_percentage=false
	timer_bar.custom_minimum_size.y=6
	for state in ["background","fill"]:
		var bar_style:=StyleBoxFlat.new()
		bar_style.set_corner_radius_all(3)
		bar_style.bg_color=UI.ACTIVE if state=="fill" else Color("#304354")
		timer_bar.add_theme_stylebox_override(state,bar_style)
	v.add_child(timer_bar)
	var progress_row:=HBoxContainer.new()
	progress_row.name="TrainingAttempts"
	progress_row.add_theme_constant_override("separation",4)
	v.add_child(progress_row)
	for i in range(Career.WEEKLY_DRILL_ATTEMPTS):
		var segment:=ColorRect.new()
		segment.color=Color("#304354")
		segment.custom_minimum_size.y=21
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.mouse_filter=Control.MOUSE_FILTER_IGNORE
		progress_row.add_child(segment)
		attempt_segments.append(segment)
		var number:=Label.new()
		number.text=str(i+1)
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		number.add_theme_font_size_override("font_size",12)
		number.mouse_filter=Control.MOUSE_FILTER_IGNORE
		segment.add_child(number)
		number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		attempt_badges.append(number)
	score=title(v,"",17)
	target_label=title(v,"",15)
	feedback=title(v,"Hedefi tamamla." if mode=="sprint" else ("Topu sür, çalım yap ve sarı kapıdan geçir." if mode=="dribble" else "Yönü ve gücü ayarla; topu hedef bölgesinden geçir."),16)
	if mode=="sprint":
		build_dribble_pad(layer)
		start_hint=title(v,"Sol tuşlarla ilerle. Sarı halka: depar. Yeşil: dur ve bekle.",14)
		sprint_button=button(shell,"Depar: KAPALI","SprintToggle",toggle_sprint)
		pass_button=button(shell,"Parkura başla","PassButton",start_course)
	elif mode=="dribble":
		dribble_hint=title(v,"Sol yön tuşu + ÇALIM • top ayağa yakın",14)
		build_dribble_pad(layer)
		skill_button=button(shell,"ÇALIM","SkillButton",request_skill)
		skill_button.disabled=true
		sprint_button=button(shell,"Depar: KAPALI","SprintToggle",toggle_sprint)
		pass_button=button(shell,"Parkura başla","PassButton",start_dribble)
	else:
		var aim_value:=title(v,"Yön: 0° (− sol / + sağ)",15)
		aim=slider(v,"Aim",-35,35,0,0.25)
		aim.value_changed.connect(func(value:float):aim_value.text="Yön: %.1f° (− sol / + sağ)" % value)
		var power_value:=title(v,"Güç: %65",15)
		power=slider(v,"Power",0.15,1.0,0.65,0.05)
		power.value_changed.connect(func(value:float):power_value.text="Güç: %d%%" % roundi(value*100))
		if mode=="shot":
			var loft_value:=title(v,"Yükseklik: %25 (yerden / havadan)",15)
			loft=slider(v,"Loft",0.45,8.7,2.5,0.05)
			loft.value_changed.connect(func(value:float):loft_value.text="Yükseklik: %d%% (yerden / havadan)" % roundi(inverse_lerp(0.45,8.7,value)*100))
		start_hint=title(v,"Sarı hedef • açık renkli çizgi tahmini gidiş. Vuruş ayrı düğmeyle.",14)
		pass_button=button(shell,"ŞUT" if mode=="shot" else "PAS","PassButton",shoot)
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	quit_button=button(shell,"Vazgeç / Çık","QuitButton",leave)
	layout_training_hud()
	get_viewport().size_changed.connect(layout_training_hud)
	get_viewport().size_changed.connect(func():refresh_training_guides.call_deferred())

func layout_training_hud()->void:
	if not is_instance_valid(training_panel): return
	var extent:=get_viewport().get_visible_rect().size
	var inset:=Vector4(16,18,16,18)
	if OS.get_name()=="Android":
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if screen.x>0 and safe.size.x>0:
			inset.x=maxf(inset.x,float(safe.position.x)*extent.x/screen.x+12.0)
			inset.z=maxf(inset.z,float(screen.x-safe.end.x)*extent.x/screen.x+12.0)
		if screen.y>0 and safe.size.y>0:
			inset.y=maxf(inset.y,float(safe.position.y)*extent.y/screen.y+8.0)
			inset.w=maxf(inset.w,float(screen.y-safe.end.y)*extent.y/screen.y+8.0)
	var width:=clampf(extent.x*0.255,292.0,330.0)
	training_panel.offset_left=-width-inset.z
	training_panel.offset_right=-inset.z
	training_panel.offset_top=inset.y
	training_panel.offset_bottom=-inset.w
	if is_instance_valid(movement_pad):
		movement_pad.offset_left=inset.x
		movement_pad.offset_right=inset.x+234.0
		movement_pad.offset_top=-inset.w-168.0
		movement_pad.offset_bottom=-inset.w

func title(parent:Control,content:String,font:int) -> Label:
	var l:=Label.new()
	l.text=content
	l.add_theme_font_size_override("font_size",font)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func slider(parent:Control,id:String,minimum:float,maximum:float,value:float,step:float) -> HSlider:
	var s:=HSlider.new()
	s.name=id
	s.min_value=minimum
	s.max_value=maximum
	s.step=step
	s.value=value
	s.custom_minimum_size.y=30
	s.value_changed.connect(func(_v):preview_aim())
	parent.add_child(s)
	return s

func button(parent:Control,content:String,id:String,callback:Callable) -> Button:
	var b:=Button.new()
	b.name=id
	b.text=content
	UI.decorate_button(b,id in ["PassButton","SkillButton"],44)
	b.add_theme_font_size_override("font_size",17)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func direction() -> Vector3:
	var theta:=deg_to_rad(aim.value)
	return Vector3(sin(theta),0,-cos(theta))

func launch_velocity() -> Vector3:
	var speed:float=lerpf(3.0,19.0,power.value)*clampf(player.skill("pass"),0.75,1.15)
	var lift:=Tuning.PASS_GROUND_LOFT
	if mode=="shot":
		speed=Tuning.shot_speed(power.value,player.skill("shot"))
		lift=loft.value
	return direction()*speed+Vector3.UP*lift

func preview_aim() -> void:
	if mode in ["sprint","dribble"] or flying or finished or aim==null or player==null or gate==null:
		return
	var d:=direction()
	# Actual plane at the active target, not the previous four-metre
	# arrow which ended far short of the gate and hid lateral error.
	var extent:=absf(gate.position.z/d.z)
	aim_line.position=d*extent*0.5+Vector3(0,0.02,0)
	aim_line.rotation.y=atan2(-d.x,-d.z)
	aim_line.scale.z=extent/4.0
	player.facing=d
	player.rig.rotation.y=atan2(-d.x,-d.z)
	player.position=-d*0.70
	build_prediction()
	refresh_training_guides()

func build_prediction()->void:
	preview_points.clear()
	preview_crossing=Vector3.INF
	if mode=="pass":
		# No promise about rolling distance: ground-contact friction is
		# authoritative in the actual rigid body. Show directional ray.
		preview_crossing=direction()*absf(gate.position.z/direction().z)+Vector3.UP*Football.RADIUS
		preview_points.append(BALL_HOME)
		preview_points.append(preview_crossing)
		return
	# Same free-flight step as the real delivery engine, with estimated
	# pitch bounce. This is display-only; the scored crossing always
	# comes from the actual live RigidBody3D.
	var p:=BALL_HOME
	var v:=launch_velocity()
	const DT:=1.0/60.0
	preview_points.append(p)
	for i in range(300):
		var before:=p
		var airborne:=p.y>Football.RADIUS+0.055 or absf(v.y)>0.80
		v=Delivery.flight_step(v,0.0,DT,0.1,airborne)
		p+=v*DT
		if p.y<Football.RADIUS:
			p.y=Football.RADIUS
			v.y=absf(v.y)*Tuning.BALL_BOUNCE
		if before.z>gate.position.z and p.z<=gate.position.z:
			preview_crossing=before.lerp(p,(before.z-gate.position.z)/(before.z-p.z))
			preview_points.append(preview_crossing)
			break
		if i%4==0: preview_points.append(p)
		if absf(p.x)>10.0 or v.length()<0.15: break

func refresh_training_guides()->void:
	if not is_instance_valid(target_pointer) or not is_instance_valid(gate): return
	var camera:=get_viewport().get_camera_3d()
	if camera==null: return
	var active:=not finished and ready_delay<=0.0
	target_pointer.visible=active
	if active:
		var target:=gate.position
		target.y+=0.68 if mode=="shot" else 1.02
		var point:=camera.unproject_position(target)
		target_pointer.text=("DEPAR" if attempts%2==0 else "DUR") if mode=="sprint" else "HEDEF %d"%(attempts+1)
		target_pointer.position=point-Vector2(target_pointer.get_minimum_size().x*0.5,22)
	var show_path:=active and not flying and mode in ["pass","shot"] and preview_points.size()>1
	trajectory_guide.visible=show_path
	trajectory_endpoint.visible=show_path and preview_crossing.is_finite() and mode=="shot"
	if show_path:
		var points:=PackedVector2Array()
		for point in preview_points:
			points.append(camera.unproject_position(point))
		trajectory_guide.points=points
		if trajectory_endpoint.visible:
			var center:=camera.unproject_position(preview_crossing)
			var ring:=PackedVector2Array()
			for i in range(25):
				var angle:=TAU*float(i)/24.0
				ring.append(center+Vector2(cos(angle),sin(angle))*6.0)
			trajectory_endpoint.points=ring

func clear_guides()->void:
	if is_instance_valid(trajectory_guide): trajectory_guide.hide()
	if is_instance_valid(trajectory_endpoint): trajectory_endpoint.hide()
	if is_instance_valid(target_pointer): target_pointer.hide()

func clear_gate() -> void:
	for node in gate.get_children():
		gate.remove_child(node)
		node.queue_free()

func reset_attempt() -> void:
	clear_gate()
	age=0
	flying=false
	if mode=="sprint":
		reset_course_gate()
		return
	if mode=="dribble":
		reset_dribble_station()
		return
	ball.freeze=true
	ball.position=BALL_HOME
	ball.linear_velocity=Vector3.ZERO
	ball.angular_velocity=Vector3.ZERO
	ball.spin=0
	previous=BALL_HOME
	if mode=="shot":
		var target:Vector2=SHOT_TARGETS[attempts]
		gate.position=Vector3(target.x,target.y,SHOT_PLANE)
		Facility.goal_target(gate,SHOT_HALF_WIDTH,SHOT_HALF_HEIGHT,Facility.AMBER)
		target_label.text="Hedef %d / 6 • %s %s" % [attempts+1,"Sol" if target.x<0 else ("Sağ" if target.x>0 else "Orta"),"üst" if target.y>1.0 else "alt"]
	else:
		var target:Vector2=TARGETS[attempts]
		gate.position=Vector3(target.x,0,target.y)
		Facility.passing_gate(gate,HALF_GATE,0.80,Facility.AMBER)
		target_label.text="Hedef %d / %d • %s • %.0f m" % [attempts+1,Career.WEEKLY_DRILL_ATTEMPTS,"Sol" if target.x<0 else ("Sağ" if target.x>0 else "Orta"),target.length()]
	pass_button.disabled=false
	aim.editable=true
	power.editable=true
	if loft!=null:
		loft.editable=true
	aim_line.show()
	show_training_state("HAZIR",UI.MINT)
	update_score()
	preview_aim()

func show_training_state(text:String,color:Color)->void:
	if not is_instance_valid(state_label): return
	state_label.text=text
	state_label.add_theme_color_override("font_color",color)

func update_score() -> void:
	score.text="%d / 6 hedef • %d hak kaldı\n%s" % [hits,Career.WEEKLY_DRILL_ATTEMPTS-attempts,"Serbest çalışma • XP yok" if practice else "Mevcut isabet XP: +%d (tamamla)" % (hits*Career.WEEKLY_DRILL_XP_PER_HIT if Career.current.level<99 else 0)]

func reset_course_gate() -> void:
	var target:Vector2=COURSE[attempts]
	gate.position=Vector3(target.x,0,target.y)
	var tint:=Facility.AMBER if attempts%2==0 else Facility.MINT
	Facility.ring(gate,"TrainingCourseRing",COURSE_RADIUS,0.10,tint)
	Facility.ring(gate,"TrainingCourseCenter",0.20,0.035,tint)
	training_facility.show_route(player.position,gate.position)
	course_age=0.0
	balance_hold=0.0
	update_score()
	update_course_label()
	refresh_training_guides()

func update_course_label() -> void:
	var task:="Deparla halkaya gir" if attempts%2==0 else "Halkada dur ve dengeni koru"
	target_label.text="Hedef %d / 6 • %s • %.0f sn" % [attempts+1,task,maxf(0,COURSE_LEG_SECONDS-course_age)]
	if is_instance_valid(start_hint) and started:
		var speed:=flat(player.velocity).length()
		start_hint.text=("Hız %.1f / %.1f m/sn" % [speed,SPRINT_MIN_SPEED*player.skill("speed")]) if attempts%2==0 else ("Denge %.1f / %.1f sn • hareketsiz kal" % [balance_hold,BALANCE_HOLD])

func start_course() -> void:
	if finished:
		if not timed_out and not saved:
			persist_result()
		return
	started=true
	action_started=true
	show_training_state("AKTİF",UI.MINT)
	pass_button.disabled=true
	pass_button.text="Parkur başladı"
	feedback.text="Sarı: depar • Yeşil: dur ve dengelen"

func toggle_sprint() -> void:
	if finished:
		return
	sprinting=not sprinting
	sprint_button.text="Depar: AÇIK" if sprinting else "Depar: KAPALI"

func course_direction() -> Vector3:
	var resultant:=Vector2.ZERO
	# Touch ownership wins over mouse emulation of the same presses.
	if touch_move_ids.is_empty():
		for key in move_buttons: resultant+=key
	else:
		for d in touch_move_ids.values(): resultant+=d
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		resultant.x-=1
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		resultant.x+=1
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		resultant.y-=1
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		resultant.y+=1
	return Vector3(resultant.x,0,resultant.y).limit_length(1.0)

func process_course(delta:float) -> void:
	if not started:
		return
	course_age+=delta
	var sprint_requested:=sprinting or Input.is_physical_key_pressed(KEY_SHIFT)
	player.drive(course_direction(),sprint_requested,delta)
	var speed:=Vector2(player.velocity.x,player.velocity.z).length()
	var distance:=Vector2(player.position.x-gate.position.x,player.position.z-gate.position.z).length()
	if player.position.y< -0.5 or absf(player.position.x)>10.0 or player.position.z< -18.3 or player.position.z>3.2:
		finish_timeout("Parkur dışına çıktın. XP kazanılmadı.")
		return
	if attempts%2==0:
		if distance<=COURSE_RADIUS and sprint_requested and speed>=SPRINT_MIN_SPEED*player.skill("speed"):
			record_attempt(true)
			return
	else:
		balance_hold=balance_hold+delta if distance<=COURSE_RADIUS and speed<=BALANCE_MAX_SPEED else 0.0
		if balance_hold>=BALANCE_HOLD:
			record_attempt(true)
			return
	if course_age>=COURSE_LEG_SECONDS:
		var reason:="Halkaya %.1f m uzak kaldın." % distance if distance>COURSE_RADIUS else ("Depar hızına ulaş." if attempts%2==0 else "Halka içinde durup dengeni koru.")
		record_attempt(false,reason)
		return
	update_course_label()

func shoot() -> void:
	if finished:
		if not saved and not timed_out:
			persist_result()
		return
	if flying or ready_delay>0.0 or returning:
		return
	var d:=direction()
	var launch:=launch_velocity()
	var speed:=flat(launch).length()
	var lift:=launch.y
	flight_crossing=Vector3.INF
	ball.freeze=false
	ball.sleeping=false
	ball.strike(d,speed,lift)
	player.begin_kick(power.value,0.70,"shot" if mode=="shot" else "pass")
	flying=true
	action_started=true
	show_training_state("AKTİF",UI.MINT)
	age=0.0
	pass_button.disabled=true
	aim.editable=false
	power.editable=false
	if loft!=null:
		loft.editable=false
	aim_line.hide()
	refresh_training_guides()
	feedback.text="Top hareket halinde…"

func _physics_process(delta:float) -> void:
	if player==null or returning:
		return
	if finished or get_tree().get_first_node_in_group("scene_loading_overlay")!=null:
		return
	elapsed=minf(Career.WEEKLY_DRILL_MAX_SECONDS,elapsed+delta)
	if is_instance_valid(timer_bar): timer_bar.value=Career.WEEKLY_DRILL_MAX_SECONDS-elapsed
	timer_label.text="%d sn • %s" % [ceili(Career.WEEKLY_DRILL_MAX_SECONDS-elapsed),"Serbest çalışma" if practice else "Haftalık XP"]
	if elapsed>=Career.WEEKLY_DRILL_MAX_SECONDS:
		finish_timeout("Süre doldu. Tamamlanmayan çalışma XP kazandırmaz.")
		return
	if mode=="sprint":
		process_course(delta)
		return
	if mode=="dribble":
		process_dribble(delta)
		return
	player.animate(delta,0.0)
	if ready_delay>0.0:
		ready_delay=maxf(0,ready_delay-delta)
		if ready_delay==0:
			reset_attempt()
		return
	if not flying:
		return
	age+=delta
	var now:Vector3=ball.position
	if previous.z>gate.position.z and now.z<=gate.position.z:
		var crossing:=previous.lerp(now,(previous.z-gate.position.z)/(previous.z-now.z))
		flight_crossing=crossing
		var valid:=absf(crossing.x-gate.position.x)<=HALF_GATE-Football.RADIUS and crossing.y<=0.5
		if mode=="shot":
			valid=absf(crossing.x-gate.position.x)<=SHOT_HALF_WIDTH-Football.RADIUS and absf(crossing.y-gate.position.y)<=SHOT_HALF_HEIGHT-Football.RADIUS
		var offset:float=crossing.x-gate.position.x
		var width:float=(SHOT_HALF_WIDTH if mode=="shot" else HALF_GATE)-Football.RADIUS
		var reason:="HEDEF BAŞARILI!"
		if not valid:
			if absf(offset)>width:
				reason="Hedefin %s %.1f m; yönü düzelt." % ["sağında" if offset>0 else "solunda",absf(offset)]
			elif mode=="pass":
				reason="Top fazla yükseldi; yerden pası hedefle."
			else:
				reason="Vuruş %s; yüksekliği düzelt." % ("yüksek" if crossing.y>gate.position.y else "alçak")
		record_attempt(valid,reason)
	elif age>=5.0 or absf(now.x)>10 or now.z< -18 or now.y< -1 or (age>0.35 and ball.linear_velocity.length()<0.15):
		record_attempt(false,"Top hedef çizgisine ulaşmadı; yönü/gücü düzelt.")
	previous=now

func record_attempt(success:bool,reason:String="") -> void:
	flying=false
	clear_guides()
	if attempts<attempt_segments.size():
		attempt_segments[attempts].color=Color("#126444") if success else Color("#773f46")
		attempt_badges[attempts].text=("%d ✓"%[attempts+1]) if success else ("%d ×"%[attempts+1])
	attempts+=1
	hits+=1 if success else 0
	feedback.text=reason if not reason.is_empty() else ("HEDEF BAŞARILI!" if success else "Hedef tamamlanamadı.")
	update_score()
	if attempts>=Career.WEEKLY_DRILL_ATTEMPTS:
		finished=true
		sprinting=false
		if is_instance_valid(sprint_button): sprint_button.disabled=true
		if is_instance_valid(ball): ball.freeze=true
		move_buttons.clear()
		touch_move_ids.clear()
		if mode=="dribble":
			ball.freeze=true
			skill_button.disabled=true
			sprint_button.disabled=true
		persist_result()
	elif mode=="dribble":
		ball.freeze=true
		skill_move.clear()
		move_buttons.clear()
		touch_move_ids.clear()
		skill_button.disabled=true
		pass_button.disabled=true
		ready_delay=0.75
	elif mode=="sprint":
		clear_gate()
		reset_course_gate()
	else:
		ready_delay=0.75
		show_training_state("BEKLE",UI.AMBER)

func finish_timeout(reason:String) -> void:
	timed_out=true
	finished=true
	show_training_state("SÜRE DOLDU",UI.AMBER)
	clear_guides()
	sprinting=false
	flying=false
	move_buttons.clear()
	touch_move_ids.clear()
	if ball!=null:
		ball.freeze=true
	if aim_line!=null:
		aim_line.hide()
	if aim!=null:
		aim.editable=false
		power.editable=false
	if loft!=null:
		loft.editable=false
	if sprint_button!=null:
		sprint_button.disabled=true
	if skill_button!=null:
		skill_button.disabled=true
	pass_button.disabled=true
	Career.cancel_weekly_drill(ticket)
	feedback.text=reason
	quit_button.text="Kariyere dön"

func persist_result() -> void:
	if saved:
		return
	saved=Career.complete_weekly_drill(ticket,hits,attempts)
	if saved:
		show_training_state("TAMAMLANDI",UI.MINT)
		feedback.text="%d/6 hedef • Serbest çalışma • +0 XP" % hits if practice else "%d/6 hedef • Kazanılan XP: +%d" % [hits,Career.current.weekly_training_last.xp]
		if mode=="dribble":
			feedback.text+="\nGerçek çalım teması: %d / %d" % [total_skill_contacts,skill_attempts]
		pass_button.text="Tamamlandı"
		pass_button.disabled=true
		quit_button.text="Kariyere dön"
	else:
		feedback.text="Kayıt tamamlanamadı. Tekrar kaydet veya çık."
		pass_button.text="Tekrar kaydet"
		pass_button.disabled=false

func leave() -> void:
	if returning:
		return
	if SceneLoading.open(get_tree(),"res://career.tscn")==OK:
		returning=true
		if not saved:
			Career.cancel_weekly_drill(ticket)

func _exit_tree() -> void:
	if not saved:
		Career.cancel_weekly_drill(ticket)

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		action_touch_ids.clear()
		move_buttons.clear()
		touch_move_ids.clear()
		if mode in ["sprint","dribble"]:
			sprinting=false
			if is_instance_valid(sprint_button): sprint_button.text="Depar: KAPALI"
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		leave()

func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0.0,v.z)

func setup_cone()->void:
	cone=StaticBody3D.new()
	cone.name="CourseCone"
	cone.collision_layer=1
	cone.collision_mask=0
	add_child(cone)
	var col:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=CONE_RADIUS
	shape.height=0.70
	col.shape=shape
	col.position.y=0.35
	cone.add_child(col)
	var mesh:=MeshInstance3D.new()
	var visual:=CylinderMesh.new()
	visual.top_radius=0.08
	visual.bottom_radius=CONE_RADIUS
	visual.height=0.70
	visual.radial_segments=24
	mesh.mesh=visual
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("#f77f32")
	mesh.material_override=material
	cone.add_child(mesh)
	mesh.position.y=0.35
	Facility.box(cone,"ConeRubberBase",Vector3(0,0.030,0),Vector3(0.50,0.06,0.50),Color("#303b3b"))
	var stripe:=CylinderMesh.new()
	stripe.top_radius=0.165
	stripe.bottom_radius=0.210
	stripe.height=0.11
	stripe.radial_segments=24
	Facility.mesh_node(cone,"ConeReflectiveBand",Vector3(0,0.43,0),stripe,Facility.WHITE)

func build_dribble_pad(layer:CanvasLayer)->void:
	var pad:=PanelContainer.new()
	pad.name="DribbleMovement" if mode=="dribble" else "SprintMovement"
	movement_pad=pad
	layer.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	pad.offset_left=16
	pad.offset_right=250
	pad.offset_top=-172
	pad.offset_bottom=-14
	if OS.get_name()=="Android":
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if screen.x>0 and safe.size.x>0:
			var inset:=maxf(16.0,float(safe.position.x)*get_viewport().get_visible_rect().size.x/float(screen.x)+12.0)
			pad.offset_left+=inset-16
			pad.offset_right+=inset-16
	pad.theme=UI.theme_for()
	pad.add_theme_stylebox_override("panel",UI.surface(8,Color("#1c2938ee")))
	var grid:=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",4)
	pad.add_child(grid)
	var dirs:=[Vector2(-1,-1),Vector2(0,-1),Vector2(1,-1),Vector2(-1,0),Vector2.ZERO,Vector2(1,0),Vector2(-1,1),Vector2(0,1),Vector2(1,1)]
	# Text glyphs are labels, not platform emoji. Every direction has a
	# dedicated button event and the real movement/physics path is shared.
	var captions:=["↖","↑","↗","←","•","→","↙","↓","↘"]
	for i in range(dirs.size()):
		var d:Vector2=dirs[i]
		var b:=Button.new()
		b.name="Move%d" % i
		b.text=captions[i]
		b.custom_minimum_size=Vector2(70,48)
		b.add_theme_font_size_override("font_size",25)
		b.disabled=d==Vector2.ZERO
		grid.add_child(b)
		dribble_pad_buttons[d]=b
		if not b.disabled:
			b.button_down.connect(func():move_buttons[d]=true)
			b.button_up.connect(func():move_buttons.erase(d))

func reset_dribble_station()->void:
	# Only reset at a new scored/failed attempt, never while a ball is live.
	ball.freeze=true
	ball.position=BALL_HOME
	ball.linear_velocity=Vector3.ZERO
	ball.angular_velocity=Vector3.ZERO
	ball.spin=0
	previous=BALL_HOME
	player.position=Vector3(0,0,0.7)
	player.velocity=Vector3.ZERO
	player.facing=Vector3.FORWARD
	player.rig.rotation.y=0.0
	player.anim_bridge.clear()
	move_buttons.clear()
	touch_move_ids.clear()
	skill_move.clear()
	skill_cooldown=0.0
	settle=0.0
	course_age=0.0
	skill_contacts=0
	station_contact=false
	dribble_carrier=true
	var target:Vector2=DRIBBLE_GATES[attempts]
	gate.position=Vector3(target.x,0,target.y)
	cone.position=Vector3(0,0,-1.35-0.08*attempts)
	Facility.passing_gate(gate,DRIBBLE_GATE_HALF,0.72,Facility.AMBER)
	pass_button.text="İstasyona başla"
	pass_button.disabled=false
	skill_button.disabled=true
	started=false
	update_score()
	update_dribble_label()
	training_facility.show_route(player.position,gate.position)
	show_training_state("HAZIR",UI.MINT)
	refresh_training_guides()

func start_dribble()->void:
	if finished:
		if not timed_out and not saved: persist_result()
		return
	if ready_delay>0.0 or started: return
	started=true
	action_started=true
	show_training_state("AKTİF",UI.MINT)
	ball.freeze=false
	ball.sleeping=false
	pass_button.disabled=true
	pass_button.text="İstasyon başladı"
	feedback.text="Turuncu engele değmeden topu sarı kapıdan geçir."
	skill_button.disabled=false

func update_dribble_label()->void:
	target_label.text="İstasyon %d / 6 • %s • %.0f sn" % [attempts+1,"Sol kapı" if gate.position.x<0 else "Sağ kapı",maxf(0,COURSE_LEG_SECONDS-course_age)]
	if is_instance_valid(dribble_hint):
		dribble_hint.text="%s • Gerçek çalım teması: %d" % ["Top kontrolde" if dribble_carrier else "Top boşta: yaklaş",skill_contacts]

func request_skill()->void:
	if not started or finished or ready_delay>0.0 or not skill_move.is_empty() or skill_cooldown>0.0:
		return
	if not dribble_carrier or player.stamina<0.16 or ball.position.y>DribbleSkill.MAX_HEIGHT or flat(ball.position-player.position).length()>DribbleSkill.MAX_REACH:
		feedback.text="Çalım için top ayağında ve enerjin yeterli olmalı."
		return
	var facing:=flat(player.facing).normalized()
	var direction:=course_direction().normalized()
	if direction.length()<0.12:
		direction=DribbleSkill.choose_neutral(facing,flat(cone.position-player.position))
	var pace:=flat(player.velocity).length()
	var strength:float=player.skill("dribble")
	player.begin_feint(direction)
	if player.anim_bridge.active!=AnimBridge.Action.FEINT: return
	var kind:String=player.anim_bridge.technique
	skill_move={"direction":direction,"facing":facing,"kind":kind,"elapsed":0.0,"contacted":false}
	skill_attempts+=1
	player.stamina=maxf(0.0,player.stamina-DribbleSkill.stamina_cost(kind,pace,strength)*player.stamina_clock_scale)
	skill_cooldown=DribbleSkill.recovery(strength,player.stamina)
	feedback.text={"body_feint":"Vücut çalımı","chop_cut":"Keskin dönüş","step_over":"Bisiklet çalımı","sole_roll":"Tabanla çekme"}.get(kind,"Çalım")

func advance_dribble_skill(delta:float)->void:
	if skill_move.is_empty(): return
	if not dribble_carrier or ball.freeze or player.anim_bridge.active!=AnimBridge.Action.FEINT:
		skill_move.clear()
		return
	skill_move.elapsed+=delta
	var t:float=skill_move.elapsed
	if skill_move.contacted:
		if t>=DribbleSkill.DURATION: skill_move.clear()
		return
	if t>DribbleSkill.CONTACT_CLOSE:
		skill_move.clear()
		feedback.text="Temas kaçtı; topa yaklaşarak tekrar dene."
		return
	if t<DribbleSkill.CONTACT_OPEN or ball.position.y>DribbleSkill.MAX_HEIGHT or flat(ball.position-player.position).length()>DribbleSkill.MAX_REACH:
		return
	if not GroundPass.boot_contact(player.position,player.facing,player.velocity,ball.position,ball.linear_velocity,delta): return
	var direction:Vector3=skill_move.direction
	var origin:=flat(ball.position)
	var obstacle:=flat(cone.position)
	var closest:=Geometry3D.get_closest_point_to_segment(obstacle,origin,origin+direction*1.05)
	var path_gap:=maxf(0.0,closest.distance_to(obstacle)-CONE_RADIUS)
	var ball_gap:=maxf(0.0,origin.distance_to(obstacle)-CONE_RADIUS)
	var incoming:=flat(ball.linear_velocity)
	var response:=DribbleSkill.response(skill_move.kind,direction,skill_move.facing,flat(player.velocity),incoming,player.skill("dribble"),player.stamina,path_gap,ball_gap)
	ball.apply_central_impulse((Vector3(response.velocity)-incoming)*ball.mass)
	player.anim_bridge.contact()
	skill_move.contacted=true
	settle=SETTLE_SECONDS
	skill_contacts+=1
	total_skill_contacts+=1
	if response.contested:
		dribble_carrier=false
		skill_move.clear()
		feedback.text="Engel yolunu kapattı; topu yeniden kontrol et."
	else:
		feedback.text="Gerçek top teması! Kapıya yönel."

func process_dribble(delta:float)->void:
	if ready_delay>0.0:
		ready_delay=maxf(0.0,ready_delay-delta)
		if ready_delay<=0.0: reset_attempt()
		return
	if not started: return
	course_age+=delta
	skill_cooldown=maxf(0.0,skill_cooldown-delta)
	settle=maxf(0.0,settle-delta)
	var direction:=course_direction()
	player.dribble_weight=move_toward(player.dribble_weight,1.0 if dribble_carrier else 0.0,delta*10.0)
	player.drive(direction,sprinting or Input.is_physical_key_pressed(KEY_SHIFT),delta)
	for i in range(player.get_slide_collision_count()):
		if player.get_slide_collision(i).get_collider()==cone: station_contact=true
	# Actual physical position/body contact, never proximity alone or a fake RNG.
	var gap:=flat(ball.position-player.position).length()
	if dribble_carrier and (gap>2.0 or ball.position.y>0.55):
		dribble_carrier=false
	if not dribble_carrier and settle<=0.0 and gap<=1.10 and ball.position.y<0.48 and flat(ball.linear_velocity-player.velocity).length()<19.0*player.skill("dribble") and GroundPass.boot_contact(player.position,player.facing,player.velocity,ball.position,ball.linear_velocity,delta):
		dribble_carrier=true
		player.begin_receive(flat(ball.linear_velocity),0.9)
	advance_dribble_skill(delta)
	if dribble_carrier:
		var pace:=flat(player.velocity).length()
		var heading:Vector3=flat(player.velocity).normalized() if pace>1.2 else player.facing
		var contact:=pow(absf(cos(player.phase*TAU)),4.0)
		var control:=lerpf(1.0,0.72+contact*1.18,smoothstep(1.5,5.0,pace))
		if gap>1.10: control=1.55
		control*=1.0-smoothstep(0.0,SETTLE_SECONDS,settle)
		if control>0.001:
			ball.guide(player.position+player.dribble_offset(heading,pace),flat(player.velocity),delta*control)
	skill_button.disabled=not dribble_carrier or skill_cooldown>0.0 or not skill_move.is_empty()
	var now:Vector3=ball.position
	if previous.z>gate.position.z and now.z<=gate.position.z:
		var cross_at:=previous.lerp(now,(previous.z-gate.position.z)/(previous.z-now.z))
		var on_gate:=absf(cross_at.x-gate.position.x)<=DRIBBLE_GATE_HALF-Football.RADIUS and cross_at.y<=0.45
		var valid:=on_gate and dribble_carrier and gap<=1.4 and skill_contacts>0 and not station_contact
		var reason:="Başarılı • çalım ve kontrollü kapı geçişi"
		if not valid:
			if station_contact: reason="Engele temas ettin; daha geniş dön."
			elif not on_gate: reason="Top kapının dışında; yönünü düzelt."
			elif skill_contacts==0: reason="Kapıdan önce gerçek ÇALIM teması gerekli."
			else: reason="Topa yakın kal; kontrolü kaybettin."
		record_attempt(valid,reason)
		return
	if course_age>=COURSE_LEG_SECONDS or absf(now.x)>8.5 or now.z< -8.0 or now.z>3.0 or now.y< -0.5 or absf(player.position.x)>9.0 or player.position.y< -0.5:
		record_attempt(false,"Hedef tamamlanamadı; topa yakın ilerle.")
		return
	previous=now
	update_dribble_label()

func move_at(point:Vector2)->Vector2:
	for d in dribble_pad_buttons:
		if dribble_pad_buttons[d].get_global_rect().has_point(point): return d
	return Vector2.ZERO

func _input(event:InputEvent)->void:
	# Real multi-touch: keep the movement finger independent of the
	# skill finger even on Android, where GUI mouse emulation is single-pointer.
	if mode not in ["sprint","dribble"]: return
	# Always consume release of an owned action finger, including after
	# the station ended. It must not become a second GUI mouse click.
	if event is InputEventScreenTouch and (not event.pressed or event.canceled) and action_touch_ids.erase(event.index):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenDrag and action_touch_ids.has(event.index):
		get_viewport().set_input_as_handled()
		return
	if not started or finished or ready_delay>0.0: return
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			if touch_move_ids.erase(event.index):
				move_buttons.clear()
				get_viewport().set_input_as_handled()
			return
		var d:=move_at(event.position)
		if d!=Vector2.ZERO:
			move_buttons.clear()
			touch_move_ids[event.index]=d
			get_viewport().set_input_as_handled()
		elif is_instance_valid(sprint_button) and not sprint_button.disabled and sprint_button.get_global_rect().has_point(event.position):
			action_touch_ids[event.index]=true
			toggle_sprint()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(skill_button) and not skill_button.disabled and skill_button.get_global_rect().has_point(event.position):
			action_touch_ids[event.index]=true
			request_skill()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and touch_move_ids.has(event.index):
		touch_move_ids[event.index]=move_at(event.position)
		get_viewport().set_input_as_handled()
