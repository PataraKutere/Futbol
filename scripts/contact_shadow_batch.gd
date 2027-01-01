extends MultiMeshInstance3D
## Cosmetic ground-contact shadows. A single transparent draw batch keeps
## the original soft footprint and follows each actual visible athlete.
## No collision, game clock, player motion or saved state is modified.
var roster:Array=[]
var last_positions:PackedVector3Array
var last_visible:PackedInt64Array
# 3D MultiMesh row-major affine matrices; the basis is always identity.
# Cache a fixed GPU buffer of 12 floats/visible slot and upload once.
var transform_buffer:=PackedFloat32Array()
var matrix_uploads:=0
var individual_writes_avoided:=0
# 1.5 mm movement cannot alter a shadow pixel at broadcast distances.
# Keep the last submitted world-local position (not a fabricated sample).
const MIN_SHADOW_MOTION_SQ:=0.00000225
static var shared_plane:PlaneMesh
static var shared_shade:ShaderMaterial

func configure(athletes:Array)->void:
	# Godot Arrays are reference types; keep the live match slots.
	# Substitutions replace a slot in place. A copied array would keep
	# drawing a benched player's shadow and omit the replacement.
	roster=athletes
	if shared_plane==null:
		shared_plane=PlaneMesh.new()
		shared_plane.size=Vector2(1.16,0.84)
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.mesh=shared_plane
	mesh.instance_count=roster.size()
	mesh.visible_instance_count=roster.size()
	mesh.custom_aabb=AABB(Vector3(-40.0,-0.15,-60.0),Vector3(80.0,0.4,120.0))
	multimesh=mesh
	if shared_shade==null:
		shared_shade=ShaderMaterial.new()
		shared_shade.shader=Shader.new()
		shared_shade.shader.code="""shader_type spatial;
		render_mode unshaded, blend_mix, depth_draw_never;
		void fragment(){
			ALBEDO=vec3(0.012,0.026,0.017);
			float r=length(UV-vec2(0.5));
			// Broad soft ambient occlusion with smaller dense contact pad.
			// One existing plane, no extra transparency or shadows.
			ALPHA=0.22*(1.0-smoothstep(0.02,0.49,r))+0.35*(1.0-smoothstep(0.025,0.20,r));
		}"""
	material_override=shared_shade
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reset_matrix_cache(roster.size())
	update_shadows()

func reset_matrix_cache(count:int)->void:
	last_positions.resize(count)
	last_positions.fill(Vector3.INF)
	last_visible.resize(count)
	last_visible.fill(-1)
	transform_buffer.resize(count*12)
	transform_buffer.fill(0.0)
	for i in count:
		var offset:=i*12
		transform_buffer[offset]=1.0
		transform_buffer[offset+5]=1.0
		transform_buffer[offset+10]=1.0

func _process(_delta:float)->void:
	update_shadows()

func update_shadows()->void:
	if multimesh==null: return
	if multimesh.instance_count!=roster.size():
		multimesh.instance_count=roster.size()
		reset_matrix_cache(roster.size())
	var count:=0
	var changed:=0
	# Do the native transform inverse once, not a Node3D.to_local call
	# for every shadow. Each point still uses the current actor transform.
	var inverse:=global_transform.affine_inverse()
	for actor in roster:
		if not is_instance_valid(actor) or not actor.is_visible_in_tree() or actor.discipline_dismissed: continue
		var point:Vector3=actor.global_position
		# A header/dive pose can raise the rig, but its contact shadow
		# stays on the pitch, never travels through the air with the body.
		point.y=0.052
		var local:=inverse*point
		var actor_id:=int(actor.get_instance_id())
		if last_visible[count]!=actor_id or not last_positions[count].is_finite() or last_positions[count].distance_squared_to(local)>MIN_SHADOW_MOTION_SQ:
			var offset:=count*12
			transform_buffer[offset+3]=local.x
			transform_buffer[offset+7]=local.y
			transform_buffer[offset+11]=local.z
			last_positions[count]=local
			last_visible[count]=actor_id
			changed+=1
		count+=1
	if changed>0:
		# One RenderingServer update for the whole 22x12-float buffer.
		multimesh.buffer=transform_buffer
		matrix_uploads+=1
		individual_writes_avoided+=maxi(0,changed-1)
	if multimesh.visible_instance_count!=count:
		multimesh.visible_instance_count=count
