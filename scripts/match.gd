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
	request=0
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
				if p.team != carrier.team and flat(p.position-ball.position).length()<0.48 and (flat(carrier.position-ball.position).length()>0.60 or held_time>0.65):
					carrier = p
					break
	if not is_instance_valid(carrier) and touch_delay<=0 and ball.position.y<0.37:
		var closest := 0.94
		for p in players:
			var distance := flat(p.position-ball.position).length()
			var incoming := flat(ball.linear_velocity-p.velocity).length()
			if distance<closest and incoming<18.0 and (p!=user or distance<0.85):
				closest = distance
				carrier = p
	if is_instance_valid(carrier):
		var pace := flat(carrier.velocity).length()
		var lead := lerpf(0.49,1.10,clampf(pace/7.4,0,1))
		var target: Vector3 = carrier.position+carrier.facing*lead
		ball.guide(target,flat(carrier.velocity),delta)
		last_touch = carrier.team

var held_by: CharacterBody3D
var held_time := 0.0
var request := 0.0
var through_request := false
var saves := 0
var passes := 0

func clearance(point: Vector3, team: int) -> float:
	var gap := 20.0
	for q in players:
		if q.team != team:
			gap = minf(gap,flat(q.position-point).length())
	return gap

func safe_lane(p: CharacterBody3D, aim: Vector3) -> bool:
	var start := flat(ball.position)
	var end := flat(aim)
	if start.distance_to(end)<1.4 or start.distance_to(end)>27 or clearance(end,p.team)<1.35:
		return false
	for q in players:
		if q.team == p.team:
			continue
		var pred := flat(q.position+q.velocity*0.18)
		var near := Geometry3D.get_closest_point_to_segment(pred,start,end)
		if near.distance_to(pred)<0.95:
			return false
	return true

func distribute(p: CharacterBody3D, sign_z: float) -> void:
	var best := -INF
	var aim := Vector3.ZERO
	var called: bool = request>0 and p.team==0
	for q in players:
		if q==p or q.team!=p.team or q.is_keeper:
			continue
		var asked: bool = called and q==user
		var ahead := through_request if asked else q.velocity.z*sign_z>3.0
		var candidate := q.position+flat(q.velocity)*(0.48 if ahead else 0.21)
		if ahead:
			candidate.z += sign_z*2.2
		candidate.x = clampf(candidate.x,-18,18)
		candidate.z = clampf(candidate.z,-29,29)
		if not safe_lane(p,candidate):
			continue
		var value := (candidate.z-p.position.z)*sign_z*0.45+minf(6,clearance(candidate,p.team))-candidate.distance_to(p.position)*0.13
		if asked:
			value += 18
		if value>best:
			best=value
			aim=candidate
	if called:
		request=0
		notice="Pas geliyor" if best>10 else "Pas yolu riskli"
		notice_time=1.1
	if best>-INF and kick(p,aim,clampf(6+flat(aim-ball.position).length()*0.61,8,21),0.5):
		passes+=1

func keeper_step(p: CharacterBody3D, side: float, dt: float) -> void:
	var v := ball.linear_velocity
	var b := ball.position
	var depth := 29.4
	var incoming := v.z*side < -3.0
	var t := (-side*depth-b.z)/v.z if incoming else -1.0
	var target := Vector3(clampf(b.x*0.38,-2.45,2.45),0,-side*depth)
	if t>0 and t<0.85:
		target.x=clampf(b.x+v.x*t,-2.8,2.8)
	elif absf(b.z+side*31)<5 and absf(b.x)<4:
		target=b
	p.drive((flat(target-p.position)*2.5).limit_length(),incoming,dt)
	p.rig.rotation.y=0 if side<0 else PI
	p.facing=Vector3(0,0,side)
	var offset:=flat(b-p.position)
	if incoming and offset.length()<1.15 and b.y<1.96 and absf(b.z)<31 and touch_delay<0.32:
		ball.strike(Vector3(0.65 if b.x>=0 else -0.65,0,side),10,2)
		p.save_time=0.38
		p.save_side=signf(offset.x)
		carrier=null
		cooldown=0.34
		touch_delay=0.45
		saves+=1
	elif carrier==p and held_time>0.35 and cooldown<=0:
		distribute(p,side)
		if carrier==p:
			kick(p,Vector3(8,0,0),18,4)

func team_step(dt: float) -> void:
	request=maxf(0,request-dt)
	if held_by!=carrier:
		held_by=carrier
		held_time=0
	held_time+=dt
	var pressers := [nearest(0),nearest(1)]
	for p in players:
		if p==user:
			continue
		var side := -1.0 if p.team==0 else 1.0
		if p.is_keeper:
			keeper_step(p,side,dt)
			continue
		var b := ball.position
		var target := Vector3.ZERO
		var wing := signf(p.home.x)
		var deep := absf(p.home.z)>14
		var press: bool = p==pressers[p.team]
		if carrier==p:
			target=Vector3(p.position.x*0.58,0,side*29)
			var danger := clearance(p.position,p.team)<2.9
			if cooldown<=0 and held_time>0.18:
				if p.position.z*side>19 and absf(p.position.x)<10:
					var keeper=players[9 if p.team==0 else 4]
					kick(p,Vector3(-1.95 if keeper.position.x>=0 else 1.95,0,side*31),21,2.5)
				elif danger or held_time>1.8 or (request>0 and p.team==0):
					distribute(p,side)
		elif carrier!=null and carrier.team==p.team:
			var advance := -9.0 if deep else (8.0 if wing*b.x<=0 else 4.0)
			target=Vector3(wing*11+b.x*0.24,0,b.z+side*advance)
			if deep:
				target.z=side*minf(side*target.z,4)
			var alternate:=target+Vector3(-wing*4,0,-side*3)
			if clearance(alternate,p.team)>clearance(target,p.team)+1.5:
				target=alternate
		elif press:
			target=b+flat(ball.linear_velocity)*0.19+Vector3(0.32*sin(clock*3.0),0,0)
		else:
			target=Vector3(wing*6+b.x*0.4,0,b.z*0.62-side*(12 if deep else 5))
			var mark: CharacterBody3D
			var gap:=9.0
			for q in players:
				if q.team==p.team or q==carrier or q.is_keeper:
					continue
				var d:=flat(q.position-target).length()
				if d<gap:
					gap=d
					mark=q
			if mark:
				target=target.lerp(mark.position-Vector3(0,0,side*1.65),0.68)
		target.x=clampf(target.x,-19,19)
		target.z=clampf(target.z,-29,29)
		var move:=flat(target-p.position)
		p.drive((move*1.6).limit_length(),move.length()>6 or (press and carrier!=p),dt)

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
			"PAS","ARA PAS":
				if carrier!=null and carrier!=user and carrier.team==0:
					request=1.25
					through_request=action=="ARA PAS"
					notice="Pas istedin"
					notice_time=1
				else:
					play_pass(user,action=="ARA PAS")
			"RESET": reset_ball(user.position+user.facing*1.2+Vector3.UP*0.12)
	controls.actions.clear()
	team_step(delta)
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
