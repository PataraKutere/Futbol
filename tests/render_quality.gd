extends SceneTree

const Net=preload("res://scripts/goal_net.gd")
const Loader=preload("res://scripts/scene_loading.gd")
const Turf=preload("res://turf.gdshader")
var failures:=0
var checks:=0

func check(condition:bool,label:String) -> void:
	checks+=1
	if condition: print("PASS RENDER ",label)
	else:
		failures+=1
		push_error("FAIL RENDER "+label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	check(ProjectSettings.get_setting("rendering/renderer/rendering_method")=="mobile","Mobile renderer unchanged")
	check(ProjectSettings.get_setting("application/run/max_fps")==60,"60 FPS target preserved")
	check(ProjectSettings.get_setting("rendering/anti_aliasing/quality/screen_space_aa")==Viewport.SCREEN_SPACE_AA_FXAA,"low-cost FXAA")
	check(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")==Viewport.MSAA_DISABLED and not ProjectSettings.get_setting("rendering/anti_aliasing/quality/use_taa"),"no expensive MSAA or TAA")
	check(float(ProjectSettings.get_setting("rendering/textures/default_filters/texture_mipmap_bias"))>=0.0 and float(ProjectSettings.get_setting("rendering/textures/default_filters/texture_mipmap_bias"))<=0.2,"small mip bias")
	check(Turf.code.contains("soft_noise") and Turf.code.contains("footprint") and Turf.code.contains("stripe("),"continuous turf detail and derivative-filtered field markings")
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_physics_process(false)
	var shadows:=scene.get_node_or_null("AthleteContactShadows") as MultiMeshInstance3D
	check(shadows!=null and shadows.multimesh.instance_count==22 and shadows.multimesh.visible_instance_count==22,"all player contact shadows share one draw batch")
	if shadows!=null:
		var athlete:CharacterBody3D=scene.players[0]
		var saved:=athlete.position
		athlete.position+=Vector3(2.0,0,1.0)
		shadows.update_shadows()
		# Dummy render backend does not retain instance matrices. Verify
		# the exact submitted CPU position here; Vulkan checks the actual
		# MultiMesh matrix in render_work_0190.
		var point:=shadows.to_global(shadows.last_positions[0])
		check(Vector2(point.x,point.z).distance_to(Vector2(athlete.position.x,athlete.position.z))<0.001 and absf(point.y-0.052)<0.001,"batched footprint tracks actual athlete on pitch")
		athlete.hide()
		shadows.update_shadows()
		check(shadows.multimesh.visible_instance_count==21,"hidden athlete shadow is removed without resizing mesh")
		athlete.show()
		athlete.position=saved
		shadows.update_shadows()
		check(shadows.multimesh.visible_instance_count==22,"returning athlete shadow restored")
	var turf_batches:=0
	for child in scene.get_children():
		if child is MultiMeshInstance3D and child.material_override is ShaderMaterial and child.material_override.shader==Turf:
			turf_batches+=1
	check(turf_batches==0,"no separate pitch strip mesh can overlap the continuous field")
	var surround:=scene.get_node_or_null("PitchRunoff") as MeshInstance3D
	check(surround!=null and surround.material_override is ShaderMaterial and surround.material_override.shader==Turf and surround.material_override.get_shader_parameter("runoff")==true and surround.material_override.get_shader_parameter("unified_pitch")==true,"single actual field mesh preserves runoff and filtered markings")
	check(scene.find_children("*","StaticBody3D",false,false).size()==7,"single field collider and six original goal colliders preserved")
	check(scene.stadium_atmosphere.detail.architecture_count>=400 and scene.stadium_atmosphere.detail.get_child_count()==3,"technical shelters reuse existing three stadium batches")
	var close_lens:float
	scene.controls.mode=0
	scene.restart=""
	scene.user.position=Vector3.ZERO
	scene.ball.position=Vector3(0,0.12,-2)
	scene.previous_mode=-1
	scene.camera_step(0)
	close_lens=scene.camera.fov
	var old_dir:Vector3=scene.camera.global_basis.x
	scene.ball.position=Vector3(0,0.12,-28)
	scene.previous_mode=-1
	scene.camera_step(0)
	check(scene.camera.fov>close_lens and scene.camera.global_basis.x.dot(old_dir)>0.999,"broadcast lens tightens near play without reversing screen input axes")
	var goal_frame:=scene.get_node_or_null("RoundGoalFrame") as MultiMeshInstance3D
	check(goal_frame!=null and goal_frame.multimesh.mesh is CylinderMesh and goal_frame.multimesh.instance_count==6,"six true rounded goal tubes share one render batch")
	check(scene.stadium_atmosphere.detail.architecture_count>400,"upper press-box structural geometry in original stadium batch")
	var home:Node3D
	var away:Node3D
	for child in scene.get_children():
		if child.has_meta("goal_net_side"):
			if float(child.get_meta("goal_net_side"))<0.0: home=child
			else: away=child
	check(is_instance_valid(home) and is_instance_valid(away),"actual match creates two filtered goal nets")
	if not is_instance_valid(home) or not is_instance_valid(away):
		quit(1)
		return
	check(home.get_child_count()==4 and away.get_child_count()==4,"four net surfaces each goal")
	var rear:MeshInstance3D=home.get_child(0)
	check(rear.mesh.size==Vector2(7.32,2.44) and is_equal_approx(rear.position.z,-54.5),"regulation rear net visual placement")
	check(rear.material_override==away.get_child(0).material_override,"shared net material per geometry type")
	check(rear.material_override.shader.code.contains("rope_integral") and rear.material_override.shader.code.contains("fwidth(q)"),"analytic antialias net coverage")
	check(rear.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and home.find_children("*","CollisionObject3D",true,false).is_empty(),"visual only no collision or shadow cost")
	check(Loader.open(self,"res://entry.tscn")==OK,"open real threaded loading")
	var overlay=get_first_node_in_group("scene_loading_overlay")
	check(overlay!=null and is_equal_approx(overlay.mask.modulate.a,0.0) and overlay.mask.color==Loader.NAVY,"short navy transition starts transparent")
	var logo:=overlay.find_child("LoadingEDOLogo",true,false) as TextureRect
	var context:=overlay.find_child("LoadingContext",true,false) as Label
	check(logo!=null and logo.texture!=null and logo.custom_minimum_size.x>=50.0 and context!=null and context.text=="KARİYER","actual branded loading panel matches destination")
	check(Loader.open(self,"res://entry.tscn")==ERR_BUSY,"duplicate navigation blocked")
	var loaded:=false
	var ready:=false
	var fade_seen:=false
	for i in range(360):
		await process_frame
		if not is_instance_valid(overlay):
			loaded=true
			break
		if overlay.resource_ready and not ready:
			ready=true
			check(overlay.bar.value==100.0 and overlay.reported_progress==1.0,"100 percent only after actual ResourceLoader completion")
		if overlay.fade_out and overlay.fade_out.is_running(): fade_seen=true
	check(loaded and ready and fade_seen,"actual resource loads and scene transition fades out")
	check(current_scene!=null and current_scene.scene_file_path=="res://entry.tscn","real scene navigation completes")
	scene.queue_free()
	await process_frame
	print("RENDER_QUALITY %d/%d passed"%[checks-failures,checks])
	quit(failures)
