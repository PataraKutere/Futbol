extends RefCounted
## All advertising boards share one texture, mesh and material. Instance custom
## data selects the artwork row without 24 independently generated font labels.
const ARTWORK = preload("res://assets/stadium_ads.png")
const BOARD_SHADER = """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float sweep_phase = 0.0;
varying float tile;
void vertex() {
	tile = floor(INSTANCE_CUSTOM.r * 2.0 + 0.5);
}
void fragment() {
	// Half-texel inset prevents bleeding from adjacent artwork rows.
	vec2 atlas_uv = vec2(mix(0.5/1024.0, 1023.5/1024.0, UV.x),
		(tile + mix(0.5/128.0, 127.5/128.0, UV.y)) / 3.0);
	vec3 artwork=texture(atlas, atlas_uv).rgb;
	// Original LED screen surface: antialiased subpixel pitch, matte
	// perimeter and a soft illumination sweep. No bloom/extra light.
	vec2 cells=UV*vec2(420.0,52.0);
	float led_visible=1.0-smoothstep(0.45,1.1,max(fwidth(cells.x),fwidth(cells.y)));
	float cell_mask=smoothstep(0.06,0.21,min(fract(cells.x),fract(cells.y)));
	float edge=1.0-smoothstep(0.008,0.023,min(min(UV.x,1.0-UV.x),min(UV.y,1.0-UV.y)));
	float sweep=0.98+0.025*sin(UV.x*6.2831853-sweep_phase+tile*1.2);
	ALBEDO=mix(artwork*sweep*(1.0-0.12*led_visible*(1.0-cell_mask)),vec3(0.023,0.029,0.035),edge);
}
"""

# TIME ignores SceneTree pause and PROCESS_MODE_DISABLED. Advance this
# cosmetic clock only when the stadium is processing, so a paused match
# is genuinely static and the live LED lighting still sweeps.
class AnimatedBoard extends MultiMeshInstance3D:
	var sweep_phase:float=0.0
	func _process(delta:float)->void:
		sweep_phase=fposmod(sweep_phase+delta*0.55,TAU)
		var material:=multimesh.mesh.material as ShaderMaterial
		material.set_shader_parameter("sweep_phase",sweep_phase)

static func board_transform(side:int,j:int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,-side*PI/2),Vector3(side*35.90,0.52,j*8.5-46.75))

static func tile_data(j:int) -> Color:
	return Color(float(j%3)/2.0,0,0,1)

static func create() -> MultiMeshInstance3D:
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = BOARD_SHADER
	material.shader = shader
	material.set_shader_parameter("atlas", ARTWORK)
	material.set_shader_parameter("sweep_phase", 0.0)
	var mesh := QuadMesh.new()
	mesh.size=Vector2(8.4,1.04)
	mesh.material=material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = 24
	var i := 0
	for side in [-1,1]:
		for j in range(12):
			batch.set_instance_transform(i,board_transform(side,j))
			batch.set_instance_custom_data(i,tile_data(j))
			i+=1
	var holder := AnimatedBoard.new()
	holder.name = "StadiumAds"
	holder.multimesh = batch
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder
