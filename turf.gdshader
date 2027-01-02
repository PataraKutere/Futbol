shader_type spatial;
render_mode cull_back;
uniform vec4 grass : source_color;
uniform vec4 marking_color : source_color = vec4(0.89,0.91,0.86,1.0);
uniform bool runoff = false;
uniform bool unified_pitch = false;
uniform vec4 stripe_light : source_color = vec4(0.211765,0.466667,0.278431,1.0);
uniform vec4 stripe_dark : source_color = vec4(0.168627,0.384314,0.223529,1.0);
uniform sampler2D turf_noise:filter_linear_mipmap,repeat_enable;
varying vec2 field;

void vertex(){
	field=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}

// Original 256² data texture stores periodic value-noise and its
// two analytical gradients. One filtered sample replaces four lattice
// hashes and interpolation/gradient arithmetic; no separate normal map.
float soft_noise(vec2 p,vec2 gx,vec2 gy){
	return textureGrad(turf_noise,p/32.0,gx/32.0,gy/32.0).r;
}
vec3 blade_field(vec2 p,vec2 gx,vec2 gy){
	vec3 tap=textureGrad(turf_noise,p/32.0,gx/32.0,gy/32.0).rgb;
	return vec3(tap.r,(tap.gb-vec2(0.5))*3.0);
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
	// The half-way, touch and goal lines always evaluate. Expensive
	// circular/box distance fields are evaluated only near their real
	// bounds (with footprint margin), not on every grass pixel.
	float dist=min(abs(mirrored.x-33.94),abs(mirrored.y-52.44));
	dist=min(dist,mirrored.y);
	float pad=0.20+footprint;
	if(mirrored.x<=9.15+pad && mirrored.y<=9.15+pad){
		dist=min(dist,abs(length(p)-9.15));
	}
	if(mirrored.y>=36.0-pad && mirrored.x<=20.16+pad){
		dist=min(dist,box_edge(mirrored,vec2(0.0,44.22),vec2(20.16,8.22)));
		if(mirrored.y>=47.0-pad && mirrored.x<=9.16+pad){
			dist=min(dist,box_edge(mirrored,vec2(0.0,49.72),vec2(9.16,2.72)));
		}
	}
	if(mirrored.y>=32.35-pad && mirrored.y<=36.0+pad && mirrored.x<=9.15+pad){
		float penalty_arc=max(abs(length(mirrored-vec2(0.0,41.5))-9.15),mirrored.y-36.0);
		dist=min(dist,penalty_arc);
	}
	if(mirrored.x>=33.0-pad && mirrored.y>=51.5-pad){
		dist=min(dist,abs(length(mirrored-vec2(34.0,52.5))-1.0));
	}
	float coverage=stripe(dist,0.055,footprint);
	float spot=0.0;
	if(mirrored.x<=0.115+pad){
		if(mirrored.y<=0.115+pad || abs(mirrored.y-41.5)<=0.115+pad){
			float spot_distance=min(length(p),length(mirrored-vec2(0.0,41.5)));
			spot=1.0-smoothstep(0.115-footprint*0.5,0.115+footprint*0.5,spot_distance);
		}
	}
	return max(coverage,spot);
}

void fragment(){
	vec2 gx=dFdx(field);
	vec2 gy=dFdy(field);
	float footprint=max(length(gx),length(gy));
	// A single existing macro tap now supplies both moisture variation
	// and a second independently authored low-frequency wear channel.
	vec4 macro_tap=textureGrad(turf_noise,field*0.23/32.0,gx*0.23/32.0,gy*0.23/32.0);
	float macro=macro_tap.r-0.5;
	float moisture=macro_tap.a-0.5;
	float fade=1.0-smoothstep(0.035,0.18,footprint);
	float blades=0.0;
	vec2 blade_slope=vec2(0.0);
	// Skip high-frequency noise when its contribution is exactly zero.
	// Color and normal detail share the same sample (no texture lookup).
	if(fade>0.0){
		// Longer narrow blade clumps follow the mower's alternating
		// lay; filtered world-space variation survives the close view.
		vec2 blade_coord=field*vec2(16.0,8.5);
		blade_coord.x+=sin(field.y*0.5984)*blade_coord.y*0.022;
		vec3 detail=blade_field(blade_coord,gx*vec2(16.0,8.5),gy*vec2(16.0,8.5));
		blades=(detail.x-0.5)*fade;
		blade_slope=detail.yz;
	}
	// Uneven blades/natural short-cut grass, not a repeating rigid grid.
	// The middle-distance texture survives the broadcast view; close detail
	// fades with pixel footprint instead of producing temporal sparkle.
	float mid_fade=1.0-smoothstep(0.24,0.90,footprint);
	float cut=0.0;
	if(mid_fade>0.0){ cut=(soft_noise(field*vec2(1.7,0.42),gx*vec2(1.7,0.42),gy*vec2(1.7,0.42))-0.5)*mid_fade; }
	float wear_coord=field.x/18.0;
	float wear=(1.0-smoothstep(0.0,1.0,wear_coord*wear_coord))*(0.55+0.45*cos(field.y*0.115));
	vec2 goal_coord=vec2(field.x/8.3,(abs(field.y)-50.6)/5.1);
	float goal_wear=1.0-smoothstep(0.0,1.0,dot(goal_coord,goal_coord));
	float centre_wear=1.0-smoothstep(0.0,1.0,dot(field,field)*0.018);
	float edge=smoothstep(24.0,34.0,abs(field.x));
	// Earthier, less fluorescent palette with real mowing bands. World
	// coordinates make both material batches and their shared ends seamless.
	// Compress the rigid mesh stripe into a natural mower contrast and
	// bias it to olive green instead of fluorescent blue-green.
	// The playable field and runoff now share one actual surface. The
	// continuous filtered blend never exposes a darker mesh underneath.
	float boundary=max(abs(field.x)-34.0,abs(field.y)-52.5);
	float band_phase=(field.y+52.5)*0.41887902;
	float band_width=clamp(footprint*0.41887902,0.015,0.7);
	float band_light=smoothstep(-band_width,band_width,sin(band_phase));
	float pitch_blend=1.0-smoothstep(-max(0.002,footprint)*0.5,max(0.002,footprint)*0.5,boundary);
	vec3 surface_grass=grass.rgb;
	if(unified_pitch){ surface_grass=mix(grass.rgb,mix(stripe_dark.rgb,stripe_light.rgb,band_light),pitch_blend); }
	vec3 base=mix(vec3(0.038,0.118,0.037),surface_grass,0.83)*vec3(0.90,0.88,0.66);
	// Damp broad patches retain natural olive/chlorophyll variation rather
	// than one neon hue. Existing LUT, no added sample or draw.
	base*=vec3(1.0+0.21*moisture,1.0+0.045*moisture,1.0-0.17*moisture);
	// Warm/dark blades produce actual chroma variation, instead
	// of monochrome brightness noise on a uniformly painted field.
	base*=vec3(1.0+0.22*macro+0.15*blades,1.0+0.15*macro+0.17*blades,1.0+0.10*macro+0.20*blades);
	base*=1.0-0.065*edge+0.30*cut;
	// Long mower passes and subtle blade lay visible in the broadcast
	// view. Fade at the pixel footprint; do not add meshes or texture reads.
	// Real mowing lanes read as broad, softened direction changes, not
	// bright sine-wave bands. Existing world-space coordinate is seamless.
	float mower=smoothstep(-0.26,0.26,sin(field.y*0.5984))-0.5;
	float mower_fade=1.0-smoothstep(0.9,2.4,footprint);
	// Cross-cut lanes and worn turning areas at the two penalty spots.
	float lane=smoothstep(-0.28,0.28,sin(field.x*0.462));
	base*=1.0+(0.10*mower+0.025*(lane-0.5))*mower_fade;
	vec2 scuff=vec2(field.x,abs(field.y)-41.5);
	float patch=(1.0-smoothstep(0.24,1.65,length(scuff)+macro*0.46));
	base=mix(base,vec3(0.21,0.15,0.064),patch*(0.22+0.18*blades+0.11*macro));
	base=mix(base,base*vec3(1.20,1.08,0.77),wear*0.20);
	base=mix(base,base*vec3(1.42,1.14,0.83),max(goal_wear,centre_wear)*(0.33+0.24*macro+0.15*moisture));
	// Subtle physical blade-normal variation makes a low camera view
	// read as short grass rather than flat painted plastic. The existing
	// derivative footprint fades it completely at broadcast distance.
	float trampled=max(goal_wear,centre_wear)*0.55+wear*0.12;
	float relief=fade*0.14*(1.0-0.55*trampled);
	float paint_roughness=0.0;
	if(runoff && (!unified_pitch || boundary>0.0)){
		// Muted perimeter, distinct service path and painted technical area.
		// Existing mesh, no extra geometry, no collision or gameplay changes.
		float outside=max(abs(field.x)-34.0,abs(field.y)-52.5);
		float path=smoothstep(1.65,2.15,outside);
		base=mix(base,vec3(0.045,0.061,0.063)*(1.0+0.21*macro),path);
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
	NORMAL_MAP_DEPTH=0.68;
	ROUGHNESS=clamp(0.94-0.13*trampled+0.045*paint_roughness+0.025*mower*mower_fade,0.78,0.98);
	// Short wet blades scatter light softly along the alternating mower lay.
	SPECULAR=clamp(0.16+0.09*moisture+0.035*mower*mower_fade,0.10,0.24);
}
