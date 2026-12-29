extends SceneTree

const Player=preload("res://scripts/player.gd")
var checks:=0
var fails:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if ok:
		print("PASS JERSEY ",label)
	else:
		fails+=1
		push_error("FAIL JERSEY "+label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var img:Image=Player.make_digit_image()
	check(img!=null and not img.is_empty(),"vector atlas loads")
	if img==null or img.is_empty():
		quit(1)
		return
	check(img.get_size()==Vector2i(2048,512) and img.get_format()==Image.FORMAT_R8,"shared 2048x512 single-channel atlas")
	check(img.has_mipmaps() and img.get_mipmap_count()>=9,"full mip chain")
	var unique:Dictionary={}
	for i in range(10):
		var cell:=img.get_region(Rect2i(i*192,0,192,512))
		var antialias:=0
		var white:=0
		var padded:=true
		for x in range(192):
			for y in range(512):
				var v:=cell.get_pixel(x,y).r
				if v>0.0 and v<1.0: antialias+=1
				if v>0.9: white+=1
				if (x<8 or x>=184 or y<8 or y>=504) and v>0.01: padded=false
		var bytes:=cell.get_data()
		unique[hash(bytes)]=true
		check(white>2500 and antialias>60 and padded,"glyph %d has detailed antialiased outline and isolation"%i)
	check(unique.size()==10,"ten distinct numeric glyphs")
	var match_scene=load("res://main.tscn").instantiate()
	root.add_child(match_scene)
	await physics_frame
	match_scene.set_physics_process(false)
	var shared:Texture2D
	var shader:Shader
	var correct:=true
	var backs:=true
	var count:=0
	for p in match_scene.players:
		for surface in p.athlete_mesh.mesh.get_surface_count():
			var fabric=p.athlete_mesh.get_surface_override_material(surface)
			if fabric is ShaderMaterial and fabric.get_shader_parameter("shirt_no")==p.jersey_number:
				count+=1
				var tex:Texture2D=fabric.get_shader_parameter("digits")
				if shared==null:
					shared=tex
					shader=fabric.shader
				correct=correct and tex==shared and tex.get_size()==Vector2(2048,512) and fabric.shader==shader
				backs=backs and p.rig.find_children("*","Label3D",true,false).is_empty()
				var arrays:Array=p.athlete_mesh.mesh.surface_get_arrays(surface)
				var len_vertices:int=arrays[Mesh.ARRAY_VERTEX].size()
				var back_points:=0
				for j in range(len_vertices):
					var v:Vector3=arrays[Mesh.ARRAY_VERTEX][j]
					if v.z>0.01 and absf(v.x)<0.128 and v.y>1.14 and v.y<1.395:
						back_points+=1
				backs=backs and back_points>0
	check(correct and count==22,"all actual 22 athletes share same shader/atlas")
	check(backs,"back coverage on weighted shirt geometry, no Label3D")
	check(shader!=null and shader.code.contains("filter_linear_mipmap") and shader.code.contains("textureGrad"),"linear mipmap and continuous screen derivatives")
	var one:=Player.new()
	one.jersey_number=7
	var one_kit:ShaderMaterial=one.kit(Color("#1f2937"))
	var two:=Player.new()
	two.jersey_number=27
	var two_kit:ShaderMaterial=two.kit(Color.WHITE)
	check(one_kit.get_shader_parameter("shirt_no")==7 and two_kit.get_shader_parameter("shirt_no")==27,"single/double digit values")
	check(one_kit.get_shader_parameter("ink")==Color.WHITE and two_kit.get_shader_parameter("ink")==Color("#101d30"),"dark/light jersey contrast")
	check(one_kit==one.kit(Color("#1f2937")) and one_kit.shader==two_kit.shader and one_kit.get_shader_parameter("digits")==two_kit.get_shader_parameter("digits"),"material and texture caches reused")
	one.free()
	two.free()
	match_scene.queue_free()
	await process_frame
	print("JERSEY_QUALITY %d/%d passed"%[checks-fails,checks])
	quit(fails)
