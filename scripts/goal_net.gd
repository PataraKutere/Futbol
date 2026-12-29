extends RefCounted
## Four visual-only surfaces per goal. Filtered rope coverage stays stable
## when individual strands are smaller than one pixel; no collision changes.
const NET_SHADER="""
shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never;
uniform vec2 cells=vec2(20.0,7.0);
uniform vec2 duty=vec2(0.049,0.053);

// Integral of periodic rope coverage, giving the correct average when
// a screen pixel covers part of a strand or multiple grid cells.
float rope_integral(float x,float width){
	return floor(x)*width+clamp(fract(x)-0.5+width*0.5,0.0,width);
}
float rope(float x,float width,float footprint){
	float f=max(footprint,0.00005);
	return clamp((rope_integral(x+f*0.5,width)-rope_integral(x-f*0.5,width))/f,0.0,1.0);
}
void fragment(){
	vec2 q=UV*cells+vec2(0.5);
	vec2 footprint=fwidth(q);
	float a=rope(q.x,duty.x,footprint.x);
	float b=rope(q.y,duty.y,footprint.y);
	ALBEDO=vec3(0.80,0.85,0.82);
	ALPHA=(1.0-(1.0-a)*(1.0-b))*0.88;
}
"""

static var shared_shader:Shader
static var shared_materials:Dictionary={}

static func material_for(size:Vector2,cells:Vector2) -> ShaderMaterial:
	var key:=[size,cells]
	if not shared_materials.has(key):
		if shared_shader==null:
			shared_shader=Shader.new()
			shared_shader.code=NET_SHADER
		var material:=ShaderMaterial.new()
		material.shader=shared_shader
		material.set_shader_parameter("cells",cells)
		material.set_shader_parameter("duty",Vector2(0.018,0.018)*cells/size)
		shared_materials[key]=material
	return shared_materials[key]

static func plane(holder:Node3D,at:Vector3,size:Vector2,rotation:Vector3,cells:Vector2) -> void:
	var net:=MeshInstance3D.new()
	var mesh:=QuadMesh.new()
	mesh.size=size
	net.mesh=mesh
	net.position=at
	net.rotation=rotation
	net.material_override=material_for(size,cells)
	net.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(net)

static func create(side:float) -> Node3D:
	var holder:=Node3D.new()
	holder.name="GoalNet"
	holder.set_meta("goal_net_side",side)
	var z:=side*52.5
	plane(holder,Vector3(0,1.22,z+2.0*side),Vector2(7.32,2.44),Vector3.ZERO,Vector2(20,7))
	for x in [-3.66,3.66]:
		plane(holder,Vector3(x,1.22,z+side),Vector2(2.0,2.44),Vector3(0,PI*0.5,0),Vector2(6,7))
	plane(holder,Vector3(0,2.44,z+side),Vector2(7.32,2.0),Vector3(-PI*0.5,0,0),Vector2(20,6))
	return holder
