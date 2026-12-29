extends RefCounted
## All advertising boards share one texture, mesh and material. Instance custom
## data selects the artwork row without 24 independently generated font labels.
const ARTWORK = preload("res://assets/stadium_ads.png")
const BOARD_SHADER = """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying float tile;
void vertex() {
	tile = floor(INSTANCE_CUSTOM.r * 2.0 + 0.5);
}
void fragment() {
	// Half-texel inset prevents bleeding from adjacent artwork rows.
	vec2 atlas_uv = vec2(mix(0.5/1024.0, 1023.5/1024.0, UV.x),
		(tile + mix(0.5/128.0, 127.5/128.0, UV.y)) / 3.0);
	ALBEDO = texture(atlas, atlas_uv).rgb;
}
"""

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
	var holder := MultiMeshInstance3D.new()
	holder.name = "StadiumAds"
	holder.multimesh = batch
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder
