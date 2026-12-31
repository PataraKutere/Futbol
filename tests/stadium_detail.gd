extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("STADIUM_DETAIL "+message)
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	var detail=m.stadium_atmosphere.detail
	check(detail!=null and detail.get_child_count()==3,"exactly three shared render batches")
	var side:=detail.get_node("SideSpectators") as MultiMeshInstance3D
	var ends:=detail.get_node("EndSpectators") as MultiMeshInstance3D
	var architecture:=detail.get_node("StadiumArchitecture") as MultiMeshInstance3D
	check(side.multimesh.instance_count>800 and side.multimesh.instance_count<1100,"side stands visibly occupied")
	check(ends.multimesh.instance_count>330 and ends.multimesh.instance_count<490,"end stands visibly occupied")
	var person_triangles:int=(side.multimesh.mesh as ArrayMesh).surface_get_array_len(0)/3
	check(person_triangles==18 and ends.multimesh.mesh==side.multimesh.mesh,"same compact 18-triangle person resource")
	var geometry:Array=(side.multimesh.mesh as ArrayMesh).surface_get_arrays(0)
	var vertices:PackedVector3Array=geometry[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=geometry[Mesh.ARRAY_NORMAL]
	var head_width:=0.0
	var max_head_y:=0.0
	var normal_ok:=true
	for i in vertices.size():
		normal_ok=normal_ok and absf(normals[i].length()-1.0)<0.01
		if i>=30:
			head_width=maxf(head_width,absf(vertices[i].x)*2.0)
			max_head_y=maxf(max_head_y,vertices[i].y)
	check(head_width>=0.16 and head_width<0.21 and max_head_y<0.70 and normal_ok,"actual smaller human head and smooth unit normals without extra geometry")
	var triangle_budget:=int(detail.spectator_count*person_triangles+detail.architecture_count*12)
	check(triangle_budget<31000,"extra geometry under 31k triangles")
	for batch in [side,ends,architecture]:
		check(batch.multimesh.use_colors and batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and batch.get_child_count()==0,"instance variation, no shadow or per-person nodes")
	check(detail.find_children("*","PhysicsBody3D",true,false).is_empty() and detail.find_children("*","CollisionShape3D",true,false).is_empty(),"no collisions from cosmetic layer")
	var ball_pos:Vector3=m.ball.position
	var score:Array=m.score.duplicate()
	var before:Color=side.material_override.albedo_color
	check(m.apply_atmosphere("night") and side.material_override.albedo_color.get_luminance()<before.get_luminance(),"crowd follows existing atmosphere tint")
	check(m.apply_atmosphere("day") and side.material_override.albedo_color.is_equal_approx(before),"day restores shared material")
	check(m.score==score and m.ball.position==ball_pos and m.players.size()==22,"presentation leaves actual match untouched")
	print("STADIUM_DETAIL spectators=",detail.spectator_count," side=",side.multimesh.instance_count," ends=",ends.multimesh.instance_count," architecture=",detail.architecture_count," triangles=",triangle_budget," groups=",detail.get_child_count()," ",checks-failures,"/",checks)
	m.queue_free()
	await process_frame
	quit(1 if failures else 0)
