extends Node3D
## One lightweight visual facility for the onboarding and real weekly drills.
## No CollisionObject, processing, gameplay state or global settings.
const GoalNet=preload("res://scripts/goal_net.gd")
const WHITE:=Color("#e3e8de")
const MINT:=Color("#62ebbd")
const AMBER:=Color("#ffdb73")
const STEEL:=Color("#526a76")
const DARK:=Color("#243a43")
const TRACK:=Color("#ad8b6a")
static var materials:Dictionary={}
var batches:Dictionary={}
var goal:Node3D
var stage_marks:Node3D
var course_route:Node3D
var mark_material:StandardMaterial3D
var goal_plane:=-14.0
var active_mode:=""
var current_target:=Vector3.ZERO
var route_arrow:MeshInstance3D
var route_ring:MeshInstance3D
var ready_state:=false

static func material(tint:Color,mark:bool=false)->StandardMaterial3D:
	var key:=[tint,mark]
	if not materials.has(key):
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=tint
		mat.roughness=0.89
		if mark:
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		materials[key]=mat
	return materials[key]

static func mesh_node(parent:Node3D,id:String,at:Vector3,mesh:Mesh,tint:Color,mark:bool=false)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name=id
	node.mesh=mesh
	node.material_override=material(tint,mark)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position=at
	return node

static func box(parent:Node3D,id:String,at:Vector3,extent:Vector3,tint:Color,mark:bool=false)->MeshInstance3D:
	var shape:=BoxMesh.new()
	shape.size=extent
	return mesh_node(parent,id,at,shape,tint,mark)

static func pole(parent:Node3D,id:String,at:Vector3,height:float,radius:float,tint:Color,mark:bool=false)->MeshInstance3D:
	var shape:=CylinderMesh.new()
	shape.height=height
	shape.top_radius=radius
	shape.bottom_radius=radius
	shape.radial_segments=12
	return mesh_node(parent,id,at,shape,tint,mark)

# One MultiMesh per palette and shape: low draw calls even for fences and trees.
func batch_box(batch:String,at:Vector3,extent:Vector3,tint:Color,angle:float=0.0)->void:
	var key:=[batch,tint]
	if not batches.has(key): batches[key]=[]
	batches[key].append(Transform3D(Basis(Vector3.UP,angle).scaled_local(extent),at))

func flush_batches()->void:
	for key in batches:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=BoxMesh.new()
		mm.mesh.size=Vector3.ONE
		mm.instance_count=batches[key].size()
		for i in mm.instance_count: mm.set_instance_transform(i,batches[key][i])
		var batch:=MultiMeshInstance3D.new()
		batch.name=key[0]
		batch.multimesh=mm
		batch.material_override=material(key[1])
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
	batches.clear()

static func create(plane:float)->Node3D:
	var facility:Node3D=load("res://scripts/training_facility.gd").new()
	facility.name="TrainingFacility"
	facility.goal_plane=plane
	facility.build()
	return facility

func build()->void:
	var grounds:=PlaneMesh.new()
	grounds.size=Vector2(22,23)
	var lawn:=mesh_node(self,"TrainingTurf",Vector3(0,-0.002,-7.5),grounds,Color.WHITE)
	var turf:=ShaderMaterial.new()
	turf.shader=preload("res://training_turf.gdshader")
	turf.set_shader_parameter("grass",Color("#287648"))
	lawn.material_override=turf
	# Sunken perimeter paving, entirely outside the existing gameplay bounds.
	batch_box("TrainingPerimeter",Vector3(-12.2,-0.09,-7.5),Vector3(2.4,0.15,24),TRACK)
	batch_box("TrainingPerimeter",Vector3(12.2,-0.09,-7.5),Vector3(2.4,0.15,24),TRACK)
	batch_box("TrainingPerimeter",Vector3(0,-0.09,-20.6),Vector3(26.8,0.15,3.2),TRACK)
	batch_box("TrainingPerimeter",Vector3(0,-0.09,5.0),Vector3(26.8,0.15,2.0),TRACK)
	batch_box("TrainingSurround",Vector3(0,-0.20,-10),Vector3(90,0.22,70),Color("#49734b"))
	# Painted boundary stripes (visual only, no physics trigger).
	for x in [-9.0,9.0]: batch_box("TrainingPitchMarkings",Vector3(x,0.009,-7.5),Vector3(0.075,0.009,20.5),WHITE)
	for z in [-17.75,2.75]: batch_box("TrainingPitchMarkings",Vector3(0,0.009,z),Vector3(18.10,0.009,0.075),WHITE)
	# Technical field pitch is enclosed in a modest steel railing and fence.
	for side in [-1,1]:
		for i in range(10):
			batch_box("TrainingFencePosts",Vector3(side*13.7,1.1,-21.0+i*2.7),Vector3(0.10,2.25,0.10),STEEL)
		for y in [0.18,1.10,2.16]:
			batch_box("TrainingFenceRails",Vector3(side*13.7,y,-8.85),Vector3(0.075,0.075,24.6),STEEL)
	for i in range(11):
		batch_box("TrainingFencePosts",Vector3(-13.7+i*2.74,1.1,-21.8),Vector3(0.10,2.25,0.10),STEEL)
	for y in [0.18,1.10,2.16]: batch_box("TrainingFenceRails",Vector3(0,y,-21.8),Vector3(27.4,0.075,0.075),STEEL)
	# Academy changing rooms: glazed band, roof overhang, columns and benches.
	batch_box("AcademyPavilion",Vector3(0,1.5,-26.0),Vector3(16,3.0,3.8),Color("#aeb8b3"))
	batch_box("AcademyBase",Vector3(0,0.35,-24.04),Vector3(16.1,0.7,0.10),DARK)
	batch_box("AcademyRoof",Vector3(0,3.13,-25.95),Vector3(17,0.24,4.5),DARK)
	batch_box("AcademyCanopy",Vector3(0,2.65,-23.75),Vector3(16.6,0.16,1.2),STEEL)
	for x in [-6.0,-3.0,0.0,3.0,6.0]:
		batch_box("AcademyGlass",Vector3(x,1.7,-24.055),Vector3(2.45,1.25,0.08),Color("#335866"))
		batch_box("AcademyFrames",Vector3(x,1.7,-23.99),Vector3(0.06,1.30,0.075),Color("#dbe4df"))
	for x in [-7.5,-2.5,2.5,7.5]: batch_box("AcademyFrames",Vector3(x,1.28,-23.22),Vector3(0.10,2.5,0.10),STEEL)
	for side in [-1,1]:
		batch_box("TrainingBenches",Vector3(side*11.8,0.53,-8),Vector3(0.50,0.10,4.3),Color("#315969"))
		batch_box("TrainingBenches",Vector3(side*12.02,0.82,-8),Vector3(0.12,0.52,4.3),Color("#315969"))
		for z in [-9.6,-6.4]: batch_box("TrainingBenchFrames",Vector3(side*11.8,0.25,z),Vector3(0.40,0.50,0.10),DARK)
	# Small equipment boxes behind perimeter; no obstruction in real course.
	for i in range(3):
		batch_box("TrainingEquipment",Vector3(-11.9,0.33,-14.0+i*0.72),Vector3(0.6,0.66,0.62),Color("#d8a741"))
		batch_box("TrainingEquipment",Vector3(11.9,0.25,-14.0+i*0.65),Vector3(0.65,0.50,0.62),Color("#b5c7c7"))
	flush_batches()
	# Distant tree silhouettes; one cheap instanced leaf mesh and one trunk mesh.
	var leaves:=SphereMesh.new()
	leaves.radius=1.0
	leaves.height=2.0
	leaves.radial_segments=8
	leaves.rings=4
	var crowns:=MultiMesh.new()
	crowns.transform_format=MultiMesh.TRANSFORM_3D
	crowns.mesh=leaves
	crowns.instance_count=12
	var trunks:=MultiMesh.new()
	trunks.transform_format=MultiMesh.TRANSFORM_3D
	trunks.mesh=BoxMesh.new()
	trunks.mesh.size=Vector3.ONE
	trunks.instance_count=12
	for i in 12:
		var x:float=-24.0+i*4.3
		var z:float=-30.0-float(i%3)*1.7
		var height:float=2.8+float(i%4)*0.25
		crowns.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(1.6,height*0.62,1.55)),Vector3(x,height+0.8,z)))
		trunks.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(0.18,height,0.18)),Vector3(x,height*0.50,z)))
	for pair in [["AcademyTrees",crowns,Color("#426950")],["AcademyTrunks",trunks,Color("#645c45")]]:
		var node:=MultiMeshInstance3D.new()
		node.name=pair[0]
		node.multimesh=pair[1]
		node.material_override=material(pair[2])
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	goal=Node3D.new()
	goal.name="TrainingGoal"
	add_child(goal)
	for side in [-1,1]:
		pole(goal,"GoalPost",Vector3(side*3.66,1.22,goal_plane),2.44,0.060,WHITE)
		var support:=pole(goal,"GoalBackSupport",Vector3(side*3.66,2.44,goal_plane-1),2.0,0.038,WHITE)
		support.rotation.x=PI*0.5
	var bar:=pole(goal,"GoalCrossbar",Vector3(0,2.44,goal_plane),7.44,0.060,WHITE)
	bar.rotation.z=PI*0.5
	var net:=GoalNet.create(-1.0)
	net.name="TrainingGoalNet"
	net.position.z=goal_plane+52.5
	goal.add_child(net)
	box(goal,"GoalLine",Vector3(0,0.010,goal_plane),Vector3(7.44,0.009,0.075),WHITE)
	stage_marks=Node3D.new()
	stage_marks.name="TrainingStageMarks"
	add_child(stage_marks)
	course_route=Node3D.new()
	course_route.name="TrainingRoute"
	add_child(course_route)
	var arrow_mesh:=BoxMesh.new()
	arrow_mesh.size=Vector3(0.055,0.010,1)
	route_arrow=mesh_node(course_route,"TrainingDirectionSegment",Vector3.ZERO,arrow_mesh,AMBER,true)
	route_ring=ring(course_route,"TrainingDirectionAnchor",0.23,0.045,MINT)
	course_route.hide()
	set_process(false)

static func ring(parent:Node3D,id:String,radius:float,thickness:float,tint:Color)->MeshInstance3D:
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	for i in range(48):
		var a:=TAU*float(i)/48.0
		var b:=TAU*float(i+1)/48.0
		var r0:=maxf(0.01,radius-thickness)
		var ia:=Vector3(cos(a)*r0,0,sin(a)*r0)
		var ib:=Vector3(cos(b)*r0,0,sin(b)*r0)
		var oa:=Vector3(cos(a)*radius,0,sin(a)*radius)
		var ob:=Vector3(cos(b)*radius,0,sin(b)*radius)
		for point in [ia,ob,oa,ia,ib,ob]:
			vertices.append(point)
			normals.append(Vector3.UP)
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var node:=mesh_node(parent,id,Vector3(0,0.025,0),mesh,tint,true)
	return node

static func goal_target(parent:Node3D,half_width:float,half_height:float,tint:Color=AMBER)->void:
	for x in [-half_width,half_width]:
		box(parent,"TargetSide",Vector3(x,0,0),Vector3(0.075,half_height*2.0,0.08),tint,true)
	for y in [-half_height,half_height]:
		box(parent,"TargetEdge",Vector3(0,y,0),Vector3(half_width*2.0,0.075,0.08),tint,true)

static func passing_gate(parent:Node3D,half_width:float,height:float,tint:Color=AMBER,top:bool=false)->void:
	for x in [-half_width,half_width]:
		pole(parent,"TrainingGatePole",Vector3(x,height*0.5,0),height,0.045,tint,true)
		pole(parent,"TrainingGateFoot",Vector3(x,0.04,0),0.08,0.135,DARK)
		pole(parent,"TrainingGateCap",Vector3(x,height-0.06,0),0.12,0.052,WHITE,true)
	box(parent,"TrainingGateLine",Vector3(0,0.023,0),Vector3(half_width*2.0,0.008,0.115),MINT,true)
	if top: box(parent,"TrainingGateTop",Vector3(0,height,0),Vector3(half_width*2.0,0.065,0.07),tint,true)

func show_route(origin:Vector3,target:Vector3)->void:
	# Thin indicator from current real leg start to its target; purely flat paint.
	var a:=Vector3(origin.x,0.028,origin.z)
	var b:=Vector3(target.x,0.028,target.z)
	var travel:=b-a
	if travel.length()<0.3:
		course_route.hide()
		return
	route_arrow.position=a+travel*0.43
	route_arrow.rotation.y=atan2(travel.x,travel.z)
	route_arrow.scale.z=maxf(0.05,travel.length()*0.70)
	route_ring.position=Vector3(a.x,0.028,a.z)
	current_target=target
	course_route.show()

func mode(requested:String)->void:
	if active_mode==requested: return
	active_mode=requested
	goal.visible=requested in ["shot","creator_shot"]
	course_route.hide()
	for child in stage_marks.get_children():
		stage_marks.remove_child(child)
		child.queue_free()
	if requested=="juggle":
		var circle:=ring(stage_marks,"JuggleCircle",0.95,0.035,WHITE)
		circle.position=Vector3(0.12,0.024,0.35)
	elif requested=="creator_sprint":
		for x in [-0.85,0.85]: box(stage_marks,"SprintLane",Vector3(x,0.021,-4.5),Vector3(0.052,0.008,9.4),WHITE,true)
		for z in [0.0,-3.0,-6.0,-9.0]: box(stage_marks,"SprintDistanceLine",Vector3(0,0.022,z),Vector3(1.7,0.008,0.075),AMBER if z==-9.0 else WHITE,true)
	elif requested=="creator_slalom":
		box(stage_marks,"SlalomAxis",Vector3(0,0.025,-0.5),Vector3(6.6,0.008,0.045),WHITE,true)
		for x in [-2.85,-1.35,1.35,2.85]:
			box(stage_marks,"SlalomTargetEdge",Vector3(x,0.028,-1.5),Vector3(0.05,0.008,2.5),MINT,true)
	elif requested in ["creator_pass","creator_shot","pass","shot","dribble"]:
		var circle:=ring(stage_marks,"BallReleaseCircle",0.52,0.035,WHITE)
		circle.position.z=-0.5 if requested.begins_with("creator") else 0.0

# Single light, original sky colors, no volumetrics/extra shadows/SS effects.
static func style_environment(env:Environment,light:DirectionalLight3D)->void:
	var sky:=Sky.new()
	sky.radiance_size=Sky.RADIANCE_SIZE_32
	var gradient:=ProceduralSkyMaterial.new()
	gradient.sky_top_color=Color("#639ac7")
	gradient.sky_horizon_color=Color("#c6d7e2")
	gradient.ground_bottom_color=Color("#7b967c")
	gradient.ground_horizon_color=Color("#a9bfc1")
	gradient.sun_angle_max=11.0
	sky.sky_material=gradient
	env.background_mode=Environment.BG_SKY
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#e1e8ee")
	env.ambient_light_energy=0.72
	env.ambient_light_sky_contribution=0.0
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.glow_enabled=false
	light.rotation_degrees=Vector3(-49,135,0)
	light.light_color=Color("#fff2d8")
	light.light_energy=1.20
	light.shadow_enabled=false

static func contact_shadow(parent:Node3D,radius:Vector2)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name="TrainingContactShadow"
	var mesh:=PlaneMesh.new()
	mesh.size=radius*2.0
	node.mesh=mesh
	var shader:=Shader.new()
	shader.code="shader_type spatial; render_mode unshaded,blend_mix,depth_draw_never,cull_disabled; void fragment(){float edge=length((UV-vec2(0.5))*2.0); ALBEDO=vec3(0.035,0.07,0.035); ALPHA=(1.0-smoothstep(0.0,1.0,edge))*0.42;}"
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position.y=0.016
	return node
