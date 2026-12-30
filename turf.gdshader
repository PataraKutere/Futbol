shader_type spatial;
render_mode cull_back;
uniform vec4 grass : source_color;
uniform vec4 marking_color : source_color = vec4(0.80,0.83,0.79,1.0);
varying vec2 field;

void vertex(){
	field=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}

float grain(vec2 p){
	vec3 q=fract(vec3(p.xyx)*0.1031);
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

// Continuous value-noise instead of hard pixel squares; fade at the
// pixel footprint before detail exceeds Nyquist (less moving shimmer).
float soft_noise(vec2 p){
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(grain(i),grain(i+vec2(1.0,0.0)),f.x),
		mix(grain(i+vec2(0.0,1.0)),grain(i+vec2(1.0,1.0)),f.x),f.y);
}

// Exact box-filtered coverage of a thin paint stripe. At subpixel
// distances it fades proportionally instead of alternating white pixels.
float stripe(float d,float half_width,float pixel_width){
	float w=max(pixel_width,0.002);
	return clamp((min(d+w*0.5,half_width)-max(d-w*0.5,-half_width))/w,0.0,1.0);
}

float box_edge(vec2 p,vec2 center,vec2 half_size){
	vec2 d=abs(p-center)-half_size;
	return abs(length(max(d,vec2(0.0)))+min(max(d.x,d.y),0.0));
}

float paint_mask(vec2 p,float footprint){
	vec2 mirrored=abs(p);
	// All regulation markings are painted onto the same turf surfaces.
	// Boundary centers are slightly inboard so the paint is wholly on grass.
	float dist=min(abs(mirrored.x-33.94),abs(mirrored.y-52.44));
	dist=min(dist,mirrored.y);
	dist=min(dist,abs(length(p)-9.15));
	dist=min(dist,box_edge(mirrored,vec2(0.0,44.22),vec2(20.16,8.22)));
	dist=min(dist,box_edge(mirrored,vec2(0.0,49.72),vec2(9.16,2.72)));
	float penalty_arc=max(abs(length(mirrored-vec2(0.0,41.5))-9.15),mirrored.y-36.0);
	dist=min(dist,penalty_arc);
	// Corner arcs stay inside the existing 105 × 68 field.
	float corner_arc=abs(length(mirrored-vec2(34.0,52.5))-1.0);
	dist=min(dist,corner_arc);
	float coverage=stripe(dist,0.055,footprint);
	float spot_distance=min(length(p),length(mirrored-vec2(0.0,41.5)));
	float spot=1.0-smoothstep(0.115-footprint*0.5,0.115+footprint*0.5,spot_distance);
	return max(coverage,spot);
}

void fragment(){
	float footprint=max(length(dFdx(field)),length(dFdy(field)));
	float macro=soft_noise(field*0.23)-0.5;
	float fade=1.0-smoothstep(0.025,0.15,footprint);
	float blades=(soft_noise(field*vec2(12.0,7.0))-0.5)*fade;
	float wear_coord=field.x/13.5;
	float wear=exp(-wear_coord*wear_coord)*(0.55+0.45*cos(field.y*0.115));
	// Goal mouths and centre stripe have a subtle worn patch; no new geometry.
	vec2 goal_coord=vec2(field.x/5.8,(abs(field.y)-50.6)/4.0);
	float goal_wear=exp(-dot(goal_coord,goal_coord));
	float centre_wear=exp(-dot(field,field)*0.018);
	float mow=0.5-0.5*cos(field.y*0.837758);
	float mow_detail=(soft_noise(field*vec2(1.7,0.42))-0.5)*(1.0-smoothstep(0.22,0.75,footprint));
	float edge=smoothstep(22.0,34.0,abs(field.x));
	vec3 base=grass.rgb*vec3(0.86,0.75,0.64);
	base*=1.0+0.095*macro+0.085*blades-0.045*edge+0.026*mow_detail;
	base=mix(base,base*vec3(1.035,1.06,1.025),mow*0.34);
	base=mix(base,base*vec3(1.10,1.02,0.85),wear*0.13);
	base=mix(base,base*vec3(1.19,1.03,0.78),max(goal_wear,centre_wear)*0.17);
	float paint=paint_mask(field,footprint);
	ALBEDO=mix(base,marking_color.rgb*(0.94+0.075*macro),paint);
	ROUGHNESS=0.95;
}
