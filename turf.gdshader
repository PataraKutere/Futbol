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
 ALBEDO=grass.rgb*(1.0+0.23*blades+0.024*sin(field.y*4.19));
 ROUGHNESS=0.96;
}
