shader_type spatial;
render_mode cull_back;
uniform vec4 grass : source_color;
varying vec2 field;
void vertex(){
 field=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
}
float grain(vec2 p){
 vec3 q=fract(vec3(p.xyx)*0.1031);
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
void fragment(){
 float fade=1.0-smoothstep(0.04,0.23,length(fwidth(field)));
 float blades=(grain(floor(field*vec2(24.0,13.0)))-0.5)*fade;
 float coarse=grain(floor(field*0.78));
 float patch=mix(coarse, grain(floor(field*2.7)), 0.28);
 float wear=exp(-pow(field.x/13.5,2.0))*(0.6+0.4*cos(field.y*0.115));
 ALBEDO=mix(grass.rgb*(1.0+0.06*sign(sin(field.y*0.418879))+0.28*blades+0.08*(patch-0.5)),grass.rgb*vec3(1.10,1.02,0.86),wear*0.13);
 ROUGHNESS=0.94;
}
