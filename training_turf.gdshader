shader_type spatial;
render_mode cull_back;
uniform vec4 grass : source_color = vec4(0.19,0.39,0.24,1.0);
varying vec2 field;
void vertex(){ field=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz; }
float hash21(vec2 p){ vec3 q=fract(vec3(p.xyx)*0.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float grain(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1)),f.x),f.y);
}
void fragment(){
	float footprint=max(length(dFdx(field)),length(dFdy(field)));
	float mowing=smoothstep(-0.26,0.26,sin(field.y*0.91))-0.5;
	float detail_fade=1.0-smoothstep(0.045,0.18,footprint);
	float blades=0.0;
	if(detail_fade>0.0){ blades=(grain(field*vec2(14.0,8.0))-0.5)*detail_fade; }
	float tex=(grain(field*vec2(1.4,0.64))-0.5)*0.18+(grain(field*0.28)-0.5)*0.14;
	float spots=exp(-dot(field-vec2(0.0,0.5),field-vec2(0.0,0.5))*0.95);
	vec3 base=grass.rgb*(1.0+0.15*mowing+tex+0.12*blades);
	base=mix(base,base*vec3(1.20,1.08,0.79),spots*0.28);
	ALBEDO=base;
	ROUGHNESS=0.94;
	SPECULAR=0.16;
}
