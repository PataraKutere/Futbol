extends Node3D
## Physical, finite weekly passing drill. No full-match tuning is modified.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Football=preload("res://scripts/football.gd")
const Player=preload("res://scripts/player.gd")
const Tuning=preload("res://scripts/match_tuning.gd")
const SceneLoading=preload("res://scripts/scene_loading.gd")
const TARGETS:=[Vector2(-2,-8),Vector2(3,-10),Vector2(0,-13),Vector2(-4,-11),Vector2(4,-14),Vector2(-1.5,-15)]
const HALF_GATE:=0.75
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

func _ready() -> void:
	ticket=Career.weekly_drill_ticket.duplicate(true)
	if ticket.is_empty():
		SceneLoading.open.call_deferred(get_tree(),"res://career.tscn")
		set_physics_process(false)
		return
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
	cam.position=Vector3(0,12,9)
	cam.look_at(Vector3(0,0,-7.5))
	cam.fov=49
	cam.current=true
	player=Player.new()
	var identity:=Career.effective_profile(Profile.current)
	player.setup(0,Vector3(0,0,0.7),false,int(identity.get("number",9)),identity,Color(Career.club(Career.current.club).get("color","#277bad")))
	add_child(player)
	ball=Football.new()
	add_child(ball)
	gate=Node3D.new()
	add_child(gate)
	aim_line=box(self,Vector3.ZERO,Vector3(0.025,0.012,4),Color("#f8df83"))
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
	v.add_theme_constant_override("separation",13)
	panel.add_child(v)
	title(v,"PAS ANTRENMANI",25)
	score=title(v,"",22)
	target_label=title(v,"",16)
	feedback=title(v,"Yönü ve gücü ayarla; pası hedef kapısından geçir.",17)
	title(v,"Pas yönü  − sol / sağ +",17)
	aim=slider(v,"Aim",-35,35,0,0.5)
	title(v,"Pas gücü",17)
	power=slider(v,"Power",0.15,1.0,0.65,0.05)
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	pass_button=button(v,"PAS","PassButton",shoot)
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
	s.custom_minimum_size.y=40
	s.value_changed.connect(func(_v):preview_aim())
	parent.add_child(s)
	return s

func button(parent:Control,content:String,id:String,callback:Callable) -> Button:
	var b:=Button.new()
	b.name=id
	b.text=content
	b.add_theme_font_size_override("font_size",20)
	b.custom_minimum_size.y=54
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func direction() -> Vector3:
	var theta:=deg_to_rad(aim.value)
	return Vector3(sin(theta),0,-cos(theta))

func preview_aim() -> void:
	if flying or finished or aim==null or player==null:
		return
	var d:=direction()
	aim_line.position=d*2.0+Vector3(0,0.02,0)
	aim_line.rotation.y=atan2(-d.x,-d.z)
	player.facing=d
	player.rig.rotation.y=atan2(-d.x,-d.z)
	# Stand behind the ball at normal foot-contact distance.
	player.position=-d*0.70

func reset_attempt() -> void:
	ball.freeze=true
	ball.position=BALL_HOME
	ball.linear_velocity=Vector3.ZERO
	ball.angular_velocity=Vector3.ZERO
	ball.spin=0
	previous=BALL_HOME
	age=0
	flying=false
	for node in gate.get_children():
		gate.remove_child(node)
		node.queue_free()
	var target:Vector2=TARGETS[attempts]
	gate.position=Vector3(target.x,0,target.y)
	for x in [-HALF_GATE,HALF_GATE]:
		box(gate,Vector3(x,0.4,0),Vector3(0.13,0.8,0.13),Color("#fbbf24"))
	box(gate,Vector3(0,0.014,0),Vector3(HALF_GATE*2,0.028,0.13),Color("#8fefb4"))
	pass_button.disabled=false
	aim.editable=true
	power.editable=true
	aim_line.show()
	score.text="%d / %d isabet  •  %d hak kaldı" % [hits,attempts,Career.WEEKLY_DRILL_ATTEMPTS-attempts]
	target_label.text="Hedef %d / %d • %.0f m" % [attempts+1,Career.WEEKLY_DRILL_ATTEMPTS,target.length()]
	preview_aim()

func shoot() -> void:
	if finished:
		if not saved:
			persist_result()
		return
	if flying or ready_delay>0.0 or returning:
		return
	var d:=direction()
	var speed:float=lerpf(3.0,19.0,power.value)*clampf(player.skill("pass"),0.75,1.15)
	ball.freeze=false
	ball.sleeping=false
	ball.strike(d,speed,Tuning.PASS_GROUND_LOFT)
	player.begin_kick(power.value,0.70,"pass")
	flying=true
	age=0.0
	pass_button.disabled=true
	aim.editable=false
	power.editable=false
	aim_line.hide()
	feedback.text="Top hareket halinde…"

func _physics_process(delta:float) -> void:
	if player==null or returning:
		return
	player.animate(delta,0.0)
	if finished:
		return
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
		record_attempt(valid)
	elif age>=5.0 or absf(now.x)>10 or now.z< -18 or now.y< -1 or (age>0.35 and ball.linear_velocity.length()<0.15):
		record_attempt(false)
	previous=now

func record_attempt(success:bool) -> void:
	flying=false
	attempts+=1
	hits+=1 if success else 0
	feedback.text="İSABET! Hedef geçildi." if success else "Kaçtı! Yönü veya gücü düzelt."
	score.text="%d / %d isabet  •  %d hak kaldı" % [hits,attempts,Career.WEEKLY_DRILL_ATTEMPTS-attempts]
	if attempts>=Career.WEEKLY_DRILL_ATTEMPTS:
		finished=true
		persist_result()
	else:
		ready_delay=0.75

func persist_result() -> void:
	if saved:
		return
	saved=Career.complete_weekly_drill(ticket,hits,attempts)
	if saved:
		feedback.text="Antrenman tamamlandı • +%d XP" % Career.current.weekly_training_last.xp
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
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		leave()
