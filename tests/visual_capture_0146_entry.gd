extends SceneTree
# Actual Godot Vulkan UI capture; the names/progress below are isolated QA
# fixtures, not somebody's real saved career or a fake live user screenshot.
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Entry=preload("res://scripts/entry.gd")
const OUT:="user://visual_0146_entry/"
const PBASE:="user://visual_0146_entry/profile.json"
const CBASE:="user://visual_0146_entry/career.json"
func _initialize()->void: run.call_deferred()
func run()->void:
	if RenderingServer.get_rendering_device()==null:
		push_error("ENTRY_0146_CAPTURE requires actual Vulkan device")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for i in range(1,4):
		for path in [Entry.slot_path(PBASE,i),Entry.slot_path(CBASE,i)]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	for i in range(1,3):
		var p:=Profile.defaults()
		p.first=["Berat","Deniz"][i-1]
		p.last=["Demir","Kaya"][i-1]
		p.role=["ST","CM"][i-1]
		var state:=Career.fresh()
		state.club=["marmara","bogaz"][i-1]
		state.level=[4,2][i-1]
		state.xp=[108,30][i-1]
		state.training={"speed":3,"pass":8}
		if not Profile.save(p,Entry.slot_path(PBASE,i)) or not Career.save(state,Entry.slot_path(CBASE,i)):
			push_error("ENTRY_0146_CAPTURE fixture failure")
			quit(1)
			return
	var menu=load("res://entry.tscn").instantiate()
	menu.profile_slot_base=PBASE
	menu.career_slot_base=CBASE
	root.add_child(menu)
	for i in range(10): await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var failed:=img==null or img.is_empty() or img.get_width()<1920 or img.get_height()<1080
	if not failed: failed=img.save_png(OUT+"01_career_selection_fixture.png")!=OK
	print("ENTRY_0146_CAPTURE fixture actual Vulkan draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," adapter=",RenderingServer.get_video_adapter_name())
	menu.queue_free()
	await process_frame
	for i in range(1,4):
		for path in [Entry.slot_path(PBASE,i),Entry.slot_path(CBASE,i)]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit(1 if failed else 0)
