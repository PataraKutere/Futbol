extends RefCounted
# Original procedural scalp shells and facial colors fitted to the existing
# CC0 athlete mesh. No foreign portraits, extra skeleton, or texture downloads.
# All scalp variants are shared by every athlete and follow the head bone.
const HEAD_REST := Vector3(0.0,1.52,0.0)
static var hair_cache: Dictionary = {}
static var face_mesh_cache: Dictionary = {}
static var body_mesh_cache: Dictionary = {}
static var detail_face_cache: Dictionary = {}
static var detail_body_cache: Dictionary = {}
static var hair_materials: Dictionary = {}
static var skin_materials: Dictionary = {}
const MAX_SKIN_MATERIALS:=96
static var apparel_materials: Dictionary = {}
static var face_shader: Shader
static var apparel_shader: Shader
static var hair_shader: Shader
static var boot_shader: Shader
static var boot_materials: Dictionary = {}

# Stable cosmetic choices only. Do not alter the simulated player's attributes,
# capsule, contact coordinates, skeleton dimensions or save data.
# Match NPCs share the original body and three scalp meshes. All eight
# authored customization styles remain available to the career player.
static func ai_hair(number:int,side:int) -> int:
	return [0,1,2,0,1,0,2,3][posmod(number*3+side*5,8)]

static func ai_face(number:int,side:int) -> int:
	return posmod(number*7+side*2,3)

# Five original, stylized facial templates. Coefficients describe cheek width,
# jaw width, chin prominence, nose projection and lower-face length. They are
# artistic approximations, not scans or photographic measurements.
const FACE_MORPH := {
	3: Vector4(0.135,0.145,0.010,0.008),
	4: Vector4(-0.085,-0.090,0.003,0.010),
	5: Vector4(0.080,0.085,-0.003,0.002),
	6: Vector4(-0.045,-0.075,0.009,0.006),
	7: Vector4(-0.065,0.105,0.011,0.005),
}
const FACE_LENGTH := {3:-0.006,4:0.008,5:-0.003,6:0.002,7:0.005}
# Eye spacing/width, brow arc and lip width follow authored facial landmarks.
# Neutral legacy templates retain their familiar proportions.
const FACE_LANDMARKS := [
	Vector4(0.031,0.015,0.002,0.022),Vector4(0.031,0.015,0.002,0.022),
	Vector4(0.031,0.015,0.002,0.022),Vector4(0.033,0.014,0.004,0.023),
	Vector4(0.030,0.014,0.001,0.024),Vector4(0.034,0.016,0.002,0.025),
	Vector4(0.030,0.014,0.003,0.021),Vector4(0.032,0.014,0.005,0.022)
]
const NOSE_WIDTH := {3:0.08,4:0.16,5:0.19,6:-0.02,7:-0.09}
const BROW_PROMINENCE := {3:0.002,4:0.001,5:0.000,6:0.001,7:0.003}

static func landmarks(face:int)->Vector4:
	return FACE_LANDMARKS[clampi(face,0,7)]

static func face_scale(face:int)->Vector3:
	return [Vector3.ONE,Vector3(1.07,0.96,1.03),Vector3(0.94,1.04,1.0),Vector3(1.04,0.98,1.02),Vector3(0.96,1.035,1.0),Vector3(1.01,0.99,1.01),Vector3(0.99,0.98,1.02),Vector3(0.98,1.025,1.0)][clampi(face,0,7)]

# Adult head size does not scale one-for-one with body mass or height.
# Keep facial choice while moderating extreme avatar build proportions;
# hair attachment follows exactly the same head transform.
static func proportional_head(face:int,bulk:float,stature:float)->Vector3:
	var width:=pow(clampf(bulk,0.81,1.19),-0.72)
	var height:=pow(clampf(stature,0.85,1.13),-0.55)
	return face_scale(face)*Vector3(width,height,width)

static func morph_position(p:Vector3,face:int)->Vector3:
	if not FACE_MORPH.has(face) or p.y<1.525 or p.y>1.694: return p
	var profile:Vector4=FACE_MORPH[face]
	var cheek:=1.0-smoothstep(0.008,0.044,absf(p.y-1.635))
	var jaw:=1.0-smoothstep(0.008,0.044,absf(p.y-1.579))
	var chin:float=(1.0-smoothstep(0.008,0.022,absf(p.y-1.556)))*(1.0-smoothstep(0.015,0.046,absf(p.x)))
	var nose:= (1.0-smoothstep(0.010,0.038,absf(p.x)))*(1.0-smoothstep(0.008,0.028,absf(p.y-1.632)))
	var front:=1.0-smoothstep(-0.105,-0.035,p.z)
	var fade:=smoothstep(1.525,1.55,p.y)*(1.0-smoothstep(1.67,1.694,p.y))
	var eye_band:=1.0-smoothstep(0.004,0.023,absf(p.y-1.666))
	var eye_edge:=smoothstep(0.009,0.022,absf(p.x))*(1.0-smoothstep(0.047,0.066,absf(p.x)))
	var eye_shift:float=(landmarks(face).x-0.031)*signf(p.x)*eye_band*eye_edge
	var nose_width:float=NOSE_WIDTH[face]*p.x*nose
	var brow_band:=1.0-smoothstep(0.003,0.012,absf(p.y-1.681))
	var brow:float=BROW_PROMINENCE[face]*brow_band*eye_edge
	# Distinguish the actual cheekbone from the mouth/jaw; a shallow
	# z-shape variation produces realistic broad facial light falloff.
	var cheekbone:=cheek*smoothstep(0.023,0.044,absf(p.x))*(1.0-smoothstep(0.055,0.074,absf(p.x)))
	var cheek_depth:float=[0.0,0.0,0.0,-0.0025,-0.0014,-0.0020,0.0018,-0.0031][face]
	return p+Vector3(p.x*(profile.x*cheek+profile.y*jaw)+eye_shift+nose_width,float(FACE_LENGTH[face])*jaw,-profile.z*chin-profile.w*nose-brow+cheek_depth*cheekbone)*front*fade

# The skin surface is shared per face, retains all glTF bone weights and UVs,
# and changes only the small lower-face region. No extra draw surfaces.
static func face_mesh(body:Mesh,face:int,detail:bool=false)->Mesh:
	if face<3 or face>7: return body
	var cache:=detail_face_cache if detail else face_mesh_cache
	var cache_key:=[body.resource_name,face]
	if cache.has(cache_key): return cache[cache_key]
	var mesh:=ArrayMesh.new()
	for i in body.get_surface_count():
		var arrays:=body.surface_get_arrays(i)
		var mat:=body.surface_get_material(i)
		if mat.resource_name=="skin":
			var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var ns:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			for v in pos.size():
				var p:=pos[v]
				var moved:=morph_position(p,face)
				if p==moved: continue
				var n:=ns[v]
				var tangent:=n.cross(Vector3.UP).normalized() if absf(n.y)<0.9 else n.cross(Vector3.RIGHT).normalized()
				var bitangent:=n.cross(tangent).normalized()
				const STEP:=0.00025
				var dt:=morph_position(p+tangent*STEP,face)-morph_position(p-tangent*STEP,face)
				var db:=morph_position(p+bitangent*STEP,face)-morph_position(p-bitangent*STEP,face)
				ns[v]=dt.cross(db).normalized()
				pos[v]=moved
			arrays[Mesh.ARRAY_VERTEX]=pos
			arrays[Mesh.ARRAY_NORMAL]=ns
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},body.surface_get_format(i)&(Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS))
		mesh.surface_set_material(i,mat)
	mesh.resource_name="AthleteFace_%d"%face
	cache[cache_key]=mesh
	return mesh

# Three deterministic build silhouettes for otherwise identical AI bodies.
# All NPCs still have the same original physics capsule and skeleton; this
# changes only the trunk silhouette, not contact surface depth, chest
# anchor, shin, boot, joint spacing, collision radius or saved statistics.
static func npc_build(number:int,side:int)->int:
	return posmod(number*7+side*5,3)

static func torso_shape(p:Vector3,build:int)->Vector3:
	if build==0: return p
	var trunk:=smoothstep(0.86,1.05,p.y)*(1.0-smoothstep(1.42,1.52,p.y))
	var side:=1.0-smoothstep(0.18,0.29,absf(p.x))
	var band:=0.65+0.35*smoothstep(1.05,1.34,p.y)
	var width:float=-0.13 if build==1 else 0.14
	return Vector3(p.x*(1.0+width*trunk*side*band),p.y,p.z)

static func npc_body(body:Mesh,build:int,detail:bool=false)->Mesh:
	if build<1 or build>2: return body
	var cache:=detail_body_cache if detail else body_mesh_cache
	if cache.has(build): return cache[build]
	var mesh:=ArrayMesh.new()
	for i in body.get_surface_count():
		var arrays:=body.surface_get_arrays(i)
		var mat:=body.surface_get_material(i)
		if mat.resource_name in ["shirt","shorts","skin"]:
			var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var ns:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			for v in pos.size():
				var p:=pos[v]
				var moved:=torso_shape(p,build)
				if p==moved: continue
				var n:=ns[v]
				var tangent:=n.cross(Vector3.UP).normalized() if absf(n.y)<0.9 else n.cross(Vector3.RIGHT).normalized()
				var bitangent:=n.cross(tangent).normalized()
				const STEP:=0.00025
				var dt:=torso_shape(p+tangent*STEP,build)-torso_shape(p-tangent*STEP,build)
				var db:=torso_shape(p+bitangent*STEP,build)-torso_shape(p-bitangent*STEP,build)
				ns[v]=dt.cross(db).normalized()
				pos[v]=moved
			arrays[Mesh.ARRAY_VERTEX]=pos
			arrays[Mesh.ARRAY_NORMAL]=ns
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},body.surface_get_format(i)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(i,mat)
	mesh.resource_name="AthleteBuild_%d"%build
	cache[build]=mesh
	return mesh

static func scalp_distance(p:Vector3,style:int) -> float:
	var front:=1.0-smoothstep(-0.145,-0.035,p.z)
	var ear:=smoothstep(0.050,0.076,absf(p.x))*(1.0-smoothstep(-0.022,0.025,p.z))
	var hairline:=1.626+front*(0.089 if style==0 else 0.078)+ear*0.084
	if style==1:
		hairline+=front*0.007*sin(p.x*26.0)
	if style==2:
		hairline+=front*0.003*sin(p.x*73.0)
	match style:
		4: hairline+=0.006+front*(0.009*cos(p.x*39.0)+0.004*sin(p.x*67.0))
		5: hairline+=0.027+front*0.003*sin(p.x*94.0)
		6: hairline+=0.009+front*0.005*sin(p.x*40.0)
		7: hairline+=0.004+front*(0.014*smoothstep(-0.045,0.055,p.x)-0.005)
	return p.y-hairline

static func _edge(a:Vector3,an:Vector3,b:Vector3,bn:Vector3,da:float,db:float) -> Array:
	var t:=clampf(da/(da-db),0.0,1.0)
	return [a.lerp(b,t),an.lerp(bn,t).normalized()]

static func _hair_vertex(st:SurfaceTool,p:Vector3,n:Vector3,style:int) -> void:
	var d:=scalp_distance(p,style)
	var fade:=smoothstep(0.0,0.025,d)
	var top:=smoothstep(1.68,1.77,p.y)
	# Broad strand groups rather than high-frequency bumpy noise.
	var wave:=0.5+0.5*sin(p.x*92.0+p.z*47.0+sin(p.x*24.0))
	var lift:=0.004+0.003*top
	match style:
		1:
			# Swept, rising forelock; exact scalp outline remains intact.
			var fore:=1.0-smoothstep(-0.14,-0.045,p.z)
			lift=0.005+top*(0.009+fore*0.014)*(0.85+0.15*sin(p.x*38.0))
		2:
			# Compact textured waves rather than floating oval lumps.
			lift=0.006+top*(0.010+0.0035*wave)
		4: lift=0.003+top*(0.007+0.005*wave)
		5: lift=0.004+top*(0.018+0.005*wave)
		6: lift=0.0018+top*0.0015
		7:
			# Side part has an actual upper asymmetric sweep and a
			# lower temple, rather than the same round helmet silhouette.
			var side_part:=smoothstep(-0.045,0.045,p.x)
			var front:=1.0-smoothstep(-0.14,-0.04,p.z)
			lift=0.003+top*(0.006+0.015*side_part+0.006*front*side_part)
	var offset:=0.001+lift*fade
	var shade:=clampf(0.75+0.19*fade+0.035*wave,0.0,1.0)
	if style==5:
		shade*=lerpf(0.30,1.0,smoothstep(1.708,1.755,p.y))
	elif style==6:
		shade*=lerpf(0.54,0.90,fade)
	elif style==7:
		shade*=0.94+0.045*sin(p.x*55.0+p.z*43.0)
	st.set_normal(n)
	st.set_color(Color(shade,shade,shade))
	st.add_vertex(p+offset*n-HEAD_REST)

# Clip the ACTUAL skin triangles at a curved forehead/temple/nape line. This
# avoids the previous disconnected oversized ellipsoids and fits every face.
static func scalp_mesh(body:Mesh,style:int) -> ArrayMesh:
	# Scalp displacement is independent of lower-face morph; use original body.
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
	style=clampi(style,0,7)
	var scalp:=scalp_mesh(body,style)
	if scalp==null: return null
	var instance:=MeshInstance3D.new()
	instance.name="FittedHair"
	instance.mesh=scalp
	var hair_key:=[tint,style]
	if not hair_materials.has(hair_key):
		if not hair_shader:
			hair_shader=Shader.new()
			hair_shader.code="""shader_type spatial;
uniform vec4 hair_tint:source_color;
uniform int strand_style;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	// Stable directionally grouped strands. Fade before undersampling;
	// no transparent shells, noise textures or extra draw passes.
	float direction=local.x+local.z*0.36+local.y*0.12;
	if(strand_style==7) direction=local.x*0.56+local.z*0.76+local.y*0.25;
	if(strand_style==1) direction=local.x*0.82-local.z*0.48+local.y*0.22;
	if(strand_style==5 || strand_style==6) direction=local.x+local.z*0.16;
	float footprint=max(fwidth(direction),0.0001);
	float visible=1.0-smoothstep(0.0018,0.0055,footprint);
	float strand=0.5+0.5*cos(direction*350.0+local.z*33.0);
	float cluster=0.5+0.5*cos(direction*95.0+local.z*18.0);
	float sheen=(0.055+0.12*cluster)*visible*strand;
	ALBEDO=hair_tint.rgb*COLOR.rgb*(0.93+0.055*cluster+sheen)+vec3(0.021,0.014,0.008)*sheen;
	ROUGHNESS=0.79-visible*strand*0.13;
	SPECULAR=0.36;
}"""
		var mat:=ShaderMaterial.new()
		mat.shader=hair_shader
		mat.set_shader_parameter("hair_tint",tint)
		mat.set_shader_parameter("strand_style",style)
		hair_materials[hair_key]=mat
	instance.material_override=hair_materials[hair_key]
	# Hair already follows the body shadow; don't submit a second shadow mesh.
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(instance)
	return instance

static func skin(skin_tint:Color,hair_tint:Color,stubble:float,face:int=0,beard:int=0,hairstyle:int=0) -> ShaderMaterial:
	var key:=[skin_tint,hair_tint,stubble,face,beard,hairstyle]
	if skin_materials.has(key): return skin_materials[key]
	if not face_shader:
		face_shader=Shader.new()
		face_shader.code="""shader_type spatial;
uniform vec4 skin_tint:source_color;
instance uniform float reaction_expression : instance_index(1) = 0.0;
instance uniform bool keeper_kit : instance_index(3) = false;
uniform vec4 brow_tint:source_color;
uniform float stubble;
uniform int beard_style;
uniform int face_style;
uniform int hair_style;
uniform vec4 landmarks;
varying vec3 local;
void vertex(){local=VERTEX;}
float oval(vec2 p,vec2 size,float edge){
	float d=length(p/size);
	return 1.0-smoothstep(1.0-edge,1.0+edge,d);
}
float hairline(vec3 p){
	float front=1.0-smoothstep(-0.145,-0.035,p.z);
	float ear=smoothstep(0.050,0.076,abs(p.x))*(1.0-smoothstep(-0.022,0.025,p.z));
	float h=1.626+front*(hair_style==0?0.089:0.078)+ear*0.084;
	if(hair_style==1) h+=front*0.007*sin(p.x*26.0);
	if(hair_style==2) h+=front*0.003*sin(p.x*73.0);
	if(hair_style==4) h+=0.006+front*(0.009*cos(p.x*39.0)+0.004*sin(p.x*67.0));
	if(hair_style==5) h+=0.027+front*0.003*sin(p.x*94.0);
	if(hair_style==6) h+=0.009+front*0.005*sin(p.x*40.0);
	if(hair_style==7) h+=0.004+front*(0.014*smoothstep(-0.045,0.055,p.x)-0.005);
	return p.y-h;
}
void fragment(){
	// Subdued broad anatomical shading follows the weighted rest mesh.
	// Skin tone selection remains the base, without any extra texture
	// fetch, transparency or geometry. Fine detail vanishes at distance.
	float footprint=max(fwidth(local.x),max(fwidth(local.y),fwidth(local.z)));
	float body_detail=1.0-smoothstep(0.002,0.014,footprint);
	float neck_shadow=smoothstep(1.40,1.48,local.y)*(1.0-smoothstep(1.50,1.565,local.y));
	float elbow=1.0-smoothstep(0.015,0.085,abs(local.y-1.03));
	elbow*=smoothstep(0.20,0.28,abs(local.x));
	float knee=1.0-smoothstep(0.025,0.095,abs(local.y-0.49));
	float joint_shade=max(neck_shadow*0.13,max(elbow*0.075,knee*0.10));
	float form=smoothstep(-0.08,0.12,local.z);
	ALBEDO=skin_tint.rgb*(1.0-joint_shade)*mix(vec3(1.055,1.025,1.01),vec3(0.91,0.94,0.97),form*0.8);
	ALBEDO=mix(ALBEDO,ALBEDO*vec3(1.05,0.94,0.91),max(elbow,knee)*0.23);
	float pore_detail=body_detail*(1.0-smoothstep(0.0003,0.0015,footprint));
	float pores=0.0;
	if(pore_detail>0.0){ pores=sin((local.x+local.z*0.43)*716.0)*sin((local.y-local.x*0.31)*633.0); }
	ALBEDO*=1.0+pores*0.018*pore_detail;
	ROUGHNESS=0.74+0.065*joint_shade+0.025*pore_detail*pores;
	SPECULAR=0.34;
	// No fine procedural speckle. The broad anatomical color masks work
	// on existing weighted geometry and fade at broadcast distances.
	if(local.y>1.525){
		float x=abs(local.x);
		float front=1.0-smoothstep(-0.137,-0.070,local.z);
		float side=1.0-smoothstep(-0.040,0.012,local.z);
		float detail=1.0-smoothstep(0.0015,0.007,max(fwidth(local.x),fwidth(local.y)));
		float cheek=oval(vec2(x-0.044,local.y-1.635),vec2(0.022,0.019),0.80)*front;
		float ear=oval(vec2(x-0.071,local.y-1.646),vec2(0.019,0.033),0.60);
		float warmth=clamp(cheek*(face_style==3?0.25:0.20)+ear*0.13,0.0,0.28);
		ALBEDO=mix(ALBEDO,skin_tint.rgb*vec3(1.075,0.86,0.81),warmth);
		// Anatomical planes extend the actual mesh lighting: temple,
		// cheekbone, lower jaw and nose bridge, not painted harsh edges.
		float temple=oval(vec2(x-0.062,local.y-1.693),vec2(0.017,0.022),0.75)*side;
		float cheek_plane=oval(vec2(x-0.044,local.y-1.649),vec2(0.027,0.012),0.9)*front;
		float jaw_plane=oval(vec2(x-0.048,local.y-1.573),vec2(0.024,0.017),0.75)*side;
		float bridge=oval(vec2(local.x,local.y-1.644),vec2(0.010,0.026),0.85)*front;
		// Softer orbital/ear relief: existing weighted skin geometry,
		// not an extra painted face plane. Fade fine marks at distance.
		float eye_plane=oval(vec2(x-landmarks.x,local.y-1.657),vec2(landmarks.y+0.006,0.005),0.80)*front*detail;
		float ear_fold=oval(vec2(x-0.076,local.y-1.648),vec2(0.007,0.015),0.75)*side*detail;
		ALBEDO*=1.0-0.10*temple-0.065*jaw_plane+0.070*cheek_plane+0.040*bridge-0.058*eye_plane-0.14*ear_fold;
		ROUGHNESS=clamp(ROUGHNESS-0.075*bridge-0.030*cheek_plane,0.60,0.86);
		float socket=oval(vec2(x-landmarks.x,local.y-1.669),vec2(landmarks.y+0.004,0.009),0.7)*front;
		ALBEDO*=1.0-socket*0.15*detail;
		float eye=oval(vec2(x-landmarks.x,local.y-1.666),vec2(landmarks.y,0.0038),0.40)*front*detail;
		float lid=oval(vec2(x-landmarks.x,local.y-1.6627),vec2(landmarks.y*0.92,0.0021),0.60)*front*detail;
		ALBEDO*=1.0-0.075*lid;
		float iris=oval(vec2(x-landmarks.x,local.y-1.666),vec2(0.0049,0.0050),0.45);
		float pupil=oval(vec2(x-landmarks.x,local.y-1.666),vec2(0.0024,0.0028),0.42);
		// Distinct original iris palettes, darker limbal ring and wet
		// corneal response. No photographs or third-party faces.
		vec3 iris_base=vec3(0.115,0.072,0.044);
		if(face_style==2 || face_style==5) iris_base=vec3(0.20,0.26,0.28);
		else if(face_style==4 || face_style==7) iris_base=vec3(0.20,0.24,0.105);
		float inner_iris=oval(vec2(x-landmarks.x,local.y-1.666),vec2(0.0038,0.0040),0.30);
		vec3 iris_color=mix(iris_base*0.45,iris_base,inner_iris);
		iris_color=mix(iris_color,vec3(0.012,0.010,0.009),pupil);
		vec3 sclera=mix(vec3(0.69,0.65,0.61),vec3(0.42,0.37,0.35),1.0-inner_iris);
		ALBEDO=mix(ALBEDO,mix(sclera,iris_color,iris),eye*0.95);
		ROUGHNESS=mix(ROUGHNESS,0.30,eye);
		SPECULAR=mix(SPECULAR,0.48,eye);
		float arch=landmarks.z*(1.0-smoothstep(0.004,0.019,abs(x-landmarks.x)));
		float brow=oval(vec2(x-landmarks.x-0.002,local.y-1.679-arch),vec2(landmarks.y+0.003,0.0032),0.55)*front*detail;
		ALBEDO=mix(ALBEDO,brow_tint.rgb,brow*0.70);
		float nostril=oval(vec2(x-0.012,local.y-1.619),vec2(0.0060,0.0023),0.65)*front*detail;
		ALBEDO=mix(ALBEDO,skin_tint.rgb*0.53,nostril*0.54);
		// Per-athlete expression, driven only by authoritative match reactions.
		// Reuse the same material and weighted geometry; fade in broadcast view.
		float corner_lift=reaction_expression*0.005*smoothstep(0.006,landmarks.w,x);
		float mouth_y=local.y-1.598-corner_lift;
		float lips=oval(vec2(local.x,mouth_y),vec2(landmarks.w*(1.0+0.09*max(reaction_expression,0.0)),0.0053),0.65)*front*detail;
		float philtrum=oval(vec2(local.x,local.y-1.606),vec2(0.004,0.006),0.75)*front*detail;
		float lower_lip=oval(vec2(local.x,local.y-1.594),vec2(landmarks.w*0.84,0.003),0.75)*front*detail;
		ALBEDO*=1.0-0.06*philtrum+0.04*lower_lip;
		ROUGHNESS-=0.05*lower_lip;
		float lip_line=oval(vec2(local.x,mouth_y),vec2(landmarks.w*0.92,0.0012),0.55)*front*detail;
		ALBEDO=mix(ALBEDO,skin_tint.rgb*vec3(0.90,0.67,0.64),lips*0.72);
		ALBEDO=mix(ALBEDO,skin_tint.rgb*0.67,lip_line*0.52);
		float jaw=smoothstep(1.537,1.554,local.y)*(1.0-smoothstep(1.580,1.600,local.y))*side;
		float sideburn=smoothstep(0.038,0.053,x)*smoothstep(1.559,1.591,local.y)*(1.0-smoothstep(1.635,1.677,local.y))*side;
		float moustache=oval(vec2(x-0.011,local.y-1.609),vec2(0.018,0.0046),0.63)*front;
		float goatee=oval(vec2(local.x,local.y-1.573),vec2(0.032,0.019),0.62)*front;
		float beard_mask=max(max(jaw,sideburn),max(moustache,goatee))*(1.0-lips*0.94);
		float amount=beard_style==3?0.83:(beard_style==2?0.31:stubble*0.38);
		// Broad continuous coverage avoids alternating dark/light beard dots.
		ALBEDO=mix(ALBEDO,brow_tint.rgb,beard_mask*amount);
		ROUGHNESS=mix(ROUGHNESS,0.87,beard_mask*amount);
		if(hair_style!=3 && local.y>1.60){
			float h=hairline(local);
			float fade=hair_style==6?0.018:((hair_style==5)?0.022:0.009);
			float fringe=smoothstep(-fade,0.005,h);
			ALBEDO=mix(ALBEDO,brow_tint.rgb,fringe*0.56);
		}
	}
	if(keeper_kit && local.y<0.875 && local.y>0.635 && abs(local.x)>0.105){
		// Original rest-space glove shell, wrist support and padded fingers.
		// No extra skin surfaces, colliders or draw calls.
		float aa=max(footprint,0.001);
		float cuff=1.0-smoothstep(0.849-aa,0.867+aa,local.y);
		float band=smoothstep(0.813-aa,0.820+aa,local.y);
		float dorsal=smoothstep(-0.034,0.031,local.z);
		float pads=(0.5+0.5*cos(local.y*144.0+local.x*33.0))*body_detail;
		vec3 glove=mix(vec3(0.04,0.055,0.067),vec3(0.72,0.79,0.76),dorsal);
		glove=mix(glove,vec3(0.08,0.43,0.39),band*0.90);
		glove*=1.0-0.10*pads*dorsal;
		ALBEDO=mix(ALBEDO,glove,cuff);
		ROUGHNESS=mix(ROUGHNESS,0.80,cuff);
		SPECULAR=mix(SPECULAR,0.23,cuff);
	}
}"""
	var mat:=ShaderMaterial.new()
	mat.shader=face_shader
	mat.set_shader_parameter("skin_tint",skin_tint)
	mat.set_shader_parameter("brow_tint",hair_tint)
	mat.set_shader_parameter("stubble",stubble)
	mat.set_shader_parameter("beard_style",beard)
	mat.set_shader_parameter("face_style",face)
	mat.set_shader_parameter("hair_style",hairstyle)
	mat.set_shader_parameter("landmarks",landmarks(face))
	# Creator may preview many combinations; evict oldest cached reference.
	# Live meshes retain their own material resource and are unaffected.
	if skin_materials.size()>=MAX_SKIN_MATERIALS:
		skin_materials.erase(skin_materials.keys()[0])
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
	float seam=0.0;
	float footprint=max(fwidth(local.x),fwidth(local.y));
	float aa=clamp(footprint,0.001,0.010);
	float detail=1.0-smoothstep(0.002,0.008,footprint);
	if(kind==0){
		hem=1.0-smoothstep(0.004,0.010+aa,abs(local.y-0.692));
		panel=smoothstep(0.127,0.160,abs(local.x));
		seam=1.0-smoothstep(0.003,0.006+aa,abs(abs(local.x)-0.142));
	}else{
		hem=1.0-smoothstep(0.004,0.010+aa,abs(local.y-0.345));
		panel=smoothstep(0.014,0.038,abs(local.z))*0.3;
		seam=(0.5+0.5*cos(local.x*310.0))*detail*0.30;
	}
	// Fabric weave is visible only near the camera. This uses the shared
	// material and bind-space coordinates, so no texture reads or extra draws.
	float weave=0.0;
	if(detail>0.0){
		weave=sin(local.x*430.0)*sin(local.y*370.0)*detail;
	}
	// Gentle garment folds around the hips/calf, plus the actual hem.
	// No extra surface or additional high-frequency texture fetch.
	float fold=0.0;
	if(kind==0){
		// Opposite drape on each thigh, relaxed folds at the hem rather
		// than uniform striping across the two legs.
		fold=(0.5+0.5*cos(abs(local.x)*48.0+local.y*18.0-local.z*13.0))*smoothstep(0.68,0.79,local.y)*(1.0-smoothstep(0.86,0.97,local.y));
	}else{
		// Broad knitted calf panels; actual existing rest space.
		fold=panel*smoothstep(0.13,0.22,local.y)*(1.0-smoothstep(0.30,0.346,local.y));
	}
	ALBEDO=tint.rgb*(0.96+0.04*panel)*(1.0-seam*0.11+0.038*weave-0.078*fold);
	ALBEDO=mix(ALBEDO,clamp(tint.rgb*1.18+vec3(0.025),vec3(0.0),vec3(1.0)),hem*0.68);
	ROUGHNESS=clamp(0.88+0.04*weave-0.08*hem-0.035*fold,0.72,0.96);
	SPECULAR=0.25;
}"""
	var material:=ShaderMaterial.new()
	material.shader=apparel_shader
	material.set_shader_parameter("tint",tint)
	material.set_shader_parameter("kind",kind)
	apparel_materials[key]=material
	return material


static func boots(tint:Color)->ShaderMaterial:
	if boot_materials.has(tint): return boot_materials[tint]
	if not boot_shader:
		boot_shader=Shader.new()
		boot_shader.code="""shader_type spatial;
uniform vec4 tint:source_color;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	float aa=max(fwidth(local.y),0.001);
	float sole=1.0-smoothstep(0.007-aa,0.013+aa,local.y);
	float side=abs(abs(local.x)-0.095);
	float heel=smoothstep(0.018,0.065,local.z);
	float top=smoothstep(0.035,0.062,local.y);
	float lace_area=(1.0-smoothstep(0.018,0.030,side))*smoothstep(-0.135,-0.105,local.z)*(1.0-smoothstep(-0.030,-0.006,local.z))*top;
	float lace_pattern=0.5+0.5*cos(local.z*305.0);
	float lace=smoothstep(0.71,0.86,lace_pattern)*lace_area*(1.0-smoothstep(0.002,0.008,fwidth(local.z)));
	float seam=1.0-smoothstep(0.001,0.004+aa,abs(side-0.037));
	ALBEDO=mix(tint.rgb*(0.94+0.12*top)*(1.0-0.13*heel),vec3(0.024,0.029,0.033),sole*0.96);
	// Distinct heel counter and toe-vamp panels give the real boot
	// silhouette material depth without new surfaces or texture reads.
	ALBEDO*=1.0-0.15*seam-0.13*heel;
	ALBEDO=mix(ALBEDO,ALBEDO*vec3(1.10,1.075,1.045),top*(1.0-heel)*0.58);
	ALBEDO=mix(ALBEDO,mix(tint.rgb,vec3(0.74),0.50),lace*0.72);
	ROUGHNESS=mix(mix(0.37,0.63,heel),0.89,sole);
	ROUGHNESS=mix(ROUGHNESS,0.77,lace);
	SPECULAR=mix(0.36,0.19,sole);
}"""
	var material:=ShaderMaterial.new()
	material.shader=boot_shader
	material.set_shader_parameter("tint",tint)
	boot_materials[tint]=material
	return material
