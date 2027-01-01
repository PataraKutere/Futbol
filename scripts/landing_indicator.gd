extends Node3D
# Fixed-size integration and one reusable unshaded mesh; no per-frame allocations
# of geometry. Forecast uses the same gravity, spin decay and drag as Football.
const Football=preload("res://scripts/football.gd")
const Delivery=preload("res://scripts/delivery_engine.gd")
var ring:MeshInstance3D
var material:StandardMaterial3D
var forecast_time:=0.0
var sample_delay:=0.0
var last_restart_spot:=Vector3.INF
var last_restart_velocity:=Vector3.INF

static func predict(origin:Vector3,velocity:Vector3,spin:float) -> Dictionary:
	var p:=origin
	var v:=velocity
	var dt:=1.0/60.0
	var damping:float=float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1))
	var t:=0.0
	if p.y<=Football.RADIUS+0.055 and v.y<=0.8:
		return {"point":Vector3(p.x,0,p.z),"seconds":0.0}
	for i in range(240):
		v=Delivery.flight_step(v,spin,dt,damping,true)
		spin=move_toward(spin,0,dt*1.8)
		var before:=p
		p+=v*dt
		t+=dt
		if p.y<=Football.RADIUS and v.y<0.0:
			var a:=Delivery.ground_fraction(before,p)
			var hit:=before.lerp(p,a)
			return {"point":Vector3(hit.x,0,hit.z),"seconds":t-dt+dt*a}
	return {"point":Vector3(p.x,0,p.z),"seconds":t}

func _ready() -> void:
	ring=MeshInstance3D.new()
	var torus:=TorusMesh.new()
	torus.inner_radius=0.85
	torus.outer_radius=1.0
	torus.rings=24
	torus.ring_segments=6
	ring.mesh=torus
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color=Color(1.0,0.84,0.22,0.82)
	ring.material_override=material
	add_child(ring)
	hide()

func update_ball(ball:RigidBody3D,dt:float) -> void:
	last_restart_spot=Vector3.INF
	last_restart_velocity=Vector3.INF
	if ball.freeze or (ball.position.y<0.30 and ball.linear_velocity.y<1.25):
		hide()
		sample_delay=0.0
		return
	sample_delay-=dt
	if sample_delay<=0.0:
		sample_delay=0.09
		var estimate:=predict(ball.position,ball.linear_velocity,ball.spin)
		forecast_time=estimate.seconds
		var point:Vector3=estimate.point
		if forecast_time<0.06 or absf(point.x)>34.0 or absf(point.z)>52.5:
			hide()
			return
		position=point+Vector3.UP*0.045
		show()
	else:
		forecast_time=maxf(0.0,forecast_time-dt)
	var radius:=lerpf(0.44,2.35,smoothstep(0.05,2.1,forecast_time))
	scale=Vector3(radius,0.025,radius)
	material.albedo_color=Color(1.0,0.84,0.22,lerpf(0.95,0.56,smoothstep(0.1,2.1,forecast_time)))

func show_restart(point:Vector3) -> void:
	position=Vector3(point.x,0.045,point.z)
	scale=Vector3(0.66,0.025,0.66)
	material.albedo_color=Color(0.32,0.83,1.0,0.82)
	show()

func show_restart_target(spot:Vector3,velocity:Vector3) -> void:
	if visible and last_restart_spot.is_equal_approx(spot) and last_restart_velocity.is_equal_approx(velocity):
		return
	last_restart_spot=spot
	last_restart_velocity=velocity
	if velocity.y<=1.25:
		show_restart(spot)
		return
	var target:=predict(spot,velocity,0.0)
	var point:Vector3=target.point
	if absf(point.x)>34.0 or absf(point.z)>52.5:
		show_restart(spot)
		return
	show_restart(point)
	scale=Vector3(1.25,0.025,1.25)

# Named ground-pass reception: a small mint ring is the actual destination,
# not a new target pick or a guarantee of possessing the ball.
func show_receive(point:Vector3,seconds:float)->void:
	position=Vector3(point.x,0.045,point.z)
	var radius:=lerpf(0.40,0.74,smoothstep(0.05,1.7,seconds))
	scale=Vector3(radius,0.025,radius)
	# Time-to-meet is visible through contraction and a brighter rim
	# near contact, without another overlay, mesh or physical marker.
	material.albedo_color=Color(0.35,0.92,0.72,lerpf(0.96,0.60,smoothstep(0.08,1.7,seconds)))
	show()
