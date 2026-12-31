extends RigidBody3D
const Tuning=preload("res://scripts/match_tuning.gd")

const RADIUS := Tuning.BALL_RADIUS
const MASS := Tuning.BALL_MASS
const GROUND_DRAG := Tuning.BALL_GROUND_DRAG
const AIR_DRAG := Tuning.BALL_AIR_DRAG
const MAX_SPEED := Tuning.BALL_MAX_SPEED
var shell:=Node3D.new()
var spin := 0.0

func _ready() -> void:
	mass = MASS
	continuous_cd = true
	linear_damp = 0.0
	angular_damp = 0.35
	collision_layer = 4
	collision_mask = 1
	var pm := PhysicsMaterial.new()
	pm.friction = Tuning.BALL_FRICTION
	pm.bounce = Tuning.BALL_BOUNCE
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
	add_child(shell)
	shell.add_child(visual)
	# Twelve curved dark panels, shaded directly on the sphere.
	var ink:=ShaderMaterial.new()
	ink.shader=Shader.new()
	ink.shader.code="""shader_type spatial;
	varying vec3 pos;
	void vertex(){pos=VERTEX;}
	void fragment(){
		vec3 n=abs(normalize(pos));
		vec3 axes=n*0.525731+n.yzx*0.850651;
		float nearest=max(axes.x,max(axes.y,axes.z));
		float aa=max(fwidth(nearest),0.002);
		// Dark pentagonal patches with a finely stitched edge rather
		// than flat, emissive painted dots. The normal is still the
		// real rotating spherical geometry; no camera-dependent scaling.
		float panel=smoothstep(0.943-aa,0.943+aa,nearest);
		float rim=smoothstep(0.937-aa,0.937+aa,nearest)-smoothstep(0.948-aa,0.948+aa,nearest);
		vec3 q=normalize(pos)*145.0;
		float grain=sin(q.x)*sin(q.y)*sin(q.z);
		float detail=1.0-smoothstep(0.4,1.7,length(fwidth(q)));
		vec3 ivory=vec3(0.94,0.95,0.91);
		vec3 black=vec3(0.017,0.026,0.042);
		ALBEDO=mix(ivory,black,panel)*(1.0-0.18*rim+0.025*grain*detail);
		// Preserve visibility at night without making the ball glow.
		EMISSION=ALBEDO*0.10;
		ROUGHNESS=mix(0.62,0.71,panel)+0.045*grain*detail;
		SPECULAR=0.38;
	}"""
	visual.material_override=ink

# Visual radius is the same 0.11 m sphere as the collider. Do not enlarge
# the ball with distance; selection/readability comes from the minimap.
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
		var curve := Vector3.UP.cross(planar)*spin*(0.052 if absf(spin)>3.0 else 0.028)
		planar += curve*state.step
	spin = move_toward(spin,0,state.step*1.8)
	state.linear_velocity = Vector3(planar.x,velocity_now.y,planar.z).limit_length(MAX_SPEED)

func strike(direction: Vector3, speed: float, loft: float, curl: float = 0.0, rolling_pass:bool=false) -> void:
	var desired := direction.normalized()*speed+Vector3.UP*loft
	apply_central_impulse((desired-linear_velocity)*mass)
	spin = clampf(curl,-Tuning.BALL_SPIN_MAX,Tuning.BALL_SPIN_MAX)
	angular_velocity = Vector3.UP*spin+Vector3.UP.cross(direction)*speed/RADIUS*(1.0 if rolling_pass else 0.45)

# A rebound is a physical impulse rather than a second kick. Retain a
# little of the incoming spin, lose angular energy instead of manufacturing
# a new curl/rotation direction. Ball transform is never overwritten.
func deflect(outgoing:Vector3,spin_retention:float=0.22)->void:
	apply_central_impulse((outgoing-linear_velocity)*mass)
	spin*=clampf(spin_retention,0.0,1.0)
	angular_velocity=angular_velocity.limit_length(maxf(0.0,outgoing.length()/RADIUS))*0.38
	if outgoing.y<0.40:
		var planar:=Vector3(outgoing.x,0,outgoing.z)
		angular_velocity=angular_velocity.lerp(Vector3.UP*spin+Vector3.UP.cross(planar)/RADIUS,0.45)

func guide(target: Vector3, carrier_velocity: Vector3, delta: float) -> void:
	var offset := target-global_position
	offset.y = 0
	# Match the carrier's velocity rather than constantly lagging behind the player.
	var desired := (offset*9.5+carrier_velocity).limit_length(10.5)
	var planar := Vector3(linear_velocity.x,0,linear_velocity.z)
	var correction := (desired-planar).limit_length((60.0 if planar.dot(carrier_velocity)<0.0 or carrier_velocity.length()<1.0 else 46.0)*delta)
	apply_central_impulse(correction*mass)
