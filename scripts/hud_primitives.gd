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
var regions:Array[Rect2]=[]
var committed_regions:Array[Rect2]=[]
var committed_vertices:=PackedVector2Array()
var bounds:=Rect2()
var committed_bounds:=Rect2()
var can_stream_positions:=false
# Small, bounded diagnostic counters: useful for regression proof without
# recording a frame history or allocating any per-frame telemetry.
var topology_rebuilds:=0
var vertex_updates:=0
var unchanged_frames:=0

func begin()->void:
	vertices.clear()
	regions.clear()

func quad(rect:Rect2,region:Rect2)->void:
	# Preserve vertex order and positions exactly, but defer UV/index work
	# until topology actually changes (red card, bench, lineup).
	bounds=rect if regions.is_empty() else bounds.merge(rect)
	regions.append(region)
	vertices.append(rect.position)
	vertices.append(rect.position+Vector2(rect.size.x,0))
	vertices.append(rect.position+rect.size)
	vertices.append(rect.position+Vector2(0,rect.size.y))

func rebuild_surface()->void:
	uvs.clear()
	indices.clear()
	for region in regions:
		var base:=uvs.size()
		uvs.append(region.position/SIZE)
		uvs.append((region.position+Vector2(region.size.x,0))/SIZE)
		uvs.append((region.position+region.size)/SIZE)
		uvs.append((region.position+Vector2(0,region.size.y))/SIZE)
		indices.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3]))
	mesh.clear_surfaces()
	var arrays:=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	topology_rebuilds+=1
	committed_regions.assign(regions)
	# ArrayMesh's actual 2D vertex format is two contiguous float32s.
	# If a renderer ever chooses another layout, use the old safe rebuild.
	var fmt:=mesh.surface_get_format(0)
	can_stream_positions=RenderingServer.mesh_surface_get_format_offset(fmt,vertices.size(),Mesh.ARRAY_VERTEX)==0 and RenderingServer.mesh_surface_get_format_vertex_stride(fmt,vertices.size())==8 and vertices.to_byte_array().size()==vertices.size()*8

func finish()->ArrayMesh:
	var same_topology:=mesh.get_surface_count()==1 and regions==committed_regions
	if same_topology and vertices==committed_vertices:
		unchanged_frames+=1
		return mesh
	if same_topology and can_stream_positions:
		mesh.surface_update_vertex_region(0,0,vertices.to_byte_array())
		vertex_updates+=1
	else:
		rebuild_surface()
	# Dynamic updates do not recalculate a mesh's bounds. Keep the exact
	# current 2D envelope, including an edge player/star after viewport resize.
	if bounds!=committed_bounds or not same_topology:
		mesh.custom_aabb=AABB(Vector3(bounds.position.x,bounds.position.y,-0.01),Vector3(bounds.size.x,bounds.size.y,0.02))
		committed_bounds=bounds
	committed_vertices=vertices.duplicate()
	return mesh
