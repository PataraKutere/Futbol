extends MultiMeshInstance3D
## Cosmetic ground-contact shadows. A single transparent draw batch keeps
## the original soft footprint and follows each actual visible athlete.
## No collision, game clock, player motion or saved state is modified.
var roster:Array=[]
var last_positions:PackedVector3Array
var last_visible:PackedInt64Array

func configure(athletes:Array)->void:
	roster=athletes.duplicate()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(1.16,0.84)
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.mesh=plane
	mesh.instance_count=roster.size()
	mesh.visible_instance_count=roster.size()
	mesh.custom_aabb=AABB(Vector3(-40.0,-0.15,-60.0),Vector3(80.0,0.4,120.0))
	multimesh=mesh
	var shade:=ShaderMaterial.new()
	shade.shader=Shader.new()
	shade.shader.code="""shader_type spatial;
	render_mode unshaded, blend_mix, depth_draw_never;
	void fragment(){
		ALBEDO=vec3(0.012,0.026,0.017);
		float r=length(UV-vec2(0.5));
		ALPHA=0.26*(1.0-smoothstep(0.02,0.49,r))+0.30*(1.0-smoothstep(0.04,0.25,r));
	}"""
	material_override=shade
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	last_positions.resize(roster.size())
	last_positions.fill(Vector3.INF)
	last_visible.resize(roster.size())
	last_visible.fill(-1)
	update_shadows()

func _process(_delta:float)->void:
	update_shadows()

func update_shadows()->void:
	if multimesh==null: return
	var count:=0
	for actor in roster:
		if not is_instance_valid(actor) or not actor.is_visible_in_tree() or actor.discipline_dismissed: continue
		var point:Vector3=actor.global_position
		# A header/dive pose can raise the rig, but its contact shadow
		# stays on the pitch, never travels through the air with the body.
		point.y=0.052
		var local:=to_local(point)
		if last_positions[count]!=local or last_visible[count]!=int(actor.get_instance_id()):
			multimesh.set_instance_transform(count,Transform3D(Basis.IDENTITY,local))
			last_positions[count]=local
			last_visible[count]=int(actor.get_instance_id())
		count+=1
	if multimesh.visible_instance_count!=count:
		multimesh.visible_instance_count=count
