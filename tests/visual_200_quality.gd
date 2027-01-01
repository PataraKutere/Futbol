extends SceneTree
const Crest=preload("res://scripts/crest_surface.gd")
const Player=preload("res://scripts/player.gd")
const Visual=preload("res://scripts/athlete_visuals.gd")
const Identity=preload("res://scripts/club_identity.gd")
var checks:=0
var fails:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS VISUAL_200 ",label)
	else:
		fails+=1
		push_error("FAIL VISUAL_200 "+label)
func plant_transition(angle:float)->float:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	p.locomotion.phase=0.20
	p.locomotion.stance=0.62
	p.rig.rotation.y=0.0
	p.pose_leg(0,0.10,0.0)
	p.sync_skin()
	p.athlete_skeleton.force_update_all_bone_transforms()
	var original:Quaternion=Quaternion.from_euler(p.legs[0].rotation)
	p.planted[0]=true
	p.plant_anchor[0]=p.ankle_world(0)+Vector3(0.02,0,0.11)
	p.plant_forward[0]=Vector3.FORWARD.rotated(Vector3.UP,angle)
	p.plant_previous=Vector3(0,0,0.01)
	p.update_foot_anchors(2.0)
	var change:float=original.angle_to(Quaternion.from_euler(p.legs[0].rotation))
	p.free()
	return change
func real_toe_off()->void:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	p.locomotion.phase=0.20
	p.locomotion.stance=0.62
	p.pose_leg(0,0.10,0.0)
	p.sync_skin()
	p.athlete_skeleton.force_update_all_bone_transforms()
	var gait:Vector3=p.ankle_world(0)
	p.planted[0]=true
	p.plant_anchor[0]=gait+Vector3(0.02,0,0.11)
	p.plant_forward[0]=Vector3.FORWARD.rotated(Vector3.UP,0.77)
	p.plant_previous=Vector3(0,0,0.01)
	p.update_foot_anchors(2.0)
	p.sync_skin()
	p.athlete_skeleton.force_update_all_bone_transforms()
	var weight:float=p.plant_release_weight[0]
	check(not p.planted[0] and p.plant_releasing[0] and weight>0.0 and weight<1.0 and absf(p.ankle_world(0).y-gait.y)<0.03,"toe-off releases contact while actual ankle remains on stance plane")
	p.plant_forward[0]=Vector3.FORWARD
	p.position.z-=0.015
	p.pose_leg(0,0.08,0.0)
	p.update_foot_anchors(2.0)
	check(not p.planted[0] and p.plant_releasing[0] and p.plant_release_weight[0]<=weight,"released support cannot reattach before a new swing")
	p.locomotion.phase=0.78
	p.position.z-=0.015
	p.update_foot_anchors(2.0)
	check(not p.planted[0] and not p.plant_releasing[0],"next airborne swing clears release state")
	p.locomotion.phase=0.12
	p.position.z-=0.015
	p.pose_leg(0,0.12,0.0)
	p.update_foot_anchors(2.0)
	p.sync_skin()
	p.athlete_skeleton.force_update_all_bone_transforms()
	check(p.planted[0] and p.ankle_world(0).distance_to(p.plant_anchor[0])<0.015,"new stance attaches with full spatial IK")
	p.free()
func run()->void:
	var source:=Image.create_empty(96,64,false,Image.FORMAT_RGBA8)
	source.fill(Color.WHITE)
	source.fill_rect(Rect2i(21,7,54,50),Color("#153454"))
	source.fill_rect(Rect2i(29,17,38,30),Color.WHITE)
	source.fill_rect(Rect2i(41,21,14,22),Color("#b03838"))
	var original_bytes:=source.save_png_to_buffer()
	var clean:=Crest.prepared(source)
	check(clean.get_pixel(0,0).a==0.0 and clean.get_pixel(clean.get_width()/2,clean.get_height()/2).a==1.0,"connected neutral matte removed, emblem remains")
	check(clean.get_pixel(11,14).a==1.0 and clean.get_pixel(11,14).r>0.9,"interior white remains opaque")
	check(source.save_png_to_buffer()==original_bytes,"source PNG unchanged")
	check(clean.has_mipmaps() and clean.get_width()/float(clean.get_height())>1.0,"actual aspect retained and mipmaps")
	var rectangular:=Image.create_empty(80,40,false,Image.FORMAT_RGBA8)
	rectangular.fill(Color("#e5e5e5"))
	check(Crest.prepared(rectangular).detect_alpha()==Image.ALPHA_NONE,"uniform neutral rectangular art not erased")
	var color_bg:=Image.create_empty(80,40,false,Image.FORMAT_RGBA8)
	color_bg.fill(Color("#174a85"))
	color_bg.fill_rect(Rect2i(20,5,40,30),Color.WHITE)
	check(Crest.prepared(color_bg).detect_alpha()==Image.ALPHA_NONE,"non-neutral corner background preserved")
	var alpha:=Image.create_empty(80,40,false,Image.FORMAT_RGBA8)
	alpha.fill(Color.TRANSPARENT)
	alpha.fill_rect(Rect2i(20,5,40,30),Color.WHITE)
	check(Crest.prepared(alpha).get_used_rect().size==Vector2i(40,30),"authentic alpha silhouette retained")
	var badge:=ImageTexture.create_from_image(clean)
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false,9,{"height":155,"weight":100,"face":3,"hair":4},Color("#2866a0"),{"badge":badge})
	var mat:ShaderMaterial=p.athlete_mesh.get_surface_override_material(1)
	check(mat.get_shader_parameter("club_badge_tex")==badge and is_equal_approx(mat.get_shader_parameter("badge_aspect"),float(clean.get_width())/clean.get_height()),"actual shirt material uses normalized non-square crest")
	check(mat.shader.code.contains("textureGrad(club_badge_tex") and mat.shader.code.contains("logo.a"),"filtered alpha decal in existing shirt surface")
	var short_world:Vector3=p.rig.scale*p.athlete_skeleton.get_bone_pose_scale(p.head_bone)/Visual.face_scale(3)
	var old_short:Vector3=p.rig.scale
	check(absf(short_world.x-1.0)<absf(old_short.x-1.0) and absf(short_world.y-1.0)<absf(old_short.y-1.0),"short heavy athlete head proportions moderated")
	check(is_equal_approx(p.get_child(0).shape.height,1.55),"actual capsule and saved height unchanged")
	p.queue_free()
	var tall=Player.new()
	root.add_child(tall)
	tall.setup(0,Vector3.ZERO,false,9,{"height":200,"weight":48,"face":4,"hair":5})
	var tall_world:Vector3=tall.rig.scale*tall.athlete_skeleton.get_bone_pose_scale(tall.head_bone)/Visual.face_scale(4)
	check(absf(tall_world.x-1.0)<absf(tall.rig.scale.x-1.0) and absf(tall_world.y-1.0)<absf(tall.rig.scale.y-1.0),"tall light athlete head remains adult-proportioned")
	check(is_equal_approx(tall.get_child(0).shape.height,2.0) and tall.athlete_skeleton.get_bone_count()==14,"tall capsule, skin rig unchanged")
	var lock:=plant_transition(0.0)
	var soften:=plant_transition(0.77)
	var release:=plant_transition(0.86)
	print("PLANT_TRANSITION full=",lock," soft=",soften," released=",release)
	check(lock>0.02 and soften>0.0 and soften<lock and release<0.001,"actual weighted stance solution tapers before yaw release")
	real_toe_off()
	tall.queue_free()
	await process_frame
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	scene.set_physics_process(false)
	check(scene.players.size()==22 and scene.presentation_goal_nets.size()==2,"real match entry 22 athletes and both nets")
	var net:MeshInstance3D=scene.presentation_goal_nets[0].get_child(0)
	check(not net.material_override.shader.code.contains("render_mode unshaded") and net.material_override.shader.code.contains("EMISSION="),"net lit by actual stadium, restrained ambient readability")
	check(scene.presentation_goal_nets[0].get_child_count()==4 and scene.presentation_goal_nets[1].get_child_count()==4 and not scene.presentation_goal_nets[0].is_processing(),"same 8 net surfaces, idle no update")
	scene.queue_free()
	await process_frame
	print("VISUAL_200 %d/%d passed"%[checks-fails,checks])
	quit(fails)
