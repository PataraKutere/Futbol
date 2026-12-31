extends MultiMeshInstance3D
## One shared visual-only batch, maximum four short-lived ground scuffs.
## No physics bodies, no particles emitted during idle or ball-less fake events.
const CAPACITY:=4
const LIFETIME:=0.32
var ages:Array[float]=[]
var spots:Array[Transform3D]=[]
var cursor:=0
var contacts:=0
func _ready()->void:
	name="TurfContactFeedback"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var model:=PlaneMesh.new()
	model.size=Vector2(0.21,0.38)
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo=true
	material.albedo_color=Color.WHITE
	material_override=material
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=model
	mm.instance_count=CAPACITY
	multimesh=mm
	for i in CAPACITY:
		ages.append(0.0)
		spots.append(Transform3D.IDENTITY)
		mm.set_instance_color(i,Color(0.14,0.20,0.10,0.0))
	visible=false

func strike(position:Vector3,facing:Vector3,amount:float)->void:
	if amount<0.25 or not is_instance_valid(multimesh): return
	var point:=Vector3(position.x,0.012,position.z)
	if absf(point.x)>33.8 or absf(point.z)>52.3: return
	var yaw:=atan2(facing.x,facing.z)
	var base:=Basis(Vector3.UP,yaw).scaled(Vector3(lerpf(0.75,1.0,amount),1.0,lerpf(0.8,1.5,amount)))
	spots[cursor]=Transform3D(base,point)
	ages[cursor]=LIFETIME
	multimesh.set_instance_transform(cursor,spots[cursor])
	multimesh.set_instance_color(cursor,Color(0.13,0.20,0.09,0.13))
	cursor=(cursor+1)%CAPACITY
	contacts+=1
	visible=true

func _process(delta:float)->void:
	if not visible: return
	var any:=false
	for i in CAPACITY:
		if ages[i]<=0.0: continue
		ages[i]=maxf(0.0,ages[i]-delta)
		var alpha:=0.13*smoothstep(0.0,LIFETIME,ages[i])
		multimesh.set_instance_color(i,Color(0.13,0.20,0.09,alpha))
		any=any or ages[i]>0.0
	visible=any

func clear_feedback()->void:
	for i in CAPACITY:
		ages[i]=0.0
		multimesh.set_instance_color(i,Color(0.13,0.20,0.09,0.0))
	visible=false
