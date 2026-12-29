extends CharacterBody3D

var home := Vector3.ZERO
var team := 0
var is_keeper := false
var stamina := 1.0
var facing := Vector3(0,0,-1)
var rig: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var phase := 0.0
var kick_time := 0.0
var shirt: Color
var shorts: Color

func mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	return m

func part(parent: Node3D, p: Vector3, size: Vector3, color: Color, shape: int = 0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	if shape == 1:
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 12
		s.rings = 6
		instance.mesh = s
	elif shape == 2:
		var c := CapsuleMesh.new()
		c.radius = 0.5
		c.height = 1.5
		c.radial_segments = 10
		c.rings = 4
		instance.mesh = c
	else:
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		instance.mesh = b
	instance.scale = size
	instance.position = p
	instance.material_override = mat(color)
	parent.add_child(instance)
	return instance

func setup(side: int, start: Vector3, keeper: bool) -> void:
	team = side
	home = start
	position = start
	is_keeper = keeper
	shirt = Color("#1e8ee5") if side == 0 else Color("#e3424c")
	if keeper:
		shirt = Color("#d7b932") if side == 0 else Color("#59ad73")
	shorts = Color("#17283e") if side == 0 else Color("#f2e8e5")
	var skin := Color("#bd845d") if side == 0 else Color("#936143")
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = 1.78
	hit.shape = capsule
	hit.position.y = 0.9
	add_child(hit)
	collision_layer = 2
	collision_mask = 3
	rig = Node3D.new()
	add_child(rig)
	part(rig, Vector3(0,1.20,0), Vector3(0.43,0.49,0.27), shirt, 1)
	part(rig, Vector3(0,0.92,0), Vector3(0.33,0.25,0.24), shorts, 1)
	part(rig, Vector3(0,1.48,0), Vector3(0.13,0.17,0.13), skin, 1)
	part(rig, Vector3(0,1.63,0), Vector3(0.24,0.29,0.22), skin, 1)
	part(rig, Vector3(0,1.73,0.015), Vector3(0.245,0.13,0.23), Color("#29201b"), 1)
	for i in [-1,1]:
		var leg := Node3D.new()
		leg.position = Vector3(i*0.105,0.87,0)
		rig.add_child(leg)
		legs.append(leg)
		part(leg,Vector3(0,-0.17,0),Vector3(0.17,0.28,0.18),shorts,1)
		part(leg,Vector3(0,-0.37,0),Vector3(0.12,0.23,0.12),skin,1)
		part(leg,Vector3(0,-0.58,0),Vector3(0.13,0.30,0.13),shirt,1)
		part(leg,Vector3(0,-0.76,-0.06),Vector3(0.15,0.12,0.26),Color("#18212b"),1)
		var arm := Node3D.new()
		arm.position = Vector3(i*0.255,1.38,0)
		rig.add_child(arm)
		arms.append(arm)
		part(arm,Vector3(0,-0.09,0),Vector3(0.16,0.21,0.17),shirt,1)
		part(arm,Vector3(0,-0.27,0),Vector3(0.105,0.29,0.11),skin,1)
		part(arm,Vector3(0,-0.43,0),Vector3(0.11,0.12,0.10),skin,1)

func drive(direction: Vector3, sprint: bool, delta: float) -> void:
	var d := direction.limit_length(1.0)
	var speed := 5.0
	if sprint and stamina > 0.08:
		speed = 7.4
		stamina = maxf(0.0, stamina-delta*0.065)
	else:
		stamina = minf(1.0, stamina+delta*0.035)
	var target := d*speed
	velocity.x = move_toward(velocity.x,target.x,delta*18)
	velocity.z = move_toward(velocity.z,target.z,delta*18)
	velocity.y = -2.0
	move_and_slide()
	position.x = clampf(position.x,-21.5,21.5)
	position.z = clampf(position.z,-32.5,32.5)
	if d.length() > 0.12:
		facing = d.normalized()
		rig.rotation.y = lerp_angle(rig.rotation.y,atan2(-facing.x,-facing.z),minf(delta*15,1.0))
	var pace := Vector2(velocity.x,velocity.z).length()
	phase += delta*pace*2.1
	kick_time = maxf(0.0,kick_time-delta)
	for j in range(2):
		var swing := sin(phase+j*PI)*minf(pace/5.0,1.0)*0.64
		legs[j].rotation.x = swing
		arms[j].rotation.x = -swing*0.72
	if kick_time > 0.0:
		legs[1].rotation.x = -sin(kick_time/0.33*PI)*1.1
	rig.position.y = absf(sin(phase))*minf(pace/5.0,1.0)*0.045
