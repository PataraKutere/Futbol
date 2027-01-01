extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Facility=preload("res://scripts/training_facility.gd")
const Creator=preload("res://scripts/creator.gd")
var failures:=0
var checks:=0
var render_proof:=false
var captures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS TRAINING_FACILITY ",label)
	else:
		failures+=1
		push_error("TRAINING_FACILITY "+label)
func frames(count:int)->void:
	for i in count: await process_frame
func inspect_facility(facility:Node3D,context:String)->void:
	check(is_instance_valid(facility) and facility.name=="TrainingFacility" and facility.find_children("*","CollisionObject3D",true,false).is_empty(),context+" facility is purely visual")
	check(facility.find_child("TrainingTurf",true,false).material_override is ShaderMaterial and facility.find_child("AcademyPavilion",true,false) is MultiMeshInstance3D,context+" grass and actual academy architecture")
	check(facility.find_child("TrainingFencePosts",true,false) is MultiMeshInstance3D and facility.find_child("AcademyTrees",true,false) is MultiMeshInstance3D,context+" bounded instanced enclosure and trees")
	check(facility.find_child("TrainingGoalNet",true,false).get_child_count()==4 and not facility.is_processing(),context+" actual shared net and no idle process")
	check(facility.find_children("*","MultiMeshInstance3D",true,false).size()<=24,context+" bounded visual batches")
func capture(id:String,view:Viewport=root)->void:
	if not render_proof: return
	await RenderingServer.frame_post_draw
	var image:=view.get_texture().get_image()
	var valid:=image!=null and not image.is_empty()
	var green:=0
	var min_luma:=1.0
	var max_luma:=0.0
	if valid:
		for x in range(4,image.get_width(),11):
			for y in range(4,image.get_height(),11):
				var color:=image.get_pixel(x,y)
				if color.g>color.r*1.12 and color.g>color.b*1.13 and color.g>0.13: green+=1
				min_luma=minf(min_luma,color.get_luminance())
				max_luma=maxf(max_luma,color.get_luminance())
		valid=max_luma-min_luma>0.24 and green>30
	var folder:="user://visual_training_facility_210/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var saved:bool=image!=null and image.save_png(folder+id+".png")==OK
	check(valid and saved,"rendered turf, contrasting facility and target "+id)
	if view!=root:
		var full:=root.get_texture().get_image()
		check(full!=null and full.save_png(folder+id+"_screen.png")==OK,"full production screen "+id)
	captures+=1
	print("TRAINING_FACILITY_VULKAN ",id," green=",green," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func run()->void:
	render_proof="--render-proof" in OS.get_cmdline_user_args()
	root.size=Vector2i(1280,576)
	Profile.save_path="user://training_facility_new_profile.json"
	Career.save_path="user://training_facility_new_career.json"
	if FileAccess.file_exists(Profile.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.save_path))
	Profile.current={}
	Career.current={}
	Career.session={}
	var creator=load("res://creator.tscn").instantiate()
	root.add_child(creator)
	current_scene=creator
	await frames(10)
	creator.data.first="Berat"
	creator.data.last="Akademi"
	creator.start_match()
	creator.set_process(false)
	await frames(4)
	inspect_facility(creator.training_facility,"creator")
	check(not creator.draft_floor.visible and creator.training_shadow.visible,"draft pedestal replaced on actual training start")
	var first_facility:Node3D=creator.training_facility
	var expected:=["juggle","creator_pass","creator_shot","creator_sprint","creator_slalom"]
	for stage_index in range(5):
		creator.enter_ready(stage_index,false)
		await frames(4)
		var active:Camera3D=creator.preview.get_camera_3d()
		check(creator.training_facility==first_facility and creator.training_facility.active_mode==expected[stage_index],"same facility, correct actual creator mode "+str(stage_index))
		check(active.is_position_in_frustum(creator.avatar.position+Vector3.UP*0.5),"creator camera athlete visible "+str(stage_index))
		var target:=Vector3(0.18,0.3,0.54) if stage_index==0 else (Vector3(0,1,-9.0) if stage_index==3 else Vector3(creator.gate.position)+Vector3.UP*0.65)
		check(active.is_position_in_frustum(target),"creator camera real task endpoint visible "+str(stage_index))
		check(creator.training_facility.goal.visible==(stage_index==2),"goal only for actual shooting test "+str(stage_index))
		await capture("creator_"+str(stage_index),creator.preview)
	check(not FileAccess.file_exists(Profile.save_path),"visual mode switches never save career or profile")
	creator.reset_to_draft()
	check(not creator.training_facility.visible and creator.draft_floor.visible and not creator.training_shadow.visible,"return to draft restores original portrait platform")
	creator.queue_free()
	await frames(4)
	current_scene=null
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Akademi"
	var state:=Career.fresh()
	state.stage="professional"
	state.club="anadolu"
	state.league=League.fresh(state.club)
	state.contract={"club":state.club,"salary":45000,"seasons":1}
	Career.current=state
	Career.weekly_drill_ticket={}
	check(Career.save(state,Career.save_path),"isolated weekly save")
	var original_hash:=FileAccess.get_sha256(Career.save_path)
	for mode in ["pass","shot","sprint","dribble"]:
		check(not Career.begin_weekly_drill(mode,true).is_empty(),"valid actual practice ticket "+mode)
		var drill=load("res://training.tscn").instantiate()
		root.add_child(drill)
		current_scene=drill
		drill.set_physics_process(false)
		await frames(5)
		inspect_facility(drill.training_facility,mode)
		var camera:Camera3D=drill.get_viewport().get_camera_3d()
		check(camera!=null and camera.name=="TrainingCamera","actual gameplay camera "+mode)
		check(drill.training_facility.goal.visible==(mode=="shot"),"goal only for shot "+mode)
		var count:int=drill.find_children("*","CollisionObject3D",true,false).size()
		check(count==2+(1 if mode!="sprint" else 0)+(1 if mode in ["pass","shot"] else 0)+(2 if mode=="dribble" else 0),"new physical receiver/keeper/two cones, bounded body count "+mode)
		for extent in [Vector2i(1280,576),Vector2i(960,540)]:
			root.size=extent
			await frames(5)
			var rect:=root.get_visible_rect()
			var hud:Rect2=drill.training_panel.get_global_rect()
			var action:Rect2=drill.pass_button.get_global_rect()
			var quit:Rect2=drill.quit_button.get_global_rect()
			print("TRAINING_HUD_LAYOUT ",mode," physical=",extent," visible=",rect," hud=",hud," action=",action," quit=",quit)
			check(rect.encloses(hud) and hud.encloses(action) and hud.encloses(quit),"safe HUD controls fit "+mode+" "+str(extent))
			var target:Vector3=drill.gate.position+Vector3.UP*0.08
			var projected:=camera.unproject_position(target)
			check(camera.is_position_in_frustum(target) and projected.x<hud.position.x-4.0,"actual target clear of side HUD "+mode+" "+str(extent))
			if mode in ["sprint","dribble"]:
				var pad:Rect2=drill.movement_pad.get_global_rect()
				check(rect.encloses(pad) and not pad.intersects(hud),"movement pad and action HUD independent "+str(extent))
		root.size=Vector2i(1280,576)
		await frames(4)
		await capture("weekly_"+mode)
		drill.queue_free()
		await frames(4)
		current_scene=null
		check(FileAccess.get_sha256(Career.save_path)==original_hash,"presentation never awards XP or edits save "+mode)
	print("TRAINING_FACILITY_210 %d/%d captures=%d"%[checks-failures,checks,captures])
	quit(failures)
