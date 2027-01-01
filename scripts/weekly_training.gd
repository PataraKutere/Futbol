extends Node3D
## Four physical weekly field sessions. Career tickets and score persistence
## retain the existing six-repetition, 60-second, +5 XP contract.
const UI=preload("res://scripts/edo_career_ui.gd")
const ScreenInsets=preload("res://scripts/screen_insets.gd")
var last_display_stamp:=""
var next_display_check:=0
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
const Analog=preload("res://scripts/weekly_analog.gd")
const SHOT_PLANE:=-14.0
const KEEPER_PLANE:=-12.85
const BALL_HOME:=Vector3(0,Football.RADIUS+0.02,0)
const CONE_RADIUS:=0.30
const LEG_LIMIT:=9.0
const SPRINT_MIN_SPEED:=5.6
const CUT_GATE_Z:=-4.0
const EXIT_GATE_Z:=-7.7
const EXIT_HALF:=1.12
const SLALOM_HALF:=1.02
const SETTLE_SECONDS:=0.18
const PASS_REACH:=0.70
const PASS_DEPTHS:=[-7.0,-8.0,-7.5,-8.5,-7.0,-9.0]
const PASS_RUN_SPEED:=1.9
const SHOT_MAX_CHARGE_TIME:=0.78

var ticket:Dictionary={}
var player:CharacterBody3D
var receiver:CharacterBody3D
var keeper:CharacterBody3D
var ball:RigidBody3D
var gate:Node3D
var setup_geometry:Node3D
var cone:StaticBody3D
var cones:Array[StaticBody3D]=[]
var training_facility:Node3D
var camera:Camera3D
var pass_button:Button
var quit_button:Button
var sprint_button:Button
var skill_button:Button
var movement_pad:Control
var analog:Control
var training_panel:PanelContainer
var score:Label
var feedback:Label
var target_label:Label
var state_label:Label
var timer_label:Label
var timer_bar:ProgressBar
var power_bar:ProgressBar
var route_label:Label
var target_pointer:Label
var trajectory_guide:Line2D
var trajectory_endpoint:Line2D
var attempt_segments:Array[ColorRect]=[]
var attempt_badges:Array[Label]=[]
var mode:="pass"
var practice:=false
var attempts:=0
var hits:=0
var finished:=false
var saved:=false
var returning:=false
var timed_out:=false
var started:=false
var flying:=false
var charging:=false
var charge_age:=0.0
var charge_canceled:=false
var charge:=0.35
var elapsed:=0.0
var course_age:=0.0
var age:=0.0
var ready_delay:=0.0
var previous:=BALL_HOME
var previous_actor:=Vector3.ZERO
var aim_world:=Vector3.ZERO
var preview_crossing:=Vector3.INF
var flight_crossing:=Vector3.INF
var pass_contact_error:=INF
var pass_run_direction:=1.0
var keeper_direction:=1.0
var sprinting:=false
var movement_id:=-1
var aim_id:=-1
var charge_id:=-1
var action_touch_ids:Dictionary={}
var movement_vector:=Vector2.ZERO
var mouse_aim:=false
var mouse_movement:=false
var route_stage:=0
var turn_speed_low:=INF
var first_gate_speed:=0.0
var station_contact:=false
var dribble_carrier:=false
var skill_move:Dictionary={}
var skill_cooldown:=0.0
var settle:=0.0
var skill_contacts:=0
var total_skill_contacts:=0
var skill_attempts:=0
var passed_gates:=0
var total_passed_gates:=0
var total_received:=0
var total_saves:=0
var total_cuts:=0
var last_station_detail:Dictionary={}

func _ready()->void:
	ticket=Career.weekly_drill_ticket.duplicate(true)
	if ticket.is_empty():
		SceneLoading.open.call_deferred(get_tree(),"res://career.tscn")
		set_physics_process(false)
		return
	mode=str(ticket.get("mode","pass"))
	practice=bool(ticket.get("practice",false))
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	world.environment=env
	add_child(world)
	var light:=DirectionalLight3D.new()
	add_child(light)
	Facility.style_environment(env,light)
	var pitch:=StaticBody3D.new()
	pitch.collision_layer=1
	pitch.collision_mask=0
	add_child(pitch)
	pitch.position=Vector3(0,-0.1,-7.5)
	var floor_shape:=BoxShape3D.new()
	floor_shape.size=Vector3(22,0.2,23)
	var floor_collision:=CollisionShape3D.new()
	floor_collision.shape=floor_shape
	pitch.add_child(floor_collision)
	training_facility=Facility.create(SHOT_PLANE)
	add_child(training_facility)
	training_facility.mode(mode)
	camera=Camera3D.new()
	camera.name="TrainingCamera"
	add_child(camera)
	camera.current=true
	match mode:
		"pass":
			camera.position=Vector3(2.1,8.3,7.3)
			camera.look_at(Vector3(2.1,0.4,-4.8))
			camera.fov=56
		"shot":
			camera.position=Vector3(2.5,9.0,7.3)
			camera.look_at(Vector3(2.5,0.5,-7.0))
			camera.fov=55
		"sprint":
			camera.position=Vector3(1.8,9.2,8.2)
			camera.look_at(Vector3(1.8,0.35,-3.9))
			camera.fov=54
		_:
			camera.position=Vector3(1.6,9.4,8.0)
			camera.look_at(Vector3(1.6,0.4,-3.9))
			camera.fov=53
	player=make_player(false,0,Vector3(0,0,0.7))
	gate=Node3D.new()
	gate.name="TrainingActiveGate"
	add_child(gate)
	setup_geometry=Node3D.new()
	setup_geometry.name="WeeklyFieldLayout"
	add_child(setup_geometry)
	if mode!="sprint":
		ball=Football.new()
		add_child(ball)
	if mode=="pass": receiver=make_player(false,1,Vector3(0,0,-7.0))
	if mode=="shot": keeper=make_player(true,1,Vector3(0,0,KEEPER_PLANE))
	if mode=="dribble":
		for i in range(2): cones.append(make_cone())
		cone=cones[0]
		ball.contact_monitor=true
		ball.max_contacts_reported=6
		ball.body_entered.connect(func(body:Node):
			if body in cones and started and not finished and ready_delay<=0.0: station_contact=true)
	build_ui()
	reset_attempt()

func make_player(gk:bool,side:int,at:Vector3)->CharacterBody3D:
	var actor=Player.new()
	var identity:=Career.effective_profile(Profile.current) if side==0 else {}
	actor.setup(side,at,gk,int(identity.get("number",1 if gk else 8)),identity,Color(Career.club(Career.current.club).get("color","#277bad")) if side==0 else Color("#e9b74d"))
	add_child(actor)
	Facility.contact_shadow(actor,Vector2(0.40,0.28))
	return actor

func build_ui()->void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	trajectory_guide=Line2D.new()
	trajectory_guide.name="EstimatedBallPath"
	trajectory_guide.width=2.5
	trajectory_guide.default_color=Color("#e6f2b9d9")
	layer.add_child(trajectory_guide)
	trajectory_endpoint=Line2D.new()
	trajectory_endpoint.name="AimTargetCursor"
	trajectory_endpoint.width=2
	trajectory_endpoint.default_color=Color("#e6f2b9")
	layer.add_child(trajectory_endpoint)
	target_pointer=Label.new()
	target_pointer.name="ActualTargetPointer"
	target_pointer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	target_pointer.add_theme_color_override("font_color",Facility.AMBER)
	target_pointer.add_theme_color_override("font_outline_color",Color("#152a20"))
	target_pointer.add_theme_constant_override("outline_size",5)
	target_pointer.add_theme_font_size_override("font_size",17)
	layer.add_child(target_pointer)
	training_panel=PanelContainer.new()
	training_panel.name="TrainingHUD"
	training_panel.theme=UI.theme_for()
	training_panel.add_theme_stylebox_override("panel",UI.surface(12,Color("#132433f5"),Color("#4a6d78")))
	layer.add_child(training_panel)
	training_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	var shell:=VBoxContainer.new()
	shell.add_theme_constant_override("separation",6)
	training_panel.add_child(shell)
	var header:=HBoxContainer.new()
	shell.add_child(header)
	var brand:=title(header,"EDO / SAHA ANTRENMANI",12)
	brand.modulate=UI.MINT
	brand.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	state_label=UI.badge(header,"HAZIR",UI.MINT)
	title(shell,{"pass":"KOŞUYA PAS","shot":"KALECİYİ GEÇ","sprint":"HIZLAN & KES","dribble":"KONİ SLALOMU"}[mode],23)
	timer_label=title(shell,"60 sn",16)
	timer_bar=ProgressBar.new()
	timer_bar.show_percentage=false
	timer_bar.min_value=0
	timer_bar.max_value=60
	timer_bar.value=60
	timer_bar.custom_minimum_size.y=6
	shell.add_child(timer_bar)
	var badges:=HBoxContainer.new()
	shell.add_child(badges)
	for i in range(Career.WEEKLY_DRILL_ATTEMPTS):
		var segment:=ColorRect.new()
		segment.color=Color("#344b58")
		segment.custom_minimum_size.y=21
		segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		segment.mouse_filter=Control.MOUSE_FILTER_IGNORE
		badges.add_child(segment)
		var number:=Label.new()
		number.text=str(i+1)
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		number.mouse_filter=Control.MOUSE_FILTER_IGNORE
		segment.add_child(number)
		number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		attempt_segments.append(segment)
		attempt_badges.append(number)
	score=title(shell,"",17)
	target_label=title(shell,"",17)
	route_label=title(shell,{"pass":"Sarı arkadaşının önüne dokun. PAS basılı: güç. Uzağa sürükle: iptal.","shot":"Kalede boşluğu seç. ŞUT basılı: güç. Uzağa sürükle: iptal.","sprint":"Sol analogla hızlan. İlk kapıda depar, sonra keskin dönüş ve ikinci kapı.","dribble":"Analogla topu taşı. İki dar kapıdan sırayla geç, ilk veya ikinci dönüşte ÇALIM yap."}[mode],15)
	feedback=title(shell,"",15)
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	shell.add_child(spacer)
	if mode in ["pass","shot"]:
		power_bar=ProgressBar.new()
		power_bar.show_percentage=false
		power_bar.min_value=0
		power_bar.max_value=1
		power_bar.custom_minimum_size.y=13
		shell.add_child(power_bar)
		pass_button=button(shell,"BASILI TUT • "+("PAS" if mode=="pass" else "ŞUT"),"PassButton",func():pass)
		pass_button.button_down.connect(start_charge)
		pass_button.button_up.connect(release_charge)
	else:
		movement_pad=PanelContainer.new()
		movement_pad.name="WeeklyAnalog"
		movement_pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
		movement_pad.add_theme_stylebox_override("panel",UI.surface(0,Color.TRANSPARENT,Color.TRANSPARENT))
		layer.add_child(movement_pad)
		movement_pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		analog=Analog.new()
		analog.custom_minimum_size=Vector2(156,156)
		movement_pad.add_child(analog)
		if mode=="dribble":
			skill_button=button(shell,"ÇALIM","SkillButton",request_skill)
			skill_button.disabled=true
		sprint_button=button(shell,"DEPAR: KAPALI","SprintToggle",toggle_sprint)
		pass_button=button(shell,"PARKURA BAŞLA","PassButton",start_course)
	quit_button=button(shell,"Kariyere dön","QuitButton",leave)
	layout_training_hud()
	get_viewport().size_changed.connect(layout_training_hud)
	last_display_stamp=ScreenInsets.display_stamp()

func layout_training_hud()->void:
	var extent:=get_viewport().get_visible_rect().size
	var inset:=ScreenInsets.live_padding(extent,Vector4(16,18,16,18),Vector4(12,8,12,8))
	var width:=clampf(extent.x*0.255,292,330)
	training_panel.offset_left=-width-inset.z
	training_panel.offset_right=-inset.z
	training_panel.offset_top=inset.y
	training_panel.offset_bottom=-inset.w
	if is_instance_valid(movement_pad):
		movement_pad.offset_left=inset.x
		movement_pad.offset_right=inset.x+178
		movement_pad.offset_top=-inset.w-178
		movement_pad.offset_bottom=-inset.w
	refresh_guide.call_deferred()

func title(parent:Control,content:String,font:int)->Label:
	var l:=Label.new()
	l.text=content
	l.add_theme_font_size_override("font_size",font)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func button(parent:Control,caption:String,id:String,callback:Callable)->Button:
	var b:=Button.new()
	b.name=id
	b.text=caption
	UI.decorate_button(b,id in ["PassButton","SkillButton"],44)
	b.add_theme_font_size_override("font_size",17)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func clear_layout()->void:
	for node in setup_geometry.get_children():
		setup_geometry.remove_child(node)
		node.queue_free()
	for node in gate.get_children():
		gate.remove_child(node)
		node.queue_free()

func stripe(a:Vector3,b:Vector3,width:float,color:Color)->void:
	var travel:=b-a
	var mark:=Facility.box(setup_geometry,"CourseStripe",(a+b)*0.5+Vector3.UP*0.018,Vector3(width,0.008,travel.length()),color,true)
	mark.rotation.y=atan2(travel.x,travel.z)

func reset_actor(actor:CharacterBody3D,position_value:Vector3,facing_value:Vector3)->void:
	actor.position=position_value
	actor.velocity=Vector3.ZERO
	actor.facing=facing_value
	actor.rig.rotation.y=atan2(-facing_value.x,-facing_value.z)
	actor.clear_directional_turn()
	actor.anim_bridge.clear()
	actor.stamina=maxf(actor.stamina,0.60)
	actor.dribble_weight=0.0

func reset_attempt()->void:
	clear_layout()
	gate.show()
	release_all_inputs()
	age=0
	course_age=0
	ready_delay=0
	flying=false
	started=false
	charging=false
	charge=0.35
	route_stage=0
	turn_speed_low=INF
	first_gate_speed=0
	station_contact=false
	passed_gates=0
	skill_contacts=0
	skill_move.clear()
	settle=0
	skill_cooldown=0
	flight_crossing=Vector3.INF
	pass_contact_error=INF
	previous=BALL_HOME
	reset_actor(player,Vector3(0,0,1.0 if mode=="sprint" else 0.7),Vector3.FORWARD)
	previous_actor=player.position
	if ball!=null:
		ball.freeze=true
		ball.position=BALL_HOME
		ball.linear_velocity=Vector3.ZERO
		ball.angular_velocity=Vector3.ZERO
		ball.spin=0
	match mode:
		"pass":
			pass_run_direction=1.0 if attempts%2==0 else -1.0
			var depth:float=PASS_DEPTHS[attempts]
			reset_actor(receiver,Vector3(-pass_run_direction*2.2,0,depth),Vector3.RIGHT*pass_run_direction)
			gate.position=receiver.position
			Facility.ring(gate,"ReceiverCircle",0.56,0.08,Facility.AMBER)
			stripe(Vector3(-4.2,0,depth),Vector3(4.2,0,depth),0.065,Facility.MINT)
			for x in [-4.2,4.2]:
				Facility.pole(setup_geometry,"RunEnd",Vector3(x,0.35,depth),0.70,0.045,Facility.MINT,true)
			aim_world=Vector3(0,0,depth)
			started=true
			pass_button.text="BASILI TUT • PAS"
		"shot":
			keeper_direction=1.0 if attempts%2==0 else -1.0
			reset_actor(keeper,Vector3(-keeper_direction*1.6,0,KEEPER_PLANE),Vector3.BACK)
			gate.position=Vector3(0,0,SHOT_PLANE)
			for x in [-2.65,2.65]:
				var finish_zone:=Node3D.new()
				setup_geometry.add_child(finish_zone)
				finish_zone.position=Vector3(x,0.52,SHOT_PLANE)
				Facility.goal_target(finish_zone,0.64,0.40,Facility.MINT)
			aim_world=Vector3(0,1.05,SHOT_PLANE)
			started=true
			pass_button.text="BASILI TUT • ŞUT"
		"sprint":
			gate.position=Vector3(0,0,CUT_GATE_Z)
			Facility.passing_gate(gate,1.0,0.9,Facility.AMBER,true)
			var finish:=exit_point()
			var exit_node:=Node3D.new()
			setup_geometry.add_child(exit_node)
			exit_node.position=finish
			Facility.passing_gate(exit_node,EXIT_HALF,0.9,Facility.MINT,true)
			stripe(Vector3(-1.1,0,1),Vector3(-1.1,0,CUT_GATE_Z),0.06,Facility.AMBER)
			stripe(Vector3(1.1,0,1),Vector3(1.1,0,CUT_GATE_Z),0.06,Facility.AMBER)
			stripe(gate.position,finish,0.11,Facility.MINT)
			pass_button.text="PARKURA BAŞLA"
		"dribble":
			var first:=slalom_point(0)
			var second:=slalom_point(1)
			gate.position=first
			Facility.passing_gate(gate,SLALOM_HALF,0.76,Facility.AMBER)
			var next_gate:=Node3D.new()
			setup_geometry.add_child(next_gate)
			next_gate.position=second
			Facility.passing_gate(next_gate,SLALOM_HALF,0.76,Facility.MINT)
			cones[0].position=Vector3(0,0,-1.5)
			cones[1].position=Vector3(-first.x*0.50,0,-4.55)
			cone=cones[0]
			stripe(Vector3(0,0,0.6),first,0.055,Facility.AMBER)
			stripe(first,second,0.055,Facility.MINT)
			dribble_carrier=true
			skill_button.disabled=true
			pass_button.text="PARKURA BAŞLA"
	pass_button.disabled=false
	if is_instance_valid(sprint_button): sprint_button.disabled=false
	show_state("HAZIR",UI.MINT)
	if mode in ["pass","shot"]:
		var d:=direction()
		player.position=-d*0.70
		player.facing=d
		player.rig.rotation.y=atan2(-d.x,-d.z)
	update_score()
	update_labels()
	refresh_guide()

func exit_point()->Vector3:
	return Vector3(-3.1 if attempts%2==0 else 3.1,0,EXIT_GATE_Z)

func slalom_point(stage:int)->Vector3:
	var side:=-1.0 if attempts%2==0 else 1.0
	return Vector3(side*2.0,0,-3.2) if stage==0 else Vector3(-side*2.2,0,-6.8)

func show_state(text:String,color:Color)->void:
	state_label.text=text
	state_label.add_theme_color_override("font_color",color)

func update_score()->void:
	score.text="%d / 6 başarılı • %d hak\n%s" % [hits,6-attempts,"Serbest • XP yok" if practice else "Tamamla: +%d XP"%(hits*Career.WEEKLY_DRILL_XP_PER_HIT if Career.current.level<99 else 0)]

func update_labels()->void:
	match mode:
		"pass": target_label.text="Koşan oyuncu • %d / 6"%(attempts+1)
		"shot": target_label.text="Kaleci hareketli • %d / 6"%(attempts+1)
		"sprint": target_label.text=("%d / 6 • HIZLAN  %.1f m/sn"%[attempts+1,flat(player.velocity).length()]) if route_stage==0 else ("%d / 6 • %s KES • %.1f sn"%[attempts+1,"SOLA" if exit_point().x<0 else "SAĞA",maxf(0,LEG_LIMIT-course_age)])
		"dribble": target_label.text="%d / 6 • KAPI %d / 2 • %.0f sn"%[attempts+1,route_stage+1,maxf(0,LEG_LIMIT-course_age)]
	if not started and mode in ["sprint","dribble"]: feedback.text="Başlat, ardından analogla ilerle."
	elif mode=="dribble" and not finished: feedback.text="%s • çalım teması %d"%["Top kontrolünde" if dribble_carrier else "Topa yaklaş",skill_contacts]

func flat(v:Vector3)->Vector3: return Vector3(v.x,0,v.z)

func course_direction()->Vector3:
	var v:=movement_vector
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A): v.x-=1
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D): v.x+=1
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W): v.y-=1
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S): v.y+=1
	return Vector3(v.x,0,v.y).limit_length(1.0)

func toggle_sprint()->void:
	if finished or ready_delay>0: return
	sprinting=not sprinting
	sprint_button.text="DEPAR: AÇIK" if sprinting else "DEPAR: KAPALI"

func start_course()->void:
	if finished:
		if not saved and not timed_out: persist_result()
		return
	if started or ready_delay>0: return
	started=true
	show_state("AKTİF",UI.MINT)
	pass_button.disabled=true
	pass_button.text="DEVAM EDİYOR"
	if mode=="dribble":
		ball.freeze=false
		ball.sleeping=false
		skill_button.disabled=false
	feedback.text="İlk kapıdan geç; sonra yön değiştir."

func start_charge()->void:
	if finished or ready_delay>0 or flying or charging: return
	charging=true
	charge_canceled=false
	charge_age=0
	charge=0.25
	power_bar.value=charge
	show_state("GÜÇ",UI.MINT)

func release_charge()->void:
	if not charging: return
	charging=false
	if charge_canceled:
		charge_canceled=false
		power_bar.value=0.0
		show_state("HAZIR",UI.MINT)
		feedback.text="Vuruş iptal edildi."
		return
	if finished or ready_delay>0 or flying: return
	shoot()

func direction()->Vector3:
	return flat(aim_world-BALL_HOME).normalized()

func launch_velocity()->Vector3:
	var d:=direction()
	var speed:=lerpf(6.0,20.0,charge)*clampf(player.skill("pass"),0.75,1.15)
	var lift:=Tuning.PASS_GROUND_LOFT
	if mode=="shot":
		speed=Tuning.shot_speed(charge,player.skill("shot"))
		var travel:=flat(aim_world-BALL_HOME).length()
		var flight:=Delivery.air_seconds(travel,speed)
		lift=clampf(Delivery.loft_for_height(aim_world.y-BALL_HOME.y,flight),0.5,8.7) if is_finite(flight) else 8.7
	return d*speed+Vector3.UP*lift

func set_aim_from_screen(point:Vector2)->void:
	if flying or finished or ready_delay>0 or mode not in ["pass","shot"]: return
	var origin:=camera.project_ray_origin(point)
	var ray:=camera.project_ray_normal(point)
	var plane:=Plane(Vector3.UP,0.0) if mode=="pass" else Plane(Vector3(0,0,1),SHOT_PLANE)
	var result=plane.intersects_ray(origin,ray)
	if result==null: return
	var at:Vector3=result
	if mode=="pass":
		aim_world=Vector3(clampf(at.x,-7.0,7.0),0,clampf(at.z,-12.0,-2.2))
	else:
		aim_world=Vector3(clampf(at.x,-5.8,5.8),clampf(at.y,0.12,3.6),SHOT_PLANE)
	var d:=direction()
	player.position=-d*0.70
	player.facing=d
	player.rig.rotation.y=atan2(-d.x,-d.z)
	refresh_guide()

func refresh_guide()->void:
	if not is_instance_valid(target_pointer) or not is_instance_valid(gate): return
	var open:=not finished and ready_delay<=0
	target_pointer.visible=open
	var at:=gate.position
	if mode=="pass" and is_instance_valid(receiver): at=receiver.position+Vector3.UP*1.9
	elif mode=="shot" and is_instance_valid(keeper): at=keeper.position+Vector3.UP*1.95
	else: at+=Vector3.UP*1.0
	target_pointer.text={"pass":"KOŞU","shot":"KALECİ","sprint":"HIZLAN" if route_stage==0 else "ÇIKIŞ","dribble":"KAPI %d"%(route_stage+1)}[mode]
	target_pointer.position=camera.unproject_position(at)-Vector2(target_pointer.get_minimum_size().x*0.5,23)
	var preview:=open and not flying and mode in ["pass","shot"]
	trajectory_guide.visible=preview
	trajectory_endpoint.visible=preview
	if not preview: return
	var start:=camera.unproject_position(BALL_HOME)
	var end:=camera.unproject_position(aim_world+Vector3.UP*0.10 if mode=="pass" else aim_world)
	trajectory_guide.points=PackedVector2Array([start,end])
	var points:=PackedVector2Array()
	for i in range(33):
		var angle:=TAU*float(i)/32
		points.append(end+Vector2(cos(angle),sin(angle))*8)
	trajectory_endpoint.points=points

func shoot()->void:
	if flying or finished or ready_delay>0 or mode not in ["pass","shot"]: return
	var launch:=launch_velocity()
	if flat(launch).length()<0.1: return
	ball.freeze=false
	ball.sleeping=false
	ball.strike(direction(),flat(launch).length(),launch.y,0.0,mode=="pass")
	player.begin_kick(charge,0.70,"shot" if mode=="shot" else "pass","",false,ball.position,launch)
	flying=true
	age=0
	pass_button.disabled=true
	show_state("TOP OYUNDA",UI.MINT)
	feedback.text="Top hareket halinde."
	refresh_guide()

func move_opponent(delta:float)->void:
	if mode=="pass":
		if absf(receiver.position.x)>=3.9 and signf(receiver.position.x)==pass_run_direction: pass_run_direction=-pass_run_direction
		receiver.drive(Vector3.RIGHT*pass_run_direction*PASS_RUN_SPEED/(5.0*receiver.skill("speed")),false,delta)
		gate.position=receiver.position
	elif mode=="shot":
		if absf(keeper.position.x)>=2.35 and signf(keeper.position.x)==keeper_direction: keeper_direction=-keeper_direction
		keeper.drive(Vector3.RIGHT*keeper_direction*1.65/(5.0*keeper.skill("speed")),false,delta)
		keeper.rig.rotation.y=PI
		keeper.facing=Vector3.BACK
	refresh_guide()

func plane_cross(a:Vector3,b:Vector3,z:float)->Vector3:
	if a.z>z and b.z<=z:
		return a.lerp(b,(a.z-z)/(a.z-b.z))
	return Vector3.INF

func process_delivery(delta:float)->void:
	move_opponent(delta)
	player.animate(delta,0.0)
	if charging:
		charge_age=minf(SHOT_MAX_CHARGE_TIME,charge_age+delta)
		charge=lerpf(0.25,1.0,charge_age/SHOT_MAX_CHARGE_TIME)
		power_bar.value=charge if not charge_canceled else 0.0
	if not flying: return
	age+=delta
	var now:Vector3=ball.position
	if mode=="pass":
		var receiver_at:=receiver.position
		var foot:=Geometry3D.get_closest_point_to_segment(receiver_at+Vector3.UP*Football.RADIUS,previous,now)
		var error:=flat(foot-receiver_at).length()
		var relative:=flat(ball.linear_velocity-receiver.velocity).length()
		if error<=PASS_REACH and foot.y<=0.45 and relative<=22.0*receiver.skill("dribble"):
			pass_contact_error=error
			total_received+=1
			receiver.begin_receive(ball.linear_velocity,0.8)
			ball.apply_central_impulse((flat(receiver.velocity)*0.6-flat(ball.linear_velocity))*ball.mass)
			record_attempt(true,"İsabet! Koşan oyuncu topu kontrol etti.")
			return
		if now.z<receiver.position.z-1.5:
			record_attempt(false,"Pas koşunun gerisinde veya uzağında kaldı.")
			return
	else:
		var keeper_cross:=plane_cross(previous,now,KEEPER_PLANE)
		if keeper_cross.is_finite() and absf(keeper_cross.x-keeper.position.x)<0.67 and keeper_cross.y<2.05:
			total_saves+=1
			keeper.begin_save(signf(keeper_cross.x-keeper.position.x),ball.linear_velocity.length(),keeper_cross.x,false,true,"parry_side",keeper_cross)
			ball.deflect(Vector3(signf(keeper_cross.x-keeper.position.x)*2.0,0.85,3.0))
			record_attempt(false,"Kaleci topu kapattı. Boş köşeyi seç.")
			return
		var cross_at:=plane_cross(previous,now,SHOT_PLANE)
		if cross_at.is_finite():
			flight_crossing=cross_at
			var goal:=absf(cross_at.x)<=3.66-Football.RADIUS and cross_at.y>=Football.RADIUS-0.02 and cross_at.y<=2.44-Football.RADIUS
			record_attempt(goal,"GOL! Kalecinin dışındaki boşluğu buldun." if goal else "Vuruş kale çerçevesinin dışında kaldı.")
			return
	if age>=5.0 or absf(now.x)>10 or now.z< -17.5 or now.y< -0.5 or (age>0.35 and ball.linear_velocity.length()<0.15):
		record_attempt(false,"Top hedefe ulaşmadı. Yön ve gücü kontrol et.")
		return
	previous=now

func process_course(delta:float)->void:
	if not started: return
	course_age+=delta
	var run:=sprinting or Input.is_physical_key_pressed(KEY_SHIFT)
	var before:=player.position
	player.drive(course_direction(),run,delta)
	var speed:=flat(player.velocity).length()
	if route_stage==0:
		var p:=plane_cross(before,player.position,CUT_GATE_Z)
		if p.is_finite():
			first_gate_speed=speed
			if absf(p.x)>1.0 or not run or speed<SPRINT_MIN_SPEED*player.skill("speed"):
				record_attempt(false,"İlk kapıdan yeterli deparla geçemedin.")
				return
			route_stage=1
			gate.hide()
			gate.position=exit_point()
			feedback.text="Hızını kes, %s çıkış kapısına dön."%("sol" if gate.position.x<0 else "sağ")
	else:
		turn_speed_low=minf(turn_speed_low,speed)
		var p:=plane_cross(before,player.position,EXIT_GATE_Z)
		if p.is_finite():
			var cut:bool=turn_speed_low<=5.1*player.skill("speed") and absf(p.x-exit_point().x)<=EXIT_HALF and flat(player.velocity).normalized().dot(flat(exit_point()-Vector3(0,0,CUT_GATE_Z)).normalized())>0.35
			if cut: total_cuts+=1
			record_attempt(cut,"Başarılı hızlanma + yön değişimi." if cut else "Dönüşü kaçırdın; deparı bırakıp çıkışa yönel.")
			return
	if course_age>=LEG_LIMIT or absf(player.position.x)>8.8 or player.position.z>3.0 or player.position.z< -10.0:
		record_attempt(false,"Parkur süresi doldu veya şerit dışına çıktın.")
		return
	update_labels()
	refresh_guide()

func _process(_dt:float)->void:
	if OS.get_name()!="Android" or Time.get_ticks_msec()<next_display_check: return
	next_display_check=Time.get_ticks_msec()+250
	var stamp:=ScreenInsets.display_stamp()
	if stamp!=last_display_stamp and is_instance_valid(training_panel):
		last_display_stamp=stamp
		release_all_inputs()
		charging=false
		layout_training_hud()

func _physics_process(delta:float)->void:
	if player==null or returning or finished or get_tree().get_first_node_in_group("scene_loading_overlay")!=null: return
	elapsed=minf(Career.WEEKLY_DRILL_MAX_SECONDS,elapsed+delta)
	timer_label.text="%d sn • %s"%[ceili(Career.WEEKLY_DRILL_MAX_SECONDS-elapsed),"Serbest" if practice else "Haftalık XP"]
	timer_bar.value=Career.WEEKLY_DRILL_MAX_SECONDS-elapsed
	if elapsed>=Career.WEEKLY_DRILL_MAX_SECONDS:
		finish_timeout("Süre doldu. Tamamlanmayan çalışma XP vermez.")
		return
	if ready_delay>0:
		player.animate(delta,0.0)
		if receiver!=null: receiver.animate(delta,0.0)
		if keeper!=null: keeper.animate(delta,0.0)
		ready_delay=maxf(0,ready_delay-delta)
		if ready_delay<=0: reset_attempt()
		return
	match mode:
		"pass","shot": process_delivery(delta)
		"sprint": process_course(delta)
		"dribble": process_dribble(delta)

func record_attempt(success:bool,reason:String)->void:
	if finished or ready_delay>0: return
	flying=false
	started=false
	charging=false
	last_station_detail={"success":success,"reason":reason,"first_speed":first_gate_speed,"cut_speed":turn_speed_low,"gates":passed_gates,"skill_contacts":skill_contacts,"cone_contact":station_contact,"contact_error":pass_contact_error,"plane":flight_crossing}
	attempt_segments[attempts].color=Color("#196642") if success else Color("#853a45")
	attempt_badges[attempts].text="%d %s"%[attempts+1,"✓" if success else "×"]
	attempts+=1
	hits+=1 if success else 0
	feedback.text=reason
	update_score()
	release_all_inputs()
	pass_button.disabled=true
	if skill_button!=null: skill_button.disabled=true
	if sprint_button!=null: sprint_button.disabled=true
	# Keep actual parry, goal or trap motion alive during the brief
	# result window. Movement trials stop immediately; the next trial
	# resets the ball only after the result window.
	if ball!=null and (mode=="dribble" or attempts>=Career.WEEKLY_DRILL_ATTEMPTS): ball.freeze=true
	if attempts>=Career.WEEKLY_DRILL_ATTEMPTS:
		finished=true
		persist_result()
	else:
		ready_delay=0.65
		show_state("SONUÇ",UI.AMBER)
	refresh_guide()

func release_all_inputs()->void:
	for held in [movement_id,aim_id,charge_id]:
		if held>=0: action_touch_ids[held]=true
	movement_id=-1
	aim_id=-1
	charge_id=-1
	mouse_movement=false
	mouse_aim=false
	movement_vector=Vector2.ZERO
	sprinting=false
	if analog!=null: analog.show_vector(Vector2.ZERO)
	if sprint_button!=null: sprint_button.text="DEPAR: KAPALI"

func finish_timeout(reason:String)->void:
	timed_out=true
	finished=true
	charging=false
	flying=false
	release_all_inputs()
	if ball!=null: ball.freeze=true
	if sprint_button!=null: sprint_button.disabled=true
	if skill_button!=null: skill_button.disabled=true
	pass_button.disabled=true
	show_state("SÜRE DOLDU",UI.AMBER)
	feedback.text=reason
	Career.cancel_weekly_drill(ticket)
	refresh_guide()

func persist_result()->void:
	if saved: return
	saved=Career.complete_weekly_drill(ticket,hits,attempts)
	if saved:
		show_state("TAMAMLANDI",UI.MINT)
		feedback.text="%d/6 başarılı • %s"%[hits,"+0 XP (serbest)" if practice else "+%d XP"%Career.current.weekly_training_last.xp]
		pass_button.text="TAMAMLANDI"
		pass_button.disabled=true
	else:
		feedback.text="Kayıt tamamlanamadı. Tekrar kaydet veya çık."
		pass_button.text="Tekrar kaydet"
		pass_button.disabled=false
		if mode in ["pass","shot"]: pass_button.pressed.connect(persist_result,CONNECT_ONE_SHOT)

func leave()->void:
	if returning: return
	if SceneLoading.open(get_tree(),"res://career.tscn")==OK:
		returning=true
		if not saved: Career.cancel_weekly_drill(ticket)

func _exit_tree()->void:
	if not saved: Career.cancel_weekly_drill(ticket)

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all_inputs()
		action_touch_ids.clear()
		charging=false
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(quit_button): leave()

func make_cone()->StaticBody3D:
	var body:=StaticBody3D.new()
	body.name="CourseCone"
	body.collision_layer=1
	body.collision_mask=0
	add_child(body)
	var col:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=CONE_RADIUS
	shape.height=0.65
	col.shape=shape
	col.position.y=0.325
	body.add_child(col)
	var mesh:=CylinderMesh.new()
	mesh.top_radius=0.075
	mesh.bottom_radius=CONE_RADIUS
	mesh.height=0.65
	mesh.radial_segments=16
	Facility.mesh_node(body,"Cone",Vector3(0,0.325,0),mesh,Color("#f77f32"))
	Facility.box(body,"ConeBase",Vector3(0,0.025,0),Vector3(0.45,0.05,0.45),Facility.DARK)
	return body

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
	if not started: return
	course_age+=delta
	skill_cooldown=maxf(0.0,skill_cooldown-delta)
	settle=maxf(0.0,settle-delta)
	player.dribble_weight=move_toward(player.dribble_weight,1.0 if dribble_carrier else 0.0,delta*10)
	player.drive(course_direction(),sprinting or Input.is_physical_key_pressed(KEY_SHIFT),delta)
	for i in range(player.get_slide_collision_count()):
		if player.get_slide_collision(i).get_collider() in cones: station_contact=true
	var gap:=flat(ball.position-player.position).length()
	if dribble_carrier and (gap>2.0 or ball.position.y>0.55): dribble_carrier=false
	if not dribble_carrier and settle<=0 and gap<=1.10 and ball.position.y<0.48 and flat(ball.linear_velocity-player.velocity).length()<19.0*player.skill("dribble") and GroundPass.boot_contact(player.position,player.facing,player.velocity,ball.position,ball.linear_velocity,delta):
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
	skill_button.disabled=not dribble_carrier or skill_cooldown>0 or not skill_move.is_empty()
	var now:Vector3=ball.position
	var cross_at:=plane_cross(previous,now,slalom_point(route_stage).z)
	if cross_at.is_finite():
		var on_gate:=absf(cross_at.x-slalom_point(route_stage).x)<=SLALOM_HALF-Football.RADIUS and cross_at.y<=0.45
		if not on_gate or not dribble_carrier or gap>1.4 or station_contact:
			record_attempt(false,"Koniye değdin." if station_contact else "Dar kapıdan kontrollü geçemedin.")
			return
		passed_gates+=1
		total_passed_gates+=1
		if route_stage==0:
			route_stage=1
			gate.hide()
			gate.position=slalom_point(1)
			cone=cones[1]
		else:
			record_attempt(skill_contacts>0,"İki kapı + gerçek çalım teması!" if skill_contacts>0 else "İki kapı geçti, ancak çalım teması yapılmadı.")
			return
	if course_age>=LEG_LIMIT or absf(now.x)>8.5 or now.z< -9.0 or now.z>3 or now.y< -0.5:
		record_attempt(false,"Slalom tamamlanamadı.")
		return
	previous=now
	update_labels()
	refresh_guide()

func inside_field(point:Vector2)->bool:
	return not training_panel.get_global_rect().has_point(point) and (movement_pad==null or not movement_pad.get_global_rect().has_point(point))

func set_movement(point:Vector2)->void:
	movement_vector=analog.sample(point)
	analog.show_vector(movement_vector)

func _input(event:InputEvent)->void:
	if not is_instance_valid(training_panel): return
	if event is InputEventScreenTouch and (not event.pressed or event.canceled) and action_touch_ids.erase(event.index):
		get_viewport().set_input_as_handled()
		return
	if returning or finished or ready_delay>0: return
	if event is InputEventScreenTouch:
		var id:int=event.index
		if not event.pressed or event.canceled:
			if id==movement_id:
				movement_id=-1
				movement_vector=Vector2.ZERO
				analog.show_vector(Vector2.ZERO)
			elif id==aim_id: aim_id=-1
			elif id==charge_id:
				charge_id=-1
				if event.canceled or not pass_button.get_global_rect().grow(35).has_point(event.position): charge_canceled=true
				release_charge()
			elif not action_touch_ids.erase(id): return
			get_viewport().set_input_as_handled()
			return
		if action_touch_ids.has(id):
			get_viewport().set_input_as_handled()
			return
		if mode in ["pass","shot"]:
			if pass_button.get_global_rect().has_point(event.position) and not pass_button.disabled and charge_id<0:
				charge_id=id
				start_charge()
			elif inside_field(event.position) and aim_id<0:
				aim_id=id
				set_aim_from_screen(event.position)
			else: return
		elif started and movement_pad.get_global_rect().has_point(event.position) and movement_id<0:
			movement_id=id
			set_movement(event.position)
		elif started and sprint_button.get_global_rect().has_point(event.position):
			action_touch_ids[id]=true
			toggle_sprint()
		elif started and skill_button!=null and not skill_button.disabled and skill_button.get_global_rect().has_point(event.position):
			action_touch_ids[id]=true
			request_skill()
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index==movement_id: set_movement(event.position)
		elif event.index==aim_id: set_aim_from_screen(event.position)
		elif event.index==charge_id:
			if not pass_button.get_global_rect().grow(35).has_point(event.position):
				charge_canceled=true
				show_state("İPTAL",UI.AMBER)
		elif not action_touch_ids.has(event.index): return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			if mode in ["pass","shot"] and inside_field(event.position):
				mouse_aim=true
				set_aim_from_screen(event.position)
			elif mode in ["sprint","dribble"] and started and movement_pad.get_global_rect().has_point(event.position):
				mouse_movement=true
				set_movement(event.position)
			else: return
		elif mouse_aim or mouse_movement:
			mouse_aim=false
			mouse_movement=false
			movement_vector=Vector2.ZERO
			if analog!=null: analog.show_vector(Vector2.ZERO)
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if mouse_aim: set_aim_from_screen(event.position)
		elif mouse_movement: set_movement(event.position)
		else: return
		get_viewport().set_input_as_handled()
