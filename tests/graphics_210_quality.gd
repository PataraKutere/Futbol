extends SceneTree
const Turf=preload("res://turf.gdshader")
const Atmosphere=preload("res://scripts/stadium_atmosphere.gd")
var checks:=0
var fails:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS GRAPHICS_210 ",label)
	else:
		fails+=1
		push_error("FAIL GRAPHICS_210 "+label)
func stripe(d:float,half_width:float,foot:float)->float:
	var w:=maxf(foot,0.002)
	return clampf((minf(d+w*0.5,half_width)-maxf(d-w*0.5,-half_width))/w,0,1)
func rect_edge(p:Vector2,c:Vector2,h:Vector2)->float:
	var d:Vector2=(p-c).abs()-h
	return absf(d.max(Vector2.ZERO).length()+minf(maxf(d.x,d.y),0))
func paint(p:Vector2,foot:float,filtered:bool)->float:
	var m:=p.abs()
	var pad:=0.20+foot
	var d:=minf(absf(m.x-33.94),absf(m.y-52.44))
	d=minf(d,m.y)
	if not filtered or (m.x<=9.15+pad and m.y<=9.15+pad):
		d=minf(d,absf(p.length()-9.15))
	if not filtered or (m.y>=36.0-pad and m.x<=20.16+pad):
		d=minf(d,rect_edge(m,Vector2(0,44.22),Vector2(20.16,8.22)))
		if not filtered or (m.y>=47.0-pad and m.x<=9.16+pad):
			d=minf(d,rect_edge(m,Vector2(0,49.72),Vector2(9.16,2.72)))
	if not filtered or (m.y>=32.35-pad and m.y<=36.0+pad and m.x<=9.15+pad):
		d=minf(d,maxf(absf((m-Vector2(0,41.5)).length()-9.15),m.y-36.0))
	if not filtered or (m.x>=33.0-pad and m.y>=51.5-pad):
		d=minf(d,absf((m-Vector2(34,52.5)).length()-1.0))
	var spot:=0.0
	if not filtered or (m.x<=0.115+pad and (m.y<=0.115+pad or absf(m.y-41.5)<=0.115+pad)):
		spot=1.0-smoothstep(0.115-foot*0.5,0.115+foot*0.5,minf(p.length(),(m-Vector2(0,41.5)).length()))
	return maxf(stripe(d,0.055,foot),spot)
func run()->void:
	# Compare original exact marking mask to spatially gated version on
	# field-wide and marking-specific samples at close and far footprints.
	var rng:=RandomNumberGenerator.new()
	rng.seed=210
	var error:=0.0
	var samples:=0
	for footprint in [0.002,0.02,0.1,0.5,1.4]:
		for i in 12000:
			var x:=rng.randf_range(-34.0,34.0)
			var z:=rng.randf_range(-52.5,52.5)
			if i%5==0: z=36.0+rng.randf_range(-0.8,0.8)
			elif i%5==1: z=47.0+rng.randf_range(-0.8,0.8)
			elif i%5==2: x=20.16+rng.randf_range(-0.8,0.8)
			elif i%5==3: x=9.15+rng.randf_range(-0.8,0.8)
			var point:=Vector2(x,z)
			error=maxf(error,absf(paint(point,footprint,false)-paint(point,footprint,true)))
			samples+=1
	check(error<0.00001 and samples==60000 and Turf.code.contains("pad=0.20+footprint"),"all 60000 paint masks identical; only out-of-range SDF skipped")
	print("GRAPHICS_210_MASK samples=",samples," max_error=",error)
	# Directly inspect the same imported shirt primitive, not only its
	# metadata. The prior chest had five sharply sideways/backward normals
	# around the anatomical imprint. The draped front must be smooth.
	var athlete:Node=load("res://assets/athlete.glb").instantiate()
	var body:Mesh=athlete.find_children("*","MeshInstance3D",true,false)[0].mesh
	var shirt:Array=body.surface_get_arrays(1)
	var vertices:PackedVector3Array=shirt[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=shirt[Mesh.ARRAY_NORMAL]
	var total_normal:=0.0
	var minimum:=1.0
	var panel_samples:=0
	for v in vertices.size():
		var pos:=vertices[v]
		if absf(pos.x)<0.12 and pos.y>1.12 and pos.y<1.35 and pos.z< -0.085:
			total_normal-=normals[v].z
			minimum=minf(minimum,-normals[v].z)
			panel_samples+=1
	var average:=total_normal/float(maxi(panel_samples,1))
	print("GRAPHICS_210_DRAPE actual_panel_vertices=",panel_samples," avg_front_normal=",average," minimum_front_normal=",minimum)
	check(panel_samples>=95 and average>0.94 and minimum>0.75,"actual jersey front normals no anatomical spikes")
	check(body.get_surface_count()==5 and body.surface_get_array_index_len(1)/3>0,"original weighted kit surface retained")
	athlete.free()
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_physics_process(false)
	var detail=scene.stadium_atmosphere.detail
	var noise:=Turf.get_default_texture_parameter("turf_noise") as Texture2D
	check(noise!=null and noise.get_size()==Vector2(256,256) and noise.get_image().has_mipmaps(),"actual shared 256² mipmapped terrain data bound before pitch")
	check(Turf.code.contains("textureGrad(turf_noise") and not Turf.code.contains("float grain("),"one filtered texture sample replaces per-octave lattice hashes")
	var side:MultiMeshInstance3D=detail.get_node("SideSpectators")
	var architecture:MultiMeshInstance3D=detail.get_node("StadiumArchitecture")
	var other:=Atmosphere.new()
	root.add_child(other)
	await process_frame
	var other_side:MultiMeshInstance3D=other.detail.get_node("SideSpectators")
	var other_arch:MultiMeshInstance3D=other.detail.get_node("StadiumArchitecture")
	check(side.multimesh.mesh==other_side.multimesh.mesh and architecture.multimesh.mesh==other_arch.multimesh.mesh,"immutable stadium meshes reused across independent venues")
	check(side.multimesh!=other_side.multimesh and side.material_override!=other_side.material_override,"real instance buffers and atmosphere materials not shared")
	var before:Color=side.material_override.albedo_color
	other.apply_mode("night")
	check(side.material_override.albedo_color==before and other_side.material_override.albedo_color!=before,"night lighting remains local per stadium")
	check(detail.get_child_count()==3 and detail.spectator_count*18+detail.architecture_count*12<31000,"original three stadium batches and triangle ceiling")
	other.queue_free()
	var shadow=scene.get_node("AthleteContactShadows")
	shadow.set_process(false)
	shadow.update_shadows()
	var actor=scene.players[0]
	var original:Vector3=actor.position
	var writes:int=shadow.matrix_uploads
	for i in 80:
		actor.position=original+Vector3(0.0007 if i%2==0 else -0.0007,0,0)
		shadow.update_shadows()
	check(shadow.matrix_uploads==writes,"80 subpixel shadow jitters cause zero buffer uploads")
	actor.position=original+Vector3(0.02,0,0)
	shadow.update_shadows()
	check(shadow.matrix_uploads==writes+1 and absf(shadow.last_positions[0].x-actor.position.x)<0.001,"real movement submitted to exact shadow buffer")
	var next_shadow=shadow.get_script().new()
	scene.add_child(next_shadow)
	next_shadow.configure(scene.players)
	check(next_shadow.multimesh.mesh==shadow.multimesh.mesh and next_shadow.material_override==shadow.material_override and next_shadow.multimesh!=shadow.multimesh,"shadow mesh and shader shared, independent submissions")
	scene.queue_free()
	await process_frame
	print("GRAPHICS_210_QUALITY %d/%d passed"%[checks-fails,checks])
	quit(fails)
