extends RefCounted
# Original procedural scalp shells and facial colors fitted to the existing
# CC0 athlete mesh. No foreign portraits, extra skeleton, or texture downloads.
# The three hair meshes are shared by every athlete and follow the head bone.
const HEAD_REST := Vector3(0.0,1.52,0.0)
static var hair_cache: Dictionary = {}
static var hair_materials: Dictionary = {}
static var skin_materials: Dictionary = {}
static var apparel_materials: Dictionary = {}
static var face_shader: Shader
static var apparel_shader: Shader

# Stable cosmetic choices only. Do not alter the simulated player's attributes,
# capsule, contact coordinates, skeleton dimensions or save data.
static func ai_hair(number:int,side:int) -> int:
	return [0,1,2,0,1,0,2,3][posmod(number*3+side*5,8)]

static func ai_face(number:int,side:int) -> int:
	return posmod(number*7+side*2,3)

static func scalp_distance(p:Vector3,style:int) -> float:
	var front:=1.0-smoothstep(-0.145,-0.035,p.z)
	var ear:=smoothstep(0.050,0.076,absf(p.x))*(1.0-smoothstep(-0.022,0.025,p.z))
	var hairline:=1.626+front*(0.089 if style==0 else 0.078)+ear*0.084
	if style==1:
		hairline+=front*0.007*sin(p.x*26.0)
	if style==2:
		hairline+=front*0.003*sin(p.x*73.0)
	return p.y-hairline

static func _edge(a:Vector3,an:Vector3,b:Vector3,bn:Vector3,da:float,db:float) -> Array:
	var t:=clampf(da/(da-db),0.0,1.0)
	return [a.lerp(b,t),an.lerp(bn,t).normalized()]

static func _hair_vertex(st:SurfaceTool,p:Vector3,n:Vector3,style:int) -> void:
	var d:=scalp_distance(p,style)
	var fade:=smoothstep(0.0,0.025,d)
	var top:=smoothstep(1.68,1.77,p.y)
	var wave:=0.5+0.5*sin(p.x*160.0+p.z*93.0+sin(p.x*48.0))
	var lift:=0.004+0.003*top
	match style:
		1:
			# Swept, rising forelock; exact scalp outline remains intact.
			var fore:=1.0-smoothstep(-0.14,-0.045,p.z)
			lift=0.005+top*(0.009+fore*0.014)*(0.85+0.15*sin(p.x*38.0))
		2:
			# Compact textured waves rather than floating oval lumps.
			lift=0.006+top*(0.010+0.006*wave)
	var offset:=0.001+lift*fade
	var shade:=clampf(0.68+0.23*fade+0.08*wave,0.0,1.0)
	st.set_normal(n)
	st.set_color(Color(shade,shade,shade))
	st.add_vertex(p+offset*n-HEAD_REST)

# Clip the ACTUAL skin triangles at a curved forehead/temple/nape line. This
# avoids the previous disconnected oversized ellipsoids and fits every face.
static func scalp_mesh(body:Mesh,style:int) -> ArrayMesh:
	if hair_cache.has(style): return hair_cache[style]
	var arrays:Array=[]
	for i in body.get_surface_count():
		if body.surface_get_material(i).resource_name=="skin":
			arrays=body.surface_get_arrays(i)
			break
	if arrays.is_empty(): return null
	var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,indices.size(),3):
		var pts:Array[Vector3]=[positions[indices[i]],positions[indices[i+1]],positions[indices[i+2]]]
		var ns:Array[Vector3]=[normals[indices[i]],normals[indices[i+1]],normals[indices[i+2]]]
		if maxf(pts[0].y,maxf(pts[1].y,pts[2].y))<1.60: continue
		var ds:Array[float]=[scalp_distance(pts[0],style),scalp_distance(pts[1],style),scalp_distance(pts[2],style)]
		var poly:Array[Array]=[]
		for k in range(3):
			var next: int=(k+1)%3
			if ds[k]>=0.0: poly.append([pts[k],ns[k]])
			if (ds[k]>=0.0)!=(ds[next]>=0.0):
				poly.append(_edge(pts[k],ns[k],pts[next],ns[next],ds[k],ds[next]))
		for k in range(1,poly.size()-1):
			var a:Vector3=poly[0][0]
			var b:Vector3=poly[k][0]
			var c:Vector3=poly[k+1][0]
			if (b-a).cross(c-a).length_squared()<0.000000000001: continue
			for vertex in [poly[0],poly[k],poly[k+1]]:
				_hair_vertex(st,vertex[0],vertex[1],style)
	st.index()
	var mesh:=st.commit()
	mesh.resource_name="Scalp_%d"%style
	hair_cache[style]=mesh
	return mesh

static func add_hair(head:BoneAttachment3D,body:Mesh,style:int,tint:Color) -> MeshInstance3D:
	if style==3: return null
	style=clampi(style,0,2)
	var scalp:=scalp_mesh(body,style)
	if scalp==null: return null
	var instance:=MeshInstance3D.new()
	instance.name="FittedHair"
	instance.mesh=scalp
	if not hair_materials.has(tint):
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=tint
		mat.vertex_color_use_as_albedo=true
		mat.roughness=0.82
		hair_materials[tint]=mat
	instance.material_override=hair_materials[tint]
	# Hair already follows the body shadow; don't submit a second shadow mesh.
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(instance)
	return instance

static func skin(skin_tint:Color,hair_tint:Color,stubble:float) -> ShaderMaterial:
	var key:=[skin_tint,hair_tint,stubble]
	if skin_materials.has(key): return skin_materials[key]
	if not face_shader:
		face_shader=Shader.new()
		face_shader.code="""shader_type spatial;
uniform vec4 skin_tint:source_color;
uniform vec4 brow_tint:source_color;
uniform float stubble;
varying vec3 local;
void vertex(){local=VERTEX;}
float oval(vec2 p,vec2 size,float edge){
	float d=length(p/size);
	return 1.0-smoothstep(1.0-edge,1.0+edge,d);
}
void fragment(){
	ALBEDO=skin_tint.rgb;
	ROUGHNESS=0.83;
	// Features follow the model's actual CC0 brow, eye and lip geometry. No
	// extra facial draw surface. Fade tiny detail at broadcast distances.
	if(local.y>1.54 && local.z < -0.083){
		float x=abs(local.x);
		float front=1.0-smoothstep(-0.142,-0.086,local.z);
		float detail=1.0-smoothstep(0.002,0.008,max(fwidth(local.x),fwidth(local.y)));
		float eye=oval(vec2(x-0.031,local.y-1.666),vec2(0.016,0.0048),0.37)*front*detail;
		float iris=oval(vec2(x-0.031,local.y-1.666),vec2(0.0053,0.0054),0.30);
		ALBEDO=mix(ALBEDO,mix(vec3(0.57,0.58,0.56),vec3(0.036,0.027,0.019),iris),eye*0.93);
		float brow=oval(vec2(x-0.033,local.y-1.680-(0.030-x)*0.11),vec2(0.019,0.0034),0.55)*front*detail;
		ALBEDO=mix(ALBEDO,brow_tint.rgb,brow*0.72);
		float lips=oval(vec2(local.x,local.y-1.598),vec2(0.023,0.005),0.62)*front*detail;
		ALBEDO=mix(ALBEDO,skin_tint.rgb*vec3(0.83,0.61,0.62),lips*0.60);
		float beard=smoothstep(1.548,1.57,local.y)*(1.0-smoothstep(1.585,1.615,local.y));
		ALBEDO=mix(ALBEDO,mix(skin_tint.rgb,brow_tint.rgb,0.39),beard*front*stubble);
	}
}"""
	var mat:=ShaderMaterial.new()
	mat.shader=face_shader
	mat.set_shader_parameter("skin_tint",skin_tint)
	mat.set_shader_parameter("brow_tint",hair_tint)
	mat.set_shader_parameter("stubble",stubble)
	skin_materials[key]=mat
	return mat

# Subtle fabric structure and hems on the existing weighted shorts/socks.
# No added panels/polygons or extra layer. All same-color materials cached.
static func apparel(tint:Color,kind:int) -> ShaderMaterial:
	var key:=[tint,kind]
	if apparel_materials.has(key): return apparel_materials[key]
	if not apparel_shader:
		apparel_shader=Shader.new()
		apparel_shader.code="""shader_type spatial;
uniform vec4 tint:source_color;
uniform int kind;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	float hem=0.0;
	float panel=0.0;
	if(kind==0){
		hem=1.0-smoothstep(0.003,0.009,abs(local.y-0.692));
		panel=smoothstep(0.127,0.160,abs(local.x));
	}else{
		hem=1.0-smoothstep(0.003,0.009,abs(local.y-0.345));
		panel=smoothstep(0.014,0.038,abs(local.z))*0.3;
	}
	ALBEDO=tint.rgb*(0.94+0.07*panel);
	ALBEDO=mix(ALBEDO,clamp(tint.rgb*1.25+vec3(0.025),vec3(0.0),vec3(1.0)),hem*0.66);
	ROUGHNESS=0.87;
}"""
	var material:=ShaderMaterial.new()
	material.shader=apparel_shader
	material.set_shader_parameter("tint",tint)
	material.set_shader_parameter("kind",kind)
	apparel_materials[key]=material
	return material
