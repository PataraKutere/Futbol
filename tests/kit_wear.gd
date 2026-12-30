extends SceneTree
const Player=preload("res://scripts/player.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if ok: print("PASS KIT_WEAR ",label)
	else:
		failures+=1
		push_error("FAIL KIT_WEAR "+label)

func _initialize() -> void:
	call_deferred("run")

func material_of(p) -> ShaderMaterial:
	for surface in p.athlete_mesh.mesh.get_surface_count():
		var material=p.athlete_mesh.get_surface_override_material(surface)
		if material is ShaderMaterial and material.get_shader_parameter("shirt_no")!=null:
			return material
	return null

func run() -> void:
	check(Player.wear_amount(0.0,1.0)==0.0,"fresh dry kit at kickoff")
	check(Player.wear_amount(5.0,0.2)==0.0,"short exertion doesn't immediately soak kit")
	check(Player.wear_amount(190.0,0.25)>Player.wear_amount(60.0,0.25),"actual elapsed time increases sweat")
	check(Player.wear_amount(190.0,0.25)>Player.wear_amount(190.0,0.95),"actual fatigue affects fabric")
	check(Player.wear_amount(240.0,1.0)<0.2,"rested late athlete has only subtle dampness")
	check(Player.wear_amount(240.0,0.0)<=1.0 and Player.wear_amount(-5.0,2.0)==0.0,"wear stays bounded")
	check(Player.wear_amount(0.0,1.0,0.6)>0.0 and Player.wear_amount(0.0,1.0,0.0)==0.0,"optional supplied wetness only; default is dry")
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_physics_process(false)
	var player=scene.user
	var other=scene.players[1] if scene.players[1]!=player else scene.players[2]
	var shirt:ShaderMaterial=material_of(player)
	check(shirt!=null and shirt.shader.code.contains("instance uniform float match_wear"),"wear is a spatial per-instance uniform")
	check(shirt.shader.code.contains("0.18*damp") and shirt.shader.code.contains("ROUGHNESS=mix(0.78,0.69,damp)"),"bounded subtle darkening and non-glossy roughness")
	check(shirt.shader.code.find("0.18*damp")<shirt.shader.code.find("ALBEDO=mix(ALBEDO,ink.rgb,mark)"),"number ink remains unaffected")
	check(shirt.get_shader_parameter("digits").get_size()==Vector2(2048,512),"existing high-resolution number atlas")
	var material_count:int=Player.kits.size()
	var original_material:ShaderMaterial=shirt
	var mesh_count:int=player.rig.find_children("*","MeshInstance3D",true,false).size()
	var stamina:float=player.stamina
	player.set_match_wear(200.0,0.25)
	other.set_match_wear(200.0,0.85)
	check(player.match_wear>other.match_wear and player.match_wear>0.5,"individual athlete wear")
	check(player.stamina==stamina,"wear does not alter gameplay stamina")
	check(material_of(player)==original_material and Player.kits.size()==material_count and player.rig.find_children("*","MeshInstance3D",true,false).size()==mesh_count,"no new material, mesh or draw surface")
	# Actual uniform values are queryable only on a renderer-backed mesh.
	if DisplayServer.get_name()!="headless":
		check(is_equal_approx(float(player.athlete_mesh.get_instance_shader_parameter("match_wear")),player.match_wear),"renderer receives individual moisture")
		check(is_equal_approx(float(other.athlete_mesh.get_instance_shader_parameter("match_wear")),other.match_wear),"renderer receives independent moisture")
	player.set_match_wear(0.0,1.0)
	check(player.match_wear==0.0 and other.match_wear>0.0,"kickoff resets one kit independently")
	var same_kit:=Player.new()
	same_kit.jersey_number=player.jersey_number
	check(same_kit.kit(player.shirt)==original_material,"same kit material cache preserved")
	same_kit.free()
	scene.queue_free()
	await process_frame
	print("KIT_WEAR %d/%d passed"%[checks-failures,checks])
	quit(failures)
