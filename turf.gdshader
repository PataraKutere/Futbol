shader_type spatial;
render_mode cull_back;
uniform vec4 grass : source_color;
uniform vec4 marking_color : source_color = vec4(0.89,0.91,0.86,1.0);
uniform bool runoff = false;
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

// The same four lattice hashes used for color yield a continuous gradient.
// Derive micro normals from those actual blade clumps, not unrelated
// periodic sine waves that make close grass read as rippled plastic.
vec3 blade_field(vec2 p){
	vec2 i=floor(p), f=fract(p);
	vec2 u=f*f*(3.0-2.0*f);
	vec2 du=6.0*f*(1.0-f);
	float a=grain(i);
	float b=grain(i+vec2(1.0,0.0));
	float c=grain(i+vec2(0.0,1.0));
	float d=grain(i+vec2(1.0,1.0));
	return vec3(mix(mix(a,b,u.x),mix(c,d,u.x),u.y),
		mix(b-a,d-c,u.y)*du.x,
		mix(c-a,d-b,u.x)*du.y);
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
	float fade=1.0-smoothstep(0.035,0.18,footprint);
	float blades=0.0;
	vec2 blade_slope=vec2(0.0);
	// Skip high-frequency noise when its contribution is exactly zero.
	// Color and normal detail share the same sample (no texture lookup).
	if(fade>0.0){
		vec3 detail=blade_field(field*vec2(12.0,7.0));
		blades=(detail.x-0.5)*fade;
		blade_slope=detail.yz;
	}
	// Uneven blades/natural short-cut grass, not a repeating rigid grid.
	// The middle-distance texture survives the broadcast view; close detail
	// fades with pixel footprint instead of producing temporal sparkle.
	float mid_fade=1.0-smoothstep(0.24,0.90,footprint);
	float cut=0.0;
	if(mid_fade>0.0){ cut=(soft_noise(field*vec2(1.7,0.42))-0.5)*mid_fade; }
	float wear_coord=field.x/13.5;
	float wear=exp(-wear_coord*wear_coord)*(0.55+0.45*cos(field.y*0.115));
	vec2 goal_coord=vec2(field.x/5.8,(abs(field.y)-50.6)/3.4);
	float goal_wear=exp(-dot(goal_coord,goal_coord));
	float centre_wear=exp(-dot(field,field)*0.028);
	float edge=smoothstep(24.0,34.0,abs(field.x));
	// Earthier, less fluorescent palette with real mowing bands. World
	// coordinates make both material batches and their shared ends seamless.
	vec3 base=grass.rgb*vec3(0.69,0.66,0.56);
	base*=1.0+0.17*macro+0.12*blades-0.05*edge+0.14*cut;
	// Long mower passes and subtle blade lay visible in the broadcast
	// view. Fade at the pixel footprint; do not add meshes or texture reads.
	// Real mowing lanes read as broad, softened direction changes, not
	// bright sine-wave bands. Existing world-space coordinate is seamless.
	float mower=smoothstep(-0.26,0.26,sin(field.y*0.5984))-0.5;
	float mower_fade=1.0-smoothstep(0.9,2.4,footprint);
	// Cross-cut lanes and worn turning areas at the two penalty spots.
	float lane=smoothstep(-0.28,0.28,sin(field.x*0.462));
	base*=1.0+(0.096*mower+0.024*(lane-0.5))*mower_fade;
	vec2 scuff=vec2(field.x,abs(field.y)-41.5);
	float patch=(1.0-smoothstep(0.24,1.65,length(scuff)+macro*0.46));
	base=mix(base,vec3(0.21,0.15,0.064),patch*(0.19+0.12*blades));
	base=mix(base,base*vec3(1.20,1.08,0.77),wear*0.20);
	base=mix(base,base*vec3(1.42,1.14,0.83),max(goal_wear,centre_wear)*0.29);
	// Subtle physical blade-normal variation makes a low camera view
	// read as short grass rather than flat painted plastic. The existing
	// derivative footprint fades it completely at broadcast distance.
	float trampled=max(goal_wear,centre_wear)*0.55+wear*0.12;
	float relief=fade*0.070*(1.0-0.55*trampled);
	float paint_roughness=0.0;
	if(runoff){
		// Muted perimeter, distinct service path and painted technical area.
		// Existing mesh, no extra geometry, no collision or gameplay changes.
		float outside=max(abs(field.x)-34.0,abs(field.y)-52.5);
		float path=smoothstep(1.65,2.15,outside);
		base=mix(base,vec3(0.049,0.071,0.066)*(1.0+0.15*macro),path);
		relief*=1.0-path;
		vec2 bench=vec2(abs(field.x),abs(field.y+0.0));
		float technical=box_edge(bench,vec2(34.94,10.0),vec2(0.66,3.5));
		float dash=step(0.32,fract((field.x+field.y)*1.55));
		float tech_paint=stripe(technical,0.035,footprint)*dash;
		ALBEDO=mix(base,marking_color.rgb*0.72,tech_paint);
		relief*=1.0-0.85*tech_paint;
	}else{
		float paint=paint_mask(field,footprint);
		// Slight wear in painted chalk but never a missing rule line.
		ALBEDO=mix(base,marking_color.rgb*(0.93+0.11*macro),paint);
		// Painted chalk is less glossy and the relief fades where blades
		// are coated, retaining the already antialiased visible line.
		relief*=1.0-0.85*paint;
		paint_roughness=paint;
	}
	NORMAL_MAP=vec3(0.5,0.5,1.0);
	if(relief>0.0){
		// Long roller stripes lay blades subtly in opposite directions.
		NORMAL_MAP.xy+=clamp(vec2(-blade_slope.x,blade_slope.y)*0.80+vec2(0.32*mower,0.0),vec2(-1.10),vec2(1.10))*relief;
	}
	NORMAL_MAP_DEPTH=0.55;
	ROUGHNESS=clamp(0.94-0.13*trampled+0.045*paint_roughness+0.025*mower*mower_fade,0.78,0.98);
	SPECULAR=0.12;
}
