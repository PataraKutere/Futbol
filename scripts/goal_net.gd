extends Node3D
## Four visual-only surfaces per goal. Filtered rope coverage stays stable
## when individual strands are smaller than one pixel; no collision changes.
const NET_SHADER="""
shader_type spatial;
render_mode cull_disabled,blend_mix,depth_draw_never;
uniform vec2 cells=vec2(20.0,7.0);
uniform vec2 duty=vec2(0.049,0.053);
// Instance data preserves shared materials and the existing eight draw calls.
// Motion is cosmetic, with fixed attachments at the frame edges.
instance uniform vec2 impact_center=vec2(0.0);
instance uniform float impact_age=0.0;
instance uniform float impact_amplitude=0.0;
instance uniform float impact_sign=1.0;
instance uniform vec2 panel_size=vec2(1.0);
void vertex(){
	if(impact_amplitude>0.0){
	vec2 edge=clamp(vec2(1.0)-abs(VERTEX.xy)*2.0/panel_size,vec2(0.0),vec2(1.0));
	float anchor=smoothstep(0.0,0.25,min(edge.x,edge.y));
	float distance_to_impact=length(VERTEX.xy-impact_center);
	float lag=distance_to_impact*0.105;
	float t=max(0.0,impact_age-lag);
	float wave=sin(t*17.0)*exp(-t*5.2)*exp(-distance_to_impact*1.25)*step(lag,impact_age);
	VERTEX.z+=impact_sign*impact_amplitude*anchor*wave;
	}
}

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
	// Rope intersections are slightly more opaque; real stadium lights
	// illuminate the strands, with only a restrained base reflectance.
	float coverage=1.0-(1.0-a)*(1.0-b);
	ALBEDO=vec3(0.79,0.82,0.80);
	EMISSION=vec3(0.075,0.081,0.078);
	ROUGHNESS=0.92;
	SPECULAR=0.14;
	ALPHA=coverage*0.86;
}
"""

# A single short-lived effect; idle nets perform no per-frame CPU updates.
var active_panel:MeshInstance3D
var age:=0.0
var delay:=0.0
var impact_event_count:=0
const DURATION:=1.15

func _ready()->void:
	set_process(false)

func clear_impact()->void:
	if is_instance_valid(active_panel):
		active_panel.set_instance_shader_parameter("impact_amplitude",0.0)
	active_panel=null
	age=0.0
	delay=0.0
	set_process(false)

# Called only once after the authoritative goal-line decision. The ball is
# moved to kickoff by the rules, so project its measured incoming trajectory
# onto the first net surface purely for presentation. Never move a live ball.
func goal_crossing(origin:Vector3,velocity:Vector3)->bool:
	var side:float=get_meta("goal_net_side",0.0)
	if side==0.0 or velocity.z*side<=0.15 or origin.z*side<52.5: return false
	var earliest:=INF
	var chosen:MeshInstance3D
	var center:=Vector2.ZERO
	var outward:=1.0
	for piece in get_children():
		var panel:=piece as MeshInstance3D
		if panel==null: continue
		var local_origin:=panel.to_local(origin)
		var local_dir:=panel.global_basis.inverse()*velocity
		if absf(local_dir.z)<0.01: continue
		var t:float=-local_origin.z/local_dir.z
		if t<0.0 or t>0.65 or t>=earliest: continue
		var point:Vector3=local_origin+local_dir*t
		var size:Vector2=panel.mesh.size
		if absf(point.x)>size.x*0.5 or absf(point.y)>size.y*0.5: continue
		earliest=t
		chosen=panel
		center=Vector2(point.x,point.y)
		outward=signf(local_dir.z)
	if chosen==null: return false
	clear_impact()
	active_panel=chosen
	delay=earliest
	age=0.0
	active_panel.set_instance_shader_parameter("impact_center",center)
	active_panel.set_instance_shader_parameter("impact_sign",outward)
	active_panel.set_instance_shader_parameter("impact_age",0.0)
	active_panel.set_instance_shader_parameter("impact_amplitude",clampf(velocity.length()*0.016,0.09,0.43))
	impact_event_count+=1
	set_process(true)
	return true

func _process(delta:float)->void:
	if not is_instance_valid(active_panel):
		clear_impact()
		return
	age+=delta
	var elapsed:=age-delay
	if elapsed>=DURATION:
		clear_impact()
	else:
		active_panel.set_instance_shader_parameter("impact_age",maxf(0.0,elapsed))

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
	mesh.subdivide_width=clampi(roundi(size.x*3.0),6,24)
	mesh.subdivide_depth=clampi(roundi(size.y*3.0),6,12)
	net.mesh=mesh
	net.position=at
	net.rotation=rotation
	net.material_override=material_for(size,cells)
	net.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	net.extra_cull_margin=0.45
	net.set_instance_shader_parameter("panel_size",size)
	holder.add_child(net)

static func create(side:float) -> Node3D:
	var holder:=new()
	holder.name="GoalNet"
	holder.set_meta("goal_net_side",side)
	var z:=side*52.5
	plane(holder,Vector3(0,1.22,z+2.0*side),Vector2(7.32,2.44),Vector3.ZERO,Vector2(20,7))
	for x in [-3.66,3.66]:
		plane(holder,Vector3(x,1.22,z+side),Vector2(2.0,2.44),Vector3(0,PI*0.5,0),Vector2(6,7))
	plane(holder,Vector3(0,2.44,z+side),Vector2(7.32,2.0),Vector3(-PI*0.5,0,0),Vector2(20,6))
	return holder
