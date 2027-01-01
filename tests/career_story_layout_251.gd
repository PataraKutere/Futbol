extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const PATH:="user://career_story_layout_251.json"
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if ok: print("PASS STORY_LAYOUT_251 ",what)
	else:
		failures+=1
		push_error("FAIL STORY_LAYOUT_251 "+what)
func settle()->void:
	for i in 16: await process_frame
func run()->void:
	Career.save_path=PATH
	Profile.save_path="user://career_story_layout_251_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Demir"
	Profile.current.role="CAM"
	var d:=Career.fresh()
	d.stage="professional"
	d.club="anadolu"
	d.contract={"club":d.club,"salary":45000,"seasons":2}
	d.league=League.fresh(d.club)
	d.trust=66
	Career.normalize_competitions(d)
	Career.current=d
	Career.session={}
	check(Career.persist(d),"isolated career fixture written")
	var actual_native:="--render-proof" in OS.get_cmdline_user_args()
	for extent in [Vector2i(1280,576),Vector2i(1280,720),Vector2i(1024,576)]:
		root.size=extent
		var hub=load("res://career.tscn").instantiate()
		root.add_child(hub)
		await settle()
		hub.jump_to("story_journal")
		await settle()
		var mode:=hub.find_child("CareerInterviewMode",true,false) as OptionButton
		var row:=hub.find_child("CareerStoryModeRow",true,false) as HBoxContainer
		var caption:=hub.find_child("CareerStoryModeCaption",true,false) as Label
		check(is_instance_valid(mode) and is_instance_valid(row) and is_instance_valid(caption),"actual story controls exist "+str(extent))
		if not is_instance_valid(mode) or not is_instance_valid(row) or not is_instance_valid(caption):
			hub.queue_free(); await settle(); continue
		check(row.size.y<=56 and mode.size.y>=44 and mode.size.y<=56 and caption.get_line_count()==1,"compact single-line frequency row "+str(extent))
		check(not caption.get_global_rect().intersects(mode.get_global_rect()) and caption.size.x>=caption.get_combined_minimum_size().x,"caption readable and no overlap "+str(extent))
		check(hub.scroll.get_global_rect().encloses(mode.get_global_rect()) and mode.item_count==3,"all modes visible within safe scroll "+str(extent))
		var before:=Career.current.duplicate(true)
		# Open the actual OptionButton popup and use its built-in index_pressed
		# signal, the same route used by a touch on a popup menu item.
		mode.show_popup()
		await settle()
		var popup:=mode.get_popup()
		check(popup.visible,"actual frequency popup opens "+str(extent))
		var next:=1 if mode.selected!=1 else 0
		popup.index_pressed.emit(next)
		popup.hide()
		await settle()
		check(Career.current.journey_story.mode==Career.Interview.MODES[next],"real selection persists "+str(extent))
		var saved:=Career.load_saved(PATH)
		check(saved.journey_story.mode==Career.Interview.MODES[next] and saved.wallet==before.wallet and saved.league==before.league and saved.skill_points==before.skill_points,"mode only; progress and career unchanged "+str(extent))
		if actual_native and extent==Vector2i(1280,576):
			hub.jump_to("story_journal")
			await settle()
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			var out:="user://story_layout_251/"
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
			check(RenderingServer.get_current_rendering_driver_name()=="vulkan" and not img.is_empty() and img.save_png(out+"kariyer_gunlugu.png")==OK,"actual Vulkan fixed journal screenshot")
		hub.queue_free()
		await settle()
	print("STORY_LAYOUT_251 %d/%d"%[checks-failures,checks])
	quit(failures)
