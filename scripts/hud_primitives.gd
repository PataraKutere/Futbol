extends RefCounted
## A small mipmapped atlas for repeatable HUD vector primitives. Dynamic
## charge, all text, button hit zones and physical match stats stay live.
const TEXTURE=preload("res://assets/hud/broadcast_primitives.svg")
const SIZE:=Vector2(1024,1024)
const DAY:=Rect2(0,0,256,256)
const SUNSET:=Rect2(256,0,256,256)
const NIGHT:=Rect2(512,0,256,256)
const DISABLED:=Rect2(768,0,256,256)
const PRESSED:=Rect2(0,256,256,256)
const KNOB:=Rect2(256,256,256,256)
const SHOT_RING:=Rect2(512,256,256,256)
const SPRINT_RING:=Rect2(768,256,256,256)
const ANALOG:=Rect2(0,512,512,512)
const PITCH:=Rect2(516,516,504,300)
const BLUE:=Rect2(512,832,64,64)
const RED:=Rect2(576,832,64,64)
const BALL:=Rect2(640,832,64,64)
const STAR:=Rect2(704,832,64,64)

static func body_region(weather:String,enabled:bool,pressed:bool)->Rect2:
	if pressed: return PRESSED
	if not enabled: return DISABLED
	return NIGHT if weather=="night" else (SUNSET if weather=="sunset" else DAY)

static func centered(at:Vector2,extent:float)->Rect2:
	return Rect2(at-Vector2.ONE*extent,Vector2.ONE*extent*2.0)

## Screen order and overlap retained in a single indexed mesh: pitch, both
## teams in roster order, ball, then selected star. No new viewport or
## render-to-texture pass; this is a genuine one-surface atlas draw.
var mesh:=ArrayMesh.new()
var vertices:=PackedVector2Array()
var uvs:=PackedVector2Array()
var indices:=PackedInt32Array()

func begin()->void:
	vertices.clear()
	uvs.clear()
	indices.clear()

func quad(rect:Rect2,region:Rect2)->void:
	var base:=vertices.size()
	for local in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		vertices.append(rect.position+rect.size*local)
		uvs.append((region.position+region.size*local)/SIZE)
	indices.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3]))

func finish()->ArrayMesh:
	# Clear/replace the one surface instead of allocating an unbounded mesh
	# resource per redraw. Only 25 small quads in a full match.
	mesh.clear_surfaces()
	var arrays:=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
