extends Node3D
## A single pooled MultiMesh flight guide. Preview and release share one immutable
## shot plan, and the preview integrates the same gravity/drag/Magnus coefficients.
const Football=preload("res://scripts/football.gd")
const Delivery=preload("res://scripts/delivery_engine.gd")
const DOT_COUNT:=40
var dots:MultiMeshInstance3D
var material:StandardMaterial3D
var last_origin:=Vector3.INF
var last_velocity:=Vector3.INF
var last_spin:=INF
var endpoint:=Vector3.ZERO
var point_count:=0

static func plan(spot:Vector3,base_direction:Vector3,yaw:float,power:float,contact:Vector2,style:String,team:int,kind:String,foot:int=1) -> Dictionary:
	var heading:=Vector3(base_direction.x,0,base_direction.z).normalized().rotated(Vector3.UP,yaw)
	if heading.length_squared()<0.01:
		heading=Vector3(0,0,-1 if team==0 else 1)
	var charge:=clampf(power,0.20,1.0)
	var touch:=contact.limit_length(1.0)
	var strength:=lerpf(9.0,23.0,charge)
	var lift:=0.30
	var spin:=0.0
	match style:
		"PLASE":
			strength=lerpf(12.0,26.0,charge)
			lift=2.8+2.6*charge
			spin=3.6 if foot==1 else -3.6
		"GÜÇLÜ":
			strength=lerpf(15.0,29.0,charge)
			lift=1.0+2.5*charge
		"ORTA":
			strength=lerpf(12.0,27.0,charge)
			lift=4.5+4.2*charge
		_:
			lift=0.20
	# Positive contact Y is the lower half of the ball; top contact flattens.
	# Horizontal contact is signed Magnus spin, not a fake directional offset.
	lift=clampf(lift+touch.y*(2.3 if style=="YERDEN" else 3.35),0.03,10.5)
	spin=clampf(spin+touch.x*8.8,-9.0,9.0)
	strength=clampf(strength*(1.0-0.06*touch.length()),5.0,29.0)
	var side:float=-1.0 if team==0 else 1.0
	var goal_time:float=(side*52.5-spot.z)/heading.z if absf(heading.z)>0.001 else -1.0
	var goal_x:float=spot.x+heading.x*goal_time
	var shooting:bool=kind!="Korner" and style!="ORTA" and goal_time>0.0 and goal_time<35.0 and absf(goal_x)<8.0
	var vel:=heading*strength+Vector3.UP*lift
	return {"aim":spot+heading*maxf(12.0,minf(34.0,strength*1.1)),"power":strength,"lift":lift,"spin":spin,"velocity":vel,"direction":heading,"kind":"shot" if shooting else "pass"}

static func forecast(origin:Vector3,velocity:Vector3,spin:float) -> Dictionary:
	var points:PackedVector3Array=[origin]
	var sample_times:PackedFloat32Array=[0.0]
	var p:=origin
	var v:=velocity.limit_length(Football.MAX_SPEED)
	var dt:=1.0/60.0
	var damping:float=float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1))
	var airborne:=origin.y>Football.RADIUS+0.055 or v.y>0.8
	var elapsed:=0.0
	var previous:=p
	for i in range(240):
		previous=p
		var flat_v:=Vector3(v.x,0,v.z)
		if airborne:
			flat_v=Delivery.planar_step(flat_v,false,spin,dt)
			v=Vector3(flat_v.x,v.y-9.8*dt,flat_v.z).limit_length(Football.MAX_SPEED)
		else:
			flat_v=Delivery.planar_step(flat_v,true,spin,dt)
			v=Vector3(flat_v.x,0,flat_v.z)
		spin=move_toward(spin,0,dt*1.8)
		# RigidBody3D uses COMBINE mode: default world damping remains with linear_damp=0.
		v*=maxf(0.0,1.0-damping*dt)
		p+=v*dt
		elapsed+=dt
		if airborne and p.y<=Football.RADIUS and v.y<0:
			var frac:=clampf((previous.y-Football.RADIUS)/maxf(0.00001,previous.y-p.y),0.0,1.0)
			p=previous.lerp(p,frac)
			elapsed-=dt*(1.0-frac)
			break
		if not airborne:
			p.y=Football.RADIUS
		if absf(p.x)>34.2 or absf(p.z)>52.7 or (not airborne and (flat_v.length()<0.2 or elapsed>=2.5)):
			break
		if i%6==5 and points.size()<DOT_COUNT-1:
			points.append(p)
			sample_times.append(elapsed)
	points.append(p)
	sample_times.append(elapsed)
	return {"points":points,"sample_times":sample_times,"endpoint":p,"seconds":elapsed,"airborne":airborne}

func _ready() -> void:
	dots=MultiMeshInstance3D.new()
	var sphere:=SphereMesh.new()
	sphere.radius=0.065
	sphere.height=0.13
	sphere.radial_segments=8
	sphere.rings=4
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.mesh=sphere
	mesh.instance_count=DOT_COUNT
	mesh.visible_instance_count=0
	dots.multimesh=mesh
	dots.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=Color("#6de5ff")
	dots.material_override=material
	add_child(dots)
	hide()

func update_path(origin:Vector3,velocity:Vector3,spin:float) -> void:
	if visible and last_origin.is_equal_approx(origin) and last_velocity.is_equal_approx(velocity) and is_equal_approx(last_spin,spin):
		return
	last_origin=origin
	last_velocity=velocity
	last_spin=spin
	var prediction:=forecast(origin,velocity,spin)
	var points:PackedVector3Array=prediction.points
	endpoint=prediction.endpoint
	point_count=mini(points.size(),DOT_COUNT)
	for i in range(point_count):
		var at:=points[i]
		at.y=maxf(at.y,0.1)
		dots.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
	dots.multimesh.visible_instance_count=point_count
	show()

func clear_path() -> void:
	hide()
	if is_instance_valid(dots): dots.multimesh.visible_instance_count=0
	point_count=0
