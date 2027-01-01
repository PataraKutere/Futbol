extends SceneTree
const Turf=preload("res://turf.gdshader")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:print("PASS PITCH_SEAMS_250 ",label)
	else:failures+=1;push_error("FAIL PITCH_SEAMS_250 "+label)
func sample(img:Image,cam:Camera3D,world:Vector3)->float:
	var pt:=cam.unproject_position(world)
	var at:=Vector2i(roundi(pt.x),roundi(pt.y)).clamp(Vector2i.ONE,img.get_size()-Vector2i(2,2))
	var total:=0.0
	for dx in [-1,0,1]:
		for dy in [-1,0,1]:
			total+=img.get_pixel(at.x+dx,at.y+dy).get_luminance()
	return total/9.0
func run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	scene.set_physics_process(false)
	scene.set_process(false)
	var field:=scene.get_node_or_null("PitchRunoff") as MeshInstance3D
	check(field!=null and field.mesh is BoxMesh and field.mesh.size==Vector3(80,0.3,120),"original continuous pitch dimensions")
	check(field.material_override.shader==Turf and field.material_override.get_shader_parameter("unified_pitch") and field.material_override.get_shader_parameter("runoff"),"actual unified shader with existing runoff")
	var surfaces:=0
	for child in scene.get_children():
		if child is MeshInstance3D or child is MultiMeshInstance3D:
			if child.material_override is ShaderMaterial and child.material_override.shader==Turf: surfaces+=1
	check(surfaces==1,"exactly one actual turf mesh, no potentially overlapping bands")
	check(scene.find_children("*","StaticBody3D",false,false).size()==7,"original field and goal collision bodies retained")
	check(Turf.code.contains("band_light") and Turf.code.contains("pitch_blend") and Turf.code.count("textureGrad(")==3,"filtered band transition with same texture sample sites")
	if "--render-proof" in OS.get_cmdline_user_args():
		check(RenderingServer.get_rendering_device()!=null and RenderingServer.get_current_rendering_driver_name()=="vulkan","actual Mobile Vulkan required")
		scene.controls.hide()
		for child in scene.get_children():
			if child is Node3D and child!=field and child!=scene.camera and child!=scene.stadium_atmosphere:
				child.hide()
		# Actual projected ground samples at each non-marking mowing seam.
		var cam:Camera3D=scene.camera
		cam.projection=Camera3D.PROJECTION_ORTHOGONAL
		cam.size=112.0
		cam.position=Vector3(0,90,0)
		cam.look_at(Vector3.ZERO,Vector3.FORWARD)
		for mode in ["day","sunset","night"]:
			scene.apply_atmosphere(mode)
			for scale_value in [1.0,0.75]:
				root.scaling_3d_scale=scale_value
				for i in 12: await process_frame
				await RenderingServer.frame_post_draw
				var img:=root.get_texture().get_image()
				var minimum:=1.0
				var contrast:=0.0
				for z in [-45.0,-37.5,-30.0,-22.5,-15.0,-7.5,7.5,15.0,22.5,30.0,37.5,45.0]:
					# x=24 is beyond penalty box and centre-circle markings.
					var across:=sample(img,cam,Vector3(24,0,z))
					var before:=sample(img,cam,Vector3(24,0,z-1.0))
					var after:=sample(img,cam,Vector3(24,0,z+1.0))
					minimum=minf(minimum,across/maxf(0.001,minf(before,after)))
					contrast=maxf(contrast,absf(before-after))
				print("PITCH_SEAMS_VULKAN ",mode," scale=",scale_value," min_boundary_ratio=",minimum," band_contrast=",contrast)
				check(minimum>=0.72 and contrast>=0.01,"real field boundary has no dark gap "+mode+" "+str(scale_value))
				if scale_value==1.0:
					var out:="user://pitch_seams_250/"
					DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
					check(img.save_png(out+mode+".png")==OK,"real seam capture "+mode)
		root.scaling_3d_scale=1.0
	scene.queue_free()
	await process_frame
	print("PITCH_SEAMS_250 %d/%d"%[checks-failures,checks])
	quit(failures)
