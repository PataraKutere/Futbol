extends Node3D

const Player = preload("res://scripts/player.gd")
const Controls = preload("res://scripts/controls.gd")
const Football = preload("res://scripts/football.gd")
const HALF_X := 20.0
const HALF_Z := 31.0
var players: Array[CharacterBody3D] = []
var user: CharacterBody3D
var ball: RigidBody3D
var camera: Camera3D
var controls: Control
var score := [0,0]
var clock := 0.0
var cooldown := 0.0
var notice := "Test maçı • 5'e 5"
var notice_time := 4.0
var last_touch := 0
var finished := false
var carrier: CharacterBody3D
var touch_delay := 0.0
var shot_charge := 0.0

func material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func box(p: Vector3, s: Vector3, c: Color, solid: bool = false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	m.mesh = mesh
	m.position = p
	m.material_override = material(c)
	add_child(m)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bounds := BoxShape3D.new()
		bounds.size = s
		shape.shape = bounds
		body.position = p
		body.add_child(shape)
		add_child(body)
	return m

func line(a: Vector3, b: Vector3, width: float = 0.08) -> void:
	var mid := (a+b)*0.5
	var m := box(mid,Vector3(width,0.008,a.distance_to(b)),Color("#e4f0e3"))
	m.rotation.y = atan2(b.x-a.x,b.z-a.z)

func rectangle(x: float,z: float,w: float,h: float) -> void:
	var a := Vector3(x,0.018,z)
	var b := Vector3(x+w,0.018,z)
	var c := Vector3(x+w,0.018,z+h)
	var d := Vector3(x,0.018,z+h)
	line(a,b)
	line(b,c)
	line(c,d)
	line(d,a)

func pitch() -> void:
	box(Vector3(0,-0.16,0),Vector3(50,0.3,72),Color("#265f39"),true)
	for i in range(10):
		box(Vector3(0,0.001,-27.9+i*6.2),Vector3(40,0.01,6.2),Color("#3e884a") if i%2==0 else Color("#377c44"))
	rectangle(-20,-31,40,62)
	line(Vector3(-20,0.018,0),Vector3(20,0.018,0))
	for i in range(48):
		var a := float(i)/48*TAU
		var b := float(i+1)/48*TAU
		line(Vector3(cos(a)*5.5,0.018,sin(a)*5.5),Vector3(cos(b)*5.5,0.018,sin(b)*5.5))
	for side in [-1,1]:
		var end: float = 31.0*side
		rectangle(-12,minf(end,end-side*9.0),24,9)
		rectangle(-5,minf(end,end-side*3.5),10,3.5)
		for x in [-3.0,3.0]:
			box(Vector3(x,1.05,end),Vector3(0.12,2.1,0.12),Color.WHITE,true)
			box(Vector3(x,2.1,end+side*1.6),Vector3(0.08,0.08,3.2),Color.WHITE)
			box(Vector3(x,1.05,end+side*3.0),Vector3(0.08,2.1,0.08),Color.WHITE)
		box(Vector3(0,2.1,end),Vector3(6.1,0.12,0.12),Color.WHITE,true)
		for i in range(13):
			box(Vector3(-3+i*0.5,1.05,end+side*3.0),Vector3(0.022,2.1,0.022),Color("#c6d5cf"))
		for i in range(5):
			box(Vector3(0,i*0.5,end+side*3.0),Vector3(6,0.022,0.022),Color("#c6d5cf"))
	for side in [-1,1]:
		for i in range(4):
			box(Vector3(side*(26+i*1.8),0.45+i*0.65,0),Vector3(1.8,0.9+i*1.3,65),Color("#374557") if i%2==0 else Color("#45596b"))
		box(Vector3(side*22,0.55,0),Vector3(0.3,1.1,64),Color("#d0d5d2"))

func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#96bed0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e2edff")
	env.ambient_light_energy = 0.7
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-28,0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	add_child(sun)
	pitch()
	ball = Football.new()
	ball.name = "Ball"
	add_child(ball)
	var positions := [Vector3(0,0.02,4),Vector3(-10,0.02,8),Vector3(10,0.02,8),Vector3(0,0.02,17),Vector3(0,0.02,28)]
	for side in range(2):
		for i in range(5):
			var p := Player.new()
			p.setup(side,positions[i]*(1 if side==0 else -1)+Vector3(0,0.02,0),i==4, [9,7,11,6,1][i])
			add_child(p)
			players.append(p)
			if side==0 and i==0:
				user = p
	var marker := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.39
	ring.outer_radius = 0.47
	ring.rings = 20
	ring.ring_segments = 8
	marker.mesh = ring
	marker.position.y = 0.035
	marker.material_override = material(Color("#59f8d4"))
	user.add_child(marker)
	camera = Camera3D.new()
	camera.fov = 62
	add_child(camera)
	camera.current = true
	var canvas := CanvasLayer.new()
	add_child(canvas)
	controls = Controls.new()
	canvas.add_child(controls)
	reset_ball(Vector3(0,0.12,3))
	camera.position = user.position+Vector3(0,9.5,12.8)
	camera.look_at(user.position+Vector3(0,0,-3.5))

func reset_ball(at: Vector3) -> void:
	ball.position = at
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	ball.spin = 0.0
	carrier = null
	touch_delay = 0.0
	cooldown = 0.8

func flat(v: Vector3) -> Vector3:
	return Vector3(v.x,0,v.z)

func nearest(side: int) -> CharacterBody3D:
	var best: CharacterBody3D
	var distance := INF
	for p in players:
		if p.team != side or p.is_keeper:
			continue
		var d := flat(p.position-ball.position).length_squared()
		if d < distance:
			best = p
			distance = d
	return best

func kick(p: CharacterBody3D, target: Vector3, strength: float, loft: float, curl: float = 0.0) -> bool:
	if cooldown > 0 or flat(p.position-ball.position).length() > 1.13 or ball.position.y > 0.72:
		return false
	if is_instance_valid(carrier) and carrier != p and flat(p.position-ball.position).length()>0.60:
		return false
	var d := flat(target-ball.position).normalized()
	if d.length_squared() < 0.1:
		d = p.facing
	ball.strike(d,clampf(strength,3,29),loft,curl)
	p.begin_kick(clampf(strength/29.0,0,1))
	last_touch = p.team
	carrier = null
	touch_delay = 0.36
	cooldown = 0.30
	return true

func pass_target(p: CharacterBody3D, through: bool = false) -> Vector3:
	var best: CharacterBody3D
	var score_best := -INF
	for other in players:
		if other == p or other.team != p.team or other.is_keeper:
			continue
		var offset := flat(other.position-p.position)
		var direction := offset.normalized()
		var s: float = p.facing.dot(direction)*11.0-offset.length()*0.18
		for defender in players:
			if defender.team == p.team:
				continue
			var relative := flat(defender.position-p.position)
			var along := relative.dot(direction)
			if along>0 and along<offset.length():
				var clearance := (relative-direction*along).length()
				s -= maxf(0,2.0-clearance)*2.5
		if s > score_best:
			best = other
			score_best = s
	if not best:
		return p.position+p.facing*10
	var lead: Vector3 = flat(best.velocity)* (0.55 if through else 0.24)
	if through:
		lead += Vector3(0,0,-3.5 if p.team==0 else 3.5)
	var aim: Vector3 = best.position+lead
	return Vector3(clampf(aim.x,-19,19),0,clampf(aim.z,-30,30))

func play_pass(p: CharacterBody3D, through: bool) -> bool:
	var aim := pass_target(p,through)
	var distance := flat(aim-ball.position).length()
	return kick(p,aim,clampf(6.5+distance*0.58+(3.0 if through else 0.0),8,20),0.35 if not through else 0.85)

func update_carrier(delta: float) -> void:
	touch_delay = maxf(0,touch_delay-delta)
	if is_instance_valid(carrier):
		if flat(carrier.position-ball.position).length()>1.75 or ball.position.y>0.48:
			carrier = null
		else:
			for p in players:
				if p.team != carrier.team and flat(p.position-ball.position).length()<0.48 and flat(carrier.position-ball.position).length()>0.60:
					carrier = p
					break
	if not is_instance_valid(carrier) and touch_delay<=0 and ball.position.y<0.37:
		var closest := 0.78
		for p in players:
			var distance := flat(p.position-ball.position).length()
			var incoming := flat(ball.linear_velocity-p.velocity).length()
			if distance<closest and incoming<13.0:
				closest = distance
				carrier = p
	if is_instance_valid(carrier):
		var pace := flat(carrier.velocity).length()
		var lead := lerpf(0.49,1.10,clampf(pace/7.4,0,1))
		var target: Vector3 = carrier.position+carrier.facing*lead
		ball.guide(target,flat(carrier.velocity),delta)
		last_touch = carrier.team

func _physics_process(delta: float) -> void:
	if finished:
		if controls.actions.has("RESET") or controls.actions.has("PAS"):
			score = [0,0]
			clock = 0
			finished = false
			reset_ball(Vector3(0,0.12,3))
		controls.actions.clear()
		return
	clock += delta
	cooldown = maxf(0,cooldown-delta)
	notice_time = maxf(0,notice_time-delta)
	var axis: Vector2 = controls.movement()
	user.drive(Vector3(axis.x,0,axis.y),controls.sprint or Input.is_physical_key_pressed(KEY_SHIFT),delta)
	shot_charge = controls.shot_power
	update_carrier(delta)
	for action in controls.actions:
		match action:
			"ŞUT":
				var aim_x := clampf(user.position.x*0.10+axis.x*2.3,-2.65,2.65)
				kick(user,Vector3(aim_x,0,-31),lerpf(14,28,shot_charge),lerpf(1.0,4.0,shot_charge),axis.x*4.0)
			"PAS":
				if not play_pass(user,false) and is_instance_valid(carrier) and carrier.team==0:
					kick(carrier,user.position+flat(user.velocity)*0.4,13.0,0.35)
			"ARA PAS": play_pass(user,true)
			"RESET": reset_ball(user.position+user.facing*1.2+Vector3.UP*0.12)
	controls.actions.clear()
	var n0 := nearest(0)
	var n1 := nearest(1)
	for p in players:
		if p == user:
			continue
		var target: Vector3 = p.home
		var attacking_sign: float = -1.0 if p.team==0 else 1.0
		if p.is_keeper:
			target.x = clampf(ball.position.x*0.7,-2.6,2.6)
			if absf(ball.position.z-p.home.z)<5.0 and absf(ball.position.x)<6:
				target = ball.position
		elif p == carrier:
			target = Vector3(clampf(p.position.x*0.8,-15,15),0,attacking_sign*27)
		elif p == n0 or p == n1:
			target = ball.position+flat(ball.linear_velocity)*0.24
		else:
			target += Vector3(clampf(ball.position.x*0.27,-5,5),0,clampf(ball.position.z*0.35,-9,9))
		var direction := flat(target-p.position)
		p.drive(direction.normalized() if direction.length()>0.55 else Vector3.ZERO,direction.length()>9.0,delta)
		if flat(ball.position-p.position).length()<1.05 and cooldown<=0 and (p==carrier or p.is_keeper or not is_instance_valid(carrier)):
			var shooting: bool = absf(ball.position.z-attacking_sign*31)<12
			if shooting or p.is_keeper:
				kick(p,Vector3(0,0,attacking_sign*31),19.0 if shooting else 15.0,1.6)
			elif p==carrier and (p.position.distance_to(p.home)>10.0 or p.facing.dot(Vector3(0,0,attacking_sign))<0.3):
				play_pass(p,false)
	if absf(ball.position.z)>HALF_Z+Football.RADIUS and absf(ball.position.x)<2.94 and ball.position.y<1.99 and ball.position.y>0:
		var side := 0 if ball.position.z<0 else 1
		score[side] += 1
		notice = "GOL! " + ("Mavi takım" if side==0 else "Kırmızı takım")
		notice_time = 3
		for p in players:
			p.position = p.home
			p.velocity = Vector3.ZERO
			p.facing = Vector3(0,0,-1 if p.team==0 else 1)
			p.rig.rotation.y = 0.0 if p.team==0 else PI
		reset_ball(Vector3(0,0.12,0))
	elif absf(ball.position.x)>HALF_X+0.3 or absf(ball.position.z)>HALF_Z+0.3 or ball.position.y < -2:
		var spot := Vector3(clampf(ball.position.x,-19.0,19.0),0.12,clampf(ball.position.z,-29.5,29.5))
		reset_ball(spot)
		notice = "Top dışarıda • Oyun yeniden başladı"
		notice_time = 2
	var remaining := maxi(0,240-int(clock))
	controls.hud = "%02d:%02d     %d  -  %d" % [remaining/60,remaining%60,score[0],score[1]]
	controls.status = notice if notice_time > 0 else ""
	controls.stamina = user.stamina
	controls.possession = "Top sende" if carrier==user else ("Takımında" if is_instance_valid(carrier) and carrier.team==0 else ("Rakipte" if is_instance_valid(carrier) else "Boş top"))
	if remaining==0:
		finished = true
		controls.status = "Maç bitti • PAS veya R: yeniden"
	camera.position = camera.position.lerp(user.position+Vector3(0,9.5,12.8),minf(delta*5,1.0))
	camera.look_at(user.position+Vector3(0,0,-3.5))
