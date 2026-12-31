extends SceneTree
const Player=preload("res://scripts/player.gd")
const Visual=preload("res://scripts/athlete_visuals.gd")
const Templates=preload("res://scripts/player_templates.gd")
var checks:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS ATHLETE_SURFACE ",label)
	else:
		failed+=1
		push_error("FAIL ATHLETE_SURFACE "+label)
func run()->void:
	var identities:=["arda","osimhen","mbappe","messi","ronaldo"]
	var landmark_profiles:Dictionary={}
	var hair_instances:Dictionary={}
	var skin_instances:Dictionary={}
	for id in identities:
		var data:=Templates.make(id)
		var a=Player.new()
		var b=Player.new()
		root.add_child(a)
		root.add_child(b)
		a.setup(0,Vector3.ZERO,false,int(data.number),data)
		b.setup(0,Vector3(2,0,0),false,int(data.number),data)
		var skin:ShaderMaterial=a.athlete_mesh.get_surface_override_material(0)
		var hair:MeshInstance3D=a.rig.find_child("FittedHair",true,false)
		var bhair:MeshInstance3D=b.rig.find_child("FittedHair",true,false)
		var kit:ShaderMaterial=a.athlete_mesh.get_surface_override_material(1)
		check(skin==b.athlete_mesh.get_surface_override_material(0) and hair.material_override==bhair.material_override and hair.mesh==bhair.mesh and kit==b.athlete_mesh.get_surface_override_material(1),"material and mesh caching "+id)
		check(skin.get_shader_parameter("hair_style")==data.hair and skin.get_shader_parameter("landmarks")==Visual.landmarks(data.face),"same hairline and actual selected landmarks "+id)
		check(a.athlete_mesh.mesh.get_surface_count()==5 and a.athlete_skeleton.get_bone_count()==14 and a.rig.find_children("*","MeshInstance3D",true,false).size()==2,"five body surfaces plus one scalp "+id)
		check(hair.material_override is ShaderMaterial and hair.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"opaque shared strand material, no hair shadow draw "+id)
		var vertices:PackedVector3Array=a.athlete_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=a.athlete_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var valid:=true
		for i in vertices.size():
			valid=valid and vertices[i].is_finite() and normals[i].is_finite() and absf(normals[i].length()-1.0)<0.01
		check(valid,"finite unit normals after facial morph "+id)
		landmark_profiles[skin.get_shader_parameter("landmarks")]=true
		hair_instances[hair.mesh]=true
		skin_instances[skin]=true
		check(kit.get_shader_parameter("shirt_no")==data.number and kit.shader.code.contains("textureGrad(digits") and kit.shader.code.contains("side_seam"),"jersey digits, seam and real material "+id)
		a.queue_free()
		b.queue_free()
	check(landmark_profiles.size()==5 and hair_instances.size()==5 and skin_instances.size()==5,"all five visibly distinct profiles")
	check(not Visual.face_shader.code.contains("571.0") and Visual.face_shader.code.contains("beard_mask") and Visual.face_shader.code.contains("hairline(local)"),"continuous beard replaces speckles; scalp blend integrated")
	check(Visual.hair_shader.code.contains("fwidth(direction)") and Visual.face_shader.code.contains("fwidth(local.x)"),"distance-filtered strand and skin detail")
	var shaved=Player.new()
	root.add_child(shaved)
	shaved.setup(0,Vector3.ZERO,false,9,{"hair":3,"face":1})
	check(shaved.rig.find_child("FittedHair",true,false)==null and shaved.athlete_mesh.get_surface_override_material(0).get_shader_parameter("hair_style")==3,"legacy shaved selection unaffected")
	var live_material:ShaderMaterial=shaved.athlete_mesh.get_surface_override_material(0)
	for i in range(120):
		Visual.skin(Color(float(i)/120.0,0.3,0.2),Color("#26201a"),0.0,i%8,i%4,i%8)
	check(Visual.skin_materials.size()<=Visual.MAX_SKIN_MATERIALS and shaved.athlete_mesh.get_surface_override_material(0)==live_material,"creator cache bounded without modifying live material")
	shaved.queue_free()
	await process_frame
	print("ATHLETE_SURFACE %d/%d passed"%[checks-failed,checks])
	quit(failed)
