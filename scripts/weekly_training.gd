extends Node3D
## Physical, bounded weekly drills. No full-match tuning is modified.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Football=preload("res://scripts/football.gd")
const Player=preload("res://scripts/player.gd")
const Tuning=preload("res://scripts/match_tuning.gd")
const SceneLoading=preload("res://scripts/scene_loading.gd")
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
var loft:HSlider
var sprint_button:Button
var sprinting:=false
var move_buttons:Dictionary={}
var course_age:=0.0
var balance_hold:=0.0
var started:=false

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
	box(pitch,Vector3.ZERO,shape.size,Color("#2b794f"))
	for i in range(6):
		box(self,Vector3(0,0.002,-17.5+i*3.5),Vector3(22,0.004,1.75),Color("#347e55"))
	for x in [-9.0,9.0]:
		box(self,Vector3(x,0.008,-7.5),Vector3(0.05,0.008,20),Color("#dbe9d2"))
	var cam:=Camera3D.new()
	add_child(cam)
	cam.position=Vector3(0,14,10)
	cam.look_at(Vector3(0,0,-7.5))
	cam.fov=49
	cam.current=true
	player=Player.new()
	var identity:=Career.effective_profile(Profile.current)
	player.setup(0,Vector3(0,0,0.7),false,int(identity.get("number",9)),identity,Color(Career.club(Career.current.club).get("color","#277bad")))
	add_child(player)
	gate=Node3D.new()
	add_child(gate)
	if mode!="sprint":
		ball=Football.new()
		add_child(ball)
		aim_line=box(self,Vector3.ZERO,Vector3(0.025,0.012,4),Color("#f8df83"))
	if mode=="shot":
		for x in [-3.66,3.66]:
			box(self,Vector3(x,1.22,SHOT_PLANE),Vector3(0.12,2.44,0.12),Color.WHITE)
		box(self,Vector3(0,2.44,SHOT_PLANE),Vector3(7.44,0.12,0.12),Color.WHITE)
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
	var panel:=PanelContainer.new()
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
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#112635e8")
	style.set_corner_radius_all(14)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel",style)
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",7)
	panel.add_child(v)
	title(v,{"pass":"PAS HEDEFİ","shot":"ŞUT BÖLGESİ","sprint":"DEPAR / DENGE"}.get(mode,"ANTRENMAN"),23)
	timer_label=title(v,"60 sn • "+("Serbest çalışma" if practice else "Haftalık XP"),19)
	score=title(v,"",19)
	target_label=title(v,"",15)
	feedback=title(v,"Hedefi tamamla." if mode=="sprint" else "Yönü ve gücü ayarla; topu hedef bölgesinden geçir.",16)
	if mode=="sprint":
		var controls:=GridContainer.new()
		controls.columns=3
		controls.add_theme_constant_override("h_separation",5)
		controls.add_theme_constant_override("v_separation",5)
		v.add_child(controls)
		var dirs:=[Vector2(-1,-1),Vector2(0,-1),Vector2(1,-1),Vector2(-1,0),Vector2.ZERO,Vector2(1,0),Vector2(-1,1),Vector2(0,1),Vector2(1,1)]
		var arrows:=["↖","↑","↗","←","·","→","↙","↓","↘"]
		for i in range(dirs.size()):
			var d:Vector2=dirs[i]
			var b:=Button.new()
			b.name="Move%d" % i
			b.text=arrows[i]
			b.custom_minimum_size=Vector2(72,38)
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size",22)
			b.disabled=d==Vector2.ZERO
			controls.add_child(b)
			if not b.disabled:
				b.button_down.connect(func():move_buttons[d]=true)
				b.button_up.connect(func():move_buttons.erase(d))
		sprint_button=button(v,"Depar: KAPALI","SprintToggle",toggle_sprint)
		pass_button=button(v,"Parkura başla","PassButton",start_course)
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
		pass_button=button(v,"ŞUT" if mode=="shot" else "PAS","PassButton",shoot)
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	quit_button=button(v,"Vazgeç / Çık","QuitButton",leave)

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
	s.custom_minimum_size.y=36
	s.value_changed.connect(func(_v):preview_aim())
	parent.add_child(s)
	return s

func button(parent:Control,content:String,id:String,callback:Callable) -> Button:
	var b:=Button.new()
	b.name=id
	b.text=content
	b.add_theme_font_size_override("font_size",20)
	b.custom_minimum_size.y=44
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func direction() -> Vector3:
	var theta:=deg_to_rad(aim.value)
	return Vector3(sin(theta),0,-cos(theta))

func preview_aim() -> void:
	if mode=="sprint" or flying or finished or aim==null or player==null:
		return
	var d:=direction()
	aim_line.position=d*2.0+Vector3(0,0.02,0)
	aim_line.rotation.y=atan2(-d.x,-d.z)
	player.facing=d
	player.rig.rotation.y=atan2(-d.x,-d.z)
	# Stand behind the ball at normal foot-contact distance.
	player.position=-d*0.70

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
	ball.freeze=true
	ball.position=BALL_HOME
	ball.linear_velocity=Vector3.ZERO
	ball.angular_velocity=Vector3.ZERO
	ball.spin=0
	previous=BALL_HOME
	if mode=="shot":
		var target:Vector2=SHOT_TARGETS[attempts]
		gate.position=Vector3(target.x,target.y,SHOT_PLANE)
		for x in [-SHOT_HALF_WIDTH,SHOT_HALF_WIDTH]:
			box(gate,Vector3(x,0,0),Vector3(0.055,SHOT_HALF_HEIGHT*2,0.06),Color("#fbbf24"))
		for y in [-SHOT_HALF_HEIGHT,SHOT_HALF_HEIGHT]:
			box(gate,Vector3(0,y,0),Vector3(SHOT_HALF_WIDTH*2,0.055,0.06),Color("#fbbf24"))
		target_label.text="Hedef %d / 6 • %s" % [attempts+1,"Üst bölge" if target.y>1.0 else "Alt bölge"]
	else:
		var target:Vector2=TARGETS[attempts]
		gate.position=Vector3(target.x,0,target.y)
		for x in [-HALF_GATE,HALF_GATE]:
			box(gate,Vector3(x,0.4,0),Vector3(0.13,0.8,0.13),Color("#fbbf24"))
		box(gate,Vector3(0,0.014,0),Vector3(HALF_GATE*2,0.028,0.13),Color("#8fefb4"))
		target_label.text="Hedef %d / %d • %.0f m" % [attempts+1,Career.WEEKLY_DRILL_ATTEMPTS,target.length()]
	pass_button.disabled=false
	aim.editable=true
	power.editable=true
	if loft!=null:
		loft.editable=true
	aim_line.show()
	update_score()
	preview_aim()

func update_score() -> void:
	score.text="%d / 6 hedef • %d hak kaldı\n%s" % [hits,Career.WEEKLY_DRILL_ATTEMPTS-attempts,"Serbest çalışma • XP yok" if practice else "Mevcut isabet XP: +%d (tamamla)" % (hits*Career.WEEKLY_DRILL_XP_PER_HIT if Career.current.level<99 else 0)]

func reset_course_gate() -> void:
	var target:Vector2=COURSE[attempts]
	gate.position=Vector3(target.x,0,target.y)
	var cylinder:=CylinderMesh.new()
	cylinder.top_radius=COURSE_RADIUS
	cylinder.bottom_radius=COURSE_RADIUS
	cylinder.height=0.022
	cylinder.radial_segments=28
	var marker:=MeshInstance3D.new()
	marker.mesh=cylinder
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("#fbbf24") if attempts%2==0 else Color("#8fefb4")
	marker.material_override=material
	gate.add_child(marker)
	marker.position.y=0.014
	course_age=0.0
	balance_hold=0.0
	update_score()
	update_course_label()

func update_course_label() -> void:
	var task:="Deparla halkaya gir" if attempts%2==0 else "Halkada dur ve dengeni koru"
	target_label.text="Hedef %d / 6 • %s • %.0f sn" % [attempts+1,task,maxf(0,COURSE_LEG_SECONDS-course_age)]

func start_course() -> void:
	if finished:
		if not timed_out and not saved:
			persist_result()
		return
	started=true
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
	for key in move_buttons:
		resultant+=key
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
	var speed:float=lerpf(3.0,19.0,power.value)*clampf(player.skill("pass"),0.75,1.15)
	var lift:=Tuning.PASS_GROUND_LOFT
	if mode=="shot":
		speed=Tuning.shot_speed(power.value,player.skill("shot"))
		lift=loft.value
	ball.freeze=false
	ball.sleeping=false
	ball.strike(d,speed,lift)
	player.begin_kick(power.value,0.70,"shot" if mode=="shot" else "pass")
	flying=true
	age=0.0
	pass_button.disabled=true
	aim.editable=false
	power.editable=false
	if loft!=null:
		loft.editable=false
	aim_line.hide()
	feedback.text="Top hareket halinde…"

func _physics_process(delta:float) -> void:
	if player==null or returning:
		return
	if finished or get_tree().get_first_node_in_group("scene_loading_overlay")!=null:
		return
	elapsed=minf(Career.WEEKLY_DRILL_MAX_SECONDS,elapsed+delta)
	timer_label.text="%d sn • %s" % [ceili(Career.WEEKLY_DRILL_MAX_SECONDS-elapsed),"Serbest çalışma" if practice else "Haftalık XP"]
	if elapsed>=Career.WEEKLY_DRILL_MAX_SECONDS:
		finish_timeout("Süre doldu. Tamamlanmayan çalışma XP kazandırmaz.")
		return
	if mode=="sprint":
		process_course(delta)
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
	attempts+=1
	hits+=1 if success else 0
	feedback.text=reason if not reason.is_empty() else ("HEDEF BAŞARILI!" if success else "Hedef tamamlanamadı.")
	update_score()
	if attempts>=Career.WEEKLY_DRILL_ATTEMPTS:
		finished=true
		move_buttons.clear()
		persist_result()
	elif mode=="sprint":
		clear_gate()
		reset_course_gate()
	else:
		ready_delay=0.75

func finish_timeout(reason:String) -> void:
	timed_out=true
	finished=true
	flying=false
	move_buttons.clear()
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
	pass_button.disabled=true
	Career.cancel_weekly_drill(ticket)
	feedback.text=reason
	quit_button.text="Kariyere dön"

func persist_result() -> void:
	if saved:
		return
	saved=Career.complete_weekly_drill(ticket,hits,attempts)
	if saved:
		feedback.text="%d/6 hedef • Serbest çalışma • +0 XP" % hits if practice else "%d/6 hedef • Kazanılan XP: +%d" % [hits,Career.current.weekly_training_last.xp]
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
		move_buttons.clear()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		leave()
