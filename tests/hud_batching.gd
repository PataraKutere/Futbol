extends SceneTree
const Atlas=preload("res://scripts/hud_primitives.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS HUD_BATCHING ",label)
	else:
		failures+=1
		push_error("FAIL HUD_BATCHING "+label)
func run()->void:
	# Rasterize the actual authored SVG through Godot's SVG decoder, even
	# under headless dummy. No fake screenshot or fabricated GPU number.
	var image:=Image.new()
	check(image.load_svg_from_string(FileAccess.get_file_as_string("res://assets/hud/broadcast_primitives.svg"))==OK and image.get_size()==Vector2i(1024,1024),"actual atlas SVG parses at 1024 square")
	for region in [Atlas.DAY,Atlas.SUNSET,Atlas.NIGHT,Atlas.DISABLED,Atlas.PRESSED,Atlas.KNOB,Atlas.ANALOG,Atlas.BLUE,Atlas.RED,Atlas.BALL,Atlas.STAR]:
		var center:=Vector2i(region.get_center())
		check(image.get_pixelv(center).a>0.1 and image.get_pixelv(Vector2i(region.position+Vector2(1,1))).a<0.04,"rasterized sprite visible with transparent gutter at "+str(region.position))
	check(image.get_pixelv(Vector2i(Atlas.DAY.get_center())).a>image.get_pixelv(Vector2i(Atlas.NIGHT.get_center())).a,"real day/night glass opacity variants")
	# A real decoded highlight-to-shadow gradient rather than a flat tint.
	var top:=image.get_pixelv(Vector2i(Atlas.DAY.position+Vector2(128,63)))
	var bottom:=image.get_pixelv(Vector2i(Atlas.DAY.position+Vector2(128,193)))
	check(top.get_luminance()>bottom.get_luminance()+0.055 and top.a>0.60 and bottom.a>0.60,"glass face has visible depth and retains opacity")
	check(image.get_pixelv(Vector2i(Atlas.BLUE.get_center())).b>0.8 and image.get_pixelv(Vector2i(Atlas.RED.get_center())).r>0.8,"actual blue/red minimap sprites")
	var shot_at:=Vector2i(Atlas.SHOT_RING.position+Vector2(128,16))
	check(image.get_pixelv(shot_at).a>0.1,"idle multicolor shot ring rasterized")
	check(Atlas.body_region("day",true,false)==Atlas.DAY and Atlas.body_region("night",true,false)==Atlas.NIGHT and Atlas.body_region("sunset",true,false)==Atlas.SUNSET and Atlas.body_region("day",false,false)==Atlas.DISABLED and Atlas.body_region("day",true,true)==Atlas.PRESSED,"live body variant selector")
	Career.session={}
	Profile.current=Profile.defaults()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var h=m.controls
	m.restart=""
	m.carrier=m.user
	# Trigger the production redraw; actual minimap builds one underlying
	# indexed triangle surface for pitch + 22 players + ball + selected star.
	h.queue_redraw()
	await process_frame
	await process_frame
	var b=h.radar_batch
	check(b.vertices.size()==100 and b.uvs.size()==100 and b.indices.size()==150,"one 25-quad radar mesh, 100 vertices and 50 triangles")
	check(b.mesh.get_surface_count()==1,"actual one indexed triangle surface")
	var expected:Vector2=h.radar_point(m.players[0].position)
	var v:Vector2=(b.vertices[4]+b.vertices[6])*0.5
	check(v.is_equal_approx(expected),"first marker exactly follows production radar projection")
	check(b.uvs[4].is_equal_approx(Atlas.BLUE.position/Atlas.SIZE) and b.uvs[48].is_equal_approx(Atlas.RED.position/Atlas.SIZE),"both team marker UVs correct in roster order")
	check(b.uvs[92].is_equal_approx(Atlas.BALL.position/Atlas.SIZE) and b.uvs[96].is_equal_approx(Atlas.STAR.position/Atlas.SIZE),"ball and selected star remain final overlaid quads")
	var old_mesh=b.mesh
	m.players[0].position=Vector3(20,0.02,23)
	h.queue_redraw()
	await process_frame
	await process_frame
	check(h.radar_batch.mesh==old_mesh and h.radar_batch.mesh.get_surface_count()==1,"same bounded mesh resource reused")
	v=(b.vertices[4]+b.vertices[6])*0.5
	check(v.is_equal_approx(h.radar_point(m.players[0].position)) and not v.is_equal_approx(expected),"live marker moves after real player position change")
	m.queue_free()
	await process_frame
	print("HUD_BATCHING %d/%d passed"%[checks-failures,checks])
	quit(failures)
