extends SceneTree
## Real scene, viewport dispatch, read-only overview and both Android landscape
## aspect ratios. Optional CI pass captures actual Mobile Vulkan output.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const ROOT_CAREER:="user://career_dashboard_0200_career.json"
const ROOT_PROFILE:="user://career_dashboard_0200_profile.json"
const TAB_IDS=["CareerJumpOverview","CareerJumpTraining","CareerJumpJourney","CareerJumpMarket","CareerEditProfile","CareerSelectSlot"]
var checks:=0
var failures:=0
var render_proof:=false
func _initialize()->void: run.call_deferred()
func check(ok:bool,message:String)->void:
	checks+=1
	if ok: print("PASS CAREER_DASHBOARD_0200 ",message)
	else:
		failures+=1
		push_error("CAREER_DASHBOARD_0200 "+message)
func settle()->void:
	for i in range(12): await process_frame
func click(viewport:Viewport,button:Button,edge:bool=false)->void:
	var rect:=button.get_global_rect()
	var pos:=rect.position+Vector2(5.0,rect.size.y-5.0) if edge else rect.get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=pos
	motion.global_position=pos
	viewport.push_input(motion,true)
	await process_frame
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=pos
		event.global_position=pos
		viewport.push_input(event,true)
		await process_frame
	await settle()
func active(hub:Control,section:String)->bool:
	if hub.active_navigation!=section: return false
	for key in hub.navigation_tabs:
		if hub.navigation_tabs[key].button_pressed!=(str(key)==section): return false
	return true
func fixture_prepare()->Dictionary:
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Demir"
	Profile.current.role="ST"
	Profile.current.number=9
	for key in Profile.STATS: Profile.current[key]=53
	var d:=Career.fresh()
	d.stage="professional"
	d.club="anadolu"
	d.contract={"salary":45000,"seasons":1,"club":d.club}
	d.league=League.fresh(d.club)
	d.trust=80
	d.xp=17
	Career.normalize_competitions(d)
	return d

func inspect(extent:Vector2i,baseline:Dictionary)->void:
	var viewport:=SubViewport.new()
	viewport.size=extent
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	Career.current=baseline.duplicate(true)
	var hub=load("res://career.tscn").instantiate()
	viewport.add_child(hub)
	await settle()
	var header:=hub.find_child("CareerHeader",true,false) as Control
	var deck:=hub.find_child("CareerDashboard",true,false) as BoxContainer
	var cta:=hub.find_child("CareerMatchPrimary",true,false) as Button
	check(header!=null and deck!=null and not deck.vertical and deck.get_child_count()==3,"real three-column dashboard "+str(extent))
	check(cta!=null and cta.custom_minimum_size.y>=52 and hub.scroll.get_global_rect().encloses(cta.get_global_rect()),"large dominant match CTA entirely above fold "+str(extent))
	var header_rect:=header.get_global_rect()
	var rects:Array[Rect2]=[]
	var all_buttons_ok:=true
	for id in TAB_IDS:
		var tab:=hub.find_child(id,true,false) as Button
		if tab==null:
			all_buttons_ok=false
			continue
		var rect:=tab.get_global_rect()
		all_buttons_ok=all_buttons_ok and header_rect.encloses(rect) and rect.size.y>=44 and rect.size.x>=72
		for previous in rects: all_buttons_ok=all_buttons_ok and not previous.intersects(rect)
		rects.append(rect)
	check(all_buttons_ok and rects.size()==TAB_IDS.size(),"all six 44px header controls fit without overlap "+str(extent))
	check(active(hub,"overview"),"overview visibly selected when opened "+str(extent))
	check(hub.find_child("CareerEvaluationEmpty",true,false).text=="İlk maç bekleniyor" and hub.find_child("CareerLastRating",true,false)==null and hub.find_child("CareerMatchPasses",true,false)==null,"unplayed first career has no artificial rating/pass row "+str(extent))
	var overall:=hub.find_child("CareerOverall",true,false) as Label
	var name_label:=hub.find_child("CareerPlayerName",true,false) as Label
	check(overall.text=="53 GEN" and overall.get_theme_font_size("font_size")>=name_label.get_theme_font_size("font_size")*1.6,"overall rating has strong readable real GEN hierarchy "+str(extent))
	# Real pointer dispatch near small control boundaries (not signal emission).
	await click(viewport,hub.find_child("CareerJumpTraining",true,false),true)
	check(active(hub,"training") and hub.scroll.scroll_vertical>0 and absf(hub.section_links.training.get_global_rect().position.y-hub.scroll.get_global_rect().position.y)<4.0,"training tab reaches visible heading and marks active by pointer "+str(extent))
	await click(viewport,hub.find_child("CareerJumpJourney",true,false),true)
	check(active(hub,"journey") and absf(hub.section_links.journey.get_global_rect().position.y-hub.scroll.get_global_rect().position.y)<4.0,"short diary tab reaches notes and marks active "+str(extent))
	await click(viewport,hub.find_child("CareerJumpMarket",true,false),true)
	check(active(hub,"league") and absf(hub.section_links.league.get_global_rect().position.y-hub.scroll.get_global_rect().position.y)<4.0,"league tab reaches actual table heading + active "+str(extent))
	await click(viewport,hub.find_child("CareerJumpOverview",true,false),true)
	check(active(hub,"overview") and hub.scroll.scroll_vertical==0,"overview button returns immediately to start "+str(extent))
	hub.scroll.scroll_vertical=roundi(hub.section_links.journey.position.y)+7
	await settle()
	check(active(hub,"journey"),"manually scrolling updates section highlight "+str(extent))
	await click(viewport,hub.find_child("CareerJumpOverview",true,false))
	var e:=Career.events()
	e.seconds=0.0
	Career.current.last={"rating":0.0,"score":[1,2],"stats":e,"trust_change":-6,"xp":0,"earned_points":0,"kind":"bench"}
	hub.render()
	await settle()
	check(hub.find_child("CareerEvaluationNoMinutes",true,false)!=null and hub.find_child("CareerLastRating",true,false)==null and hub.find_child("CareerMatchPasses",true,false)==null and hub.find_child("CareerLastScore",true,false).text.contains("1 - 2"),"unused bench shows honest team score without personal zeros "+str(extent))
	e.seconds=180.0
	e.goals=1
	e.assists=1
	e.recoveries=3
	e.shots=2
	Career.current.last={"rating":7.5,"score":[2,1],"stats":e,"trust_change":5,"xp":17,"earned_points":1,"kind":"starter","role_objective":{}}
	Career.current.coach_feedback="Takım oyununu koru, ceza sahasında doğru alanları ara."
	hub.render()
	await settle()
	var grade:=hub.find_child("CareerLastRating",true,false) as Label
	var scale:=hub.find_child("CareerRatingScale",true,false) as Label
	var score:=hub.find_child("CareerLastScore",true,false) as Label
	check(grade.text=="7.5" and scale.text=="/ 10" and score.text=="2 - 1" and grade.get_theme_font_size("font_size")>=score.get_theme_font_size("font_size")*1.6,"actual rating denominator and team score visually distinct "+str(extent))
	check(hub.find_child("CareerMatchPasses",true,false).text=="—" and hub.find_child("CareerMatchGoals",true,false).text=="1" and hub.find_child("CareerMatchRecoveries",true,false).text=="3","zero attempted passes show no denominator while real stats remain "+str(extent))
	e.pass_attempts=8
	e.pass_completed=6
	Career.current.last.stats=e
	hub.render()
	await settle()
	check(hub.find_child("CareerMatchPasses",true,false).text=="6/8" and hub.find_child("CareerMatchAssists",true,false).text=="1","real attempted/completed pass numbers preserved "+str(extent))
	cta=hub.find_child("CareerMatchPrimary",true,false)
	check(hub.scroll.get_global_rect().encloses(cta.get_global_rect()),"played-match CTA remains accessible above fold "+str(extent))
	Career.current.last.stats.erase("seconds")
	hub.render()
	await settle()
	check(hub.find_child("CareerLastRating",true,false).text=="7.5" and hub.find_child("CareerMatchMinutes",true,false).text=="—","legacy real rating without duration retains evidence, never invents minutes "+str(extent))
	Career.current.last.stats.seconds=180.0
	hub.render()
	await settle()
	if render_proof:
		# Render only the settled screen. Pointer/layout checks never require a
		# software renderer to draw hundreds of redundant frames.
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		hub.portrait_view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
		var image:=viewport.get_texture().get_image()
		var valid:=image!=null and not image.is_empty() and image.get_size()==extent
		if valid:
			var low:=1.0
			var high:=0.0
			for x in range(8,extent.x,24):
				for y in range(8,extent.y,24):
					var luma:=image.get_pixel(x,y).get_luminance()
					low=minf(low,luma)
					high=maxf(high,luma)
			valid=high-low>0.20
		var folder:="user://visual_career_dashboard_0200/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		check(valid and image.save_png(folder+"career_%dx%d.png"%[extent.x,extent.y])==OK,"actual Mobile Vulkan pixels "+str(extent))
		if valid: print("CAREER_DASHBOARD_0200_VULKAN ",extent," driver=",RenderingServer.get_current_rendering_driver_name())
	viewport.queue_free()
	await process_frame

func run()->void:
	render_proof="--render-proof" in OS.get_cmdline_user_args()
	if render_proof and RenderingServer.get_rendering_device()==null:
		push_error("CAREER_DASHBOARD_0200 missing Vulkan rendering device")
		quit(1)
		return
	Career.save_path=ROOT_CAREER
	Profile.save_path=ROOT_PROFILE
	Career.session={}
	var baseline:=fixture_prepare()
	check(Profile.save(Profile.current,Profile.save_path) and Career.persist(baseline),"isolated real career/profile fixture")
	var sha:=FileAccess.get_sha256(Career.save_path)
	var profile_sha:=FileAccess.get_sha256(Profile.save_path)
	for extent in [Vector2i(1280,576),Vector2i(1280,720)]:
		await inspect(extent,baseline)
	check(FileAccess.get_sha256(Career.save_path)==sha and FileAccess.get_sha256(Profile.save_path)==profile_sha and Career.session.is_empty(),"all dashboard navigation/render remains read-only")
	for path in [Career.save_path,Profile.save_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("CAREER_DASHBOARD_0200 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
