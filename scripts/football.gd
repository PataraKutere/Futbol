extends RigidBody3D

const RADIUS := 0.11
const MASS := 0.43
const GROUND_DRAG := 1.65
const AIR_DRAG := 0.035
const MAX_SPEED := 31.0
var spin := 0.0

func _ready() -> void:
	mass = MASS
	continuous_cd = true
	linear_damp = 0.0
	angular_damp = 0.35
	collision_layer = 4
	collision_mask = 1
	var pm := PhysicsMaterial.new()
	pm.friction = 0.48
	pm.bounce = 0.54
	physics_material_override = pm
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	col.shape = sphere
	add_child(col)
	var visual := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = RADIUS
	sm.height = RADIUS*2
	sm.radial_segments = 24
	sm.rings = 12
	visual.mesh = sm
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("#f4f2e7")
	white.roughness = 0.72
	visual.material_override = white
	add_child(visual)
	# Flat pentagonal surface panels following sphere curvature, not protruding spheres.
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#202e3d")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for normal in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var n: Vector3 = normal
		var u := n.cross(Vector3.FORWARD).normalized()
		if u.length_squared()<0.5:
			u = n.cross(Vector3.UP).normalized()
		var v := n.cross(u)
		var center := n*(RADIUS+0.001)
		for i in range(5):
			var a := TAU*i/5.0
			var b := TAU*(i+1)/5.0
			var p := (n+0.42*(u*cos(a)+v*sin(a))).normalized()*(RADIUS+0.001)
			var q := (n+0.42*(u*cos(b)+v*sin(b))).normalized()*(RADIUS+0.001)
			for point in [center,q,p]:
				st.add_vertex(point)
	st.generate_normals()
	var panels := MeshInstance3D.new()
	panels.mesh = st.commit()
	panels.material_override = dark
	add_child(panels)

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var velocity_now := state.linear_velocity
	var planar := Vector3(velocity_now.x,0,velocity_now.z)
	var speed := planar.length()
	var grounded := state.transform.origin.y < RADIUS+0.055 and absf(velocity_now.y)<0.8
	if grounded:
		planar = planar.move_toward(Vector3.ZERO,GROUND_DRAG*state.step)
		if planar.length()<0.09:
			planar = Vector3.ZERO
	else:
		planar *= maxf(0,1.0-AIR_DRAG*speed*state.step)
		var curve := Vector3.UP.cross(planar)*spin*0.028
		planar += curve*state.step
	spin = move_toward(spin,0,state.step*1.8)
	state.linear_velocity = Vector3(planar.x,velocity_now.y,planar.z).limit_length(MAX_SPEED)

func strike(direction: Vector3, speed: float, loft: float, curl: float = 0.0) -> void:
	var desired := direction.normalized()*speed+Vector3.UP*loft
	apply_central_impulse((desired-linear_velocity)*mass)
	spin = clampf(curl,-9,9)
	angular_velocity = Vector3.UP*spin+Vector3.UP.cross(direction)*speed/RADIUS*0.45

func guide(target: Vector3, carrier_velocity: Vector3, delta: float) -> void:
	var offset := target-global_position
	offset.y = 0
	# Match the carrier's velocity rather than constantly lagging behind the player.
	var desired := (offset*9.5+carrier_velocity).limit_length(10.5)
	var planar := Vector3(linear_velocity.x,0,linear_velocity.z)
	var correction := (desired-planar).limit_length(42.0*delta)
	apply_central_impulse(correction*mass)
