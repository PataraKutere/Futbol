extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Story=preload("res://scripts/career_interview.gd")
var checks:=0
var failures:=0
const PATH:="user://career_interview_0220.json"
func _initialize()->void: run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if ok: print("PASS INTERVIEW_0220 ",what)
	else:
		failures+=1
		push_error("FAIL INTERVIEW_0220 "+what)
func pro()->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"; d.club="anadolu"; d.trust=65
	d.contract={"salary":45000,"seasons":1,"club":d.club}
	d.league=League.fresh(d.club)
	Career.normalize_competitions(d)
	return d
func play()->Dictionary:
	var e:=Career.events()
	e.seconds=180
	e.pass_attempts=8; e.pass_completed=7; e.key_passes=1
	e.recoveries=2; e.losses=0
	e.stamina_samples=10; e.stamina_sum=8.0
	return e
func settle()->void:
	for i in range(15): await process_frame
func click(view:Viewport,b:Button)->void:
	var pos:=b.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=pos; motion.global_position=pos
	view.push_input(motion,true)
	await process_frame
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT; ev.pressed=down
		ev.position=pos; ev.global_position=pos
		view.push_input(ev,true)
		await process_frame
	await settle()
func run()->void:
	Profile.current=Profile.defaults(); Profile.current.first="EDO"; Profile.current.last="Test"; Profile.current.role="CM"
	Career.save_path=PATH
	Career.session={}
	check(Story.events().size()==15,"15 authored Turkish scenes loaded from bundled JSON")
	for id in Story.events():
		var event:Dictionary=Story.events()[id]
		check(event.choices.size()==3 and event.choices[0].id=="team" and event.choices[1].id=="star" and event.choices[2].id=="honest","three distinct choices "+id)
	var legacy:=pro(); legacy.erase("journey_story"); legacy.wallet=12345; legacy.training={"pass":3}
	check(Career.save(legacy,PATH),"legacy career written")
	var d:=Career.load_saved(PATH)
	check(d.wallet==12345 and d.training.pass==3 and d.journey_story.pending.is_empty() and d.journey_story.fans==50,"legacy wallet and progress, optional defaults")
	var after:=Career.apply_result(d,"starter",play(),"CM",[1,0])
	# First professional start follows a measured bench appearance;
	# previous-season/simulated practice never invents an earned chapter.
	var bench_first:=Career.apply_result(d,"bench",play(),"CM",[0,1])
	var first_start:=Career.apply_result(bench_first,"starter",play(),"CM",[1,0])
	check(Story.pending(first_start).get("event_id","")=="first_start","earned first start after bench")
	var lost:=Career.apply_result(d,"starter",play(),"CM",[0,1])
	var strong:=play()
	strong.goals=2
	strong.shots=3
	strong.on_target=3
	var recovered:=Career.apply_result(lost,"starter",strong,"CM",[3,0])
	check(Story.pending(recovered).get("event_id","")=="comeback","measured performance and previous loss trigger comeback")
	var reply:=Story.apply_choice(recovered,str(Story.pending(recovered).stamp),"honest")
	check(not reply.is_empty() and reply.journey_story.promise.goal=="discipline","comeback choice creates actual on-field objective")
	check(reply.last==recovered.last and reply.league==recovered.league and reply.wallet==recovered.wallet,"new story cannot rewrite career results")
	var pending:=Story.pending(after)
	check(pending.get("event_id","")=="debut" and int(after.matches)==1 and int(after.league.round)==1,"first measured appearance triggers debut scene")
	check(Story.apply_choice(after,"wrong","team").is_empty() and Story.apply_choice(after,str(pending.stamp),"unknown").is_empty(),"stale and unknown answers rejected")
	var team:=Story.apply_choice(after,str(pending.stamp),"team")
	var star:=Story.apply_choice(after,str(pending.stamp),"star")
	var honest:=Story.apply_choice(after,str(pending.stamp),"honest")
	var skip:=Story.apply_choice(after,str(pending.stamp),"skip")
	check(team.trust==after.trust+2 and team.composure==after.composure+8 and team.journey_story.fans==51 and team.journey_story.media==46,"team answer actual trust, composure and press effects")
	check(star.trust==after.trust-2 and star.journey_story.fans==56 and star.journey_story.promise.goal=="role","star answer bounded risk with role promise")
	check(honest.trust==after.trust-1 and honest.journey_story.promise.goal=="discipline","honest answer creates measurable passing goal")
	check(Career.effective_profile(Profile.current,team).pass>Career.effective_profile(Profile.current,after).pass,"composure affects real match pass attribute")
	check(skip.trust==after.trust and skip.xp==after.xp and skip.journey_story.fans==50 and skip.journey_story.pending.is_empty(),"skip no progression effects")
	check(Story.apply_choice(team,str(pending.stamp),"team").is_empty(),"repeated same answer rejected")
	var moved:=after.duplicate(true)
	moved.club="zirve"
	check(Story.pending(moved).is_empty() and Story.apply_choice(moved,str(pending.stamp),"team").is_empty(),"old club interview cannot mutate new club")
	check(team.last==after.last and team.matches==after.matches and team.league==after.league and team.wallet==after.wallet,"interview never rewrites measured match or wallet")
	check(Career.save(honest,PATH) and Career.load_saved(PATH).journey_story.promise.goal=="discipline","promise survives real save reload")
	var success:=Career.apply_result(honest,"starter",play(),"CM",[1,0])
	var control:=honest.duplicate(true); control.journey_story.promise={}
	var control_result:=Career.apply_result(control,"starter",play(),"CM",[1,0])
	check(success.journey_story.promise.is_empty() and int(success.last.xp)==int(control_result.last.xp)+10 and success.trust==control_result.trust+3,"real passing success rewards exactly 10 XP and trust")
	var bad_game:=play(); bad_game.pass_completed=1; bad_game.losses=4
	var failure:=Career.apply_result(honest,"starter",bad_game,"CM",[0,1])
	var bad_control:=Career.apply_result(control,"starter",bad_game,"CM",[0,1])
	check(failure.journey_story.promise.is_empty() and failure.last.xp==bad_control.last.xp and failure.trust==bad_control.trust-2,"failed live goal no XP, measured trust cost")
	var scene:Dictionary=Story.events()["final"]
	check(Story.scene_prompt(scene,success.journey_story).contains("tuttuğunu"),"season finale recalls fulfilled on-field promise")
	check(Story.scene_prompt(scene,failure.journey_story).contains("yarım kalan"),"season finale recalls missed on-field promise")
	check(Story.scene_prompt(scene,Story.fresh())==scene.prompt,"no invented promise in fresh story")
	var unused:=Career.apply_result(honest,"bench",Career.events(),"CM",[0,1])
	check(unused.journey_story.promise.goal=="discipline" and Story.pending(unused).get("event_id","")=="competition","unused bench does not punish or reward unfinished promise")
	var off:=Story.set_mode(d,"off")
	var off_result:=Career.apply_result(off,"starter",play(),"CM",[1,0])
	check(Story.pending(off_result).is_empty() and off_result.journey_story.history.is_empty(),"off setting no forced narrative")
	var critical:=Story.set_mode(d,"important")
	check(not Story.queue(critical,"goal") and Story.queue(critical,"poor"),"important mode selects critical scenes only")
	check(not Story.queue(critical,"poor"),"same event appears once per season")
	check(Story.clean({"fans":999,"media":-5,"pending":{"event_id":"bogus","stamp":"x"},"promise":{"goal":"evil"}}).pending.is_empty(),"malformed state sanitized")
	var reserved:=Career.apply_result(d,"reserve",play(),"CM",[1,0])
	check(Story.pending(reserved).is_empty(),"reserve practice does not fabricate league interview")
	var offered:=Career.fresh()
	offered.club="marmara"; offered.stage="offer"
	Career.current=offered
	check(Career.sign_offer() and Story.pending(Career.current).get("event_id","")=="signing","actual first contract triggers signing scene")
	var no_reply:=Career.apply_result(after,"starter",play(),"CM",[1,1])
	check(no_reply.journey_story.history[-1].kind=="skip" and no_reply.composure==after.composure,"unanswered event expires neutrally without blocking next match")
	var scored:=pro(); scored.matches=3
	var goal_play:=play(); goal_play.goals=1
	check(Story.pending(Career.apply_result(scored,"starter",goal_play,"CM",[1,0])).get("event_id","")=="goal","measured goal opens fan scene")
	var fin:=pro(); fin.league.round=League.WEEKS-1; fin.matches=12
	var final_result:=Career.apply_result(fin,"starter",play(),"CM",[1,0])
	check(Story.pending(final_result).get("event_id","")=="final","actual season completion triggers finale")
	# Actual entry: screen contains one context hook, genuine buttons, real UI
	# press events and a modal; closing does not accidentally answer.
	for extent in [Vector2i(1280,576),Vector2i(1280,720)]:
		Career.current=after.duplicate(true)
		check(Career.save(Career.current,PATH),"isolated career selected "+str(extent))
		var before_hash:=FileAccess.get_sha256(PATH)
		var view:=SubViewport.new()
		view.size=extent
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		root.add_child(view)
		var hub=load("res://career.tscn").instantiate()
		view.add_child(hub)
		await settle()
		var btn:=hub.find_child("CareerInterviewButton",true,false) as Button
		check(btn!=null,"career dashboard contains interview hook "+str(extent))
		if btn==null: view.queue_free(); continue
		hub.scroll.ensure_control_visible(btn)
		await settle()
		await click(view,btn)
		var overlay:=hub.find_child("CareerInterviewOverlay",true,false) as Control
		check(overlay!=null and FileAccess.get_sha256(PATH)==before_hash,"actual UI opens without save mutation "+str(extent))
		if overlay==null: view.queue_free(); continue
		var screen:=Rect2(Vector2.ZERO,Vector2(extent))
		var all_fit:=true
		for id in ["InterviewChoice_team","InterviewChoice_star","InterviewChoice_honest","InterviewSkip"]:
			var choice:=overlay.find_child(id,true,false) as Button
			all_fit=all_fit and choice!=null and screen.encloses(choice.get_global_rect()) and choice.size.y>=40
		check(all_fit,"every choice fits landscape viewport "+str(extent))
		await click(view,overlay.find_child("InterviewChoice_team",true,false) as Button)
		check(Story.pending(Career.current).is_empty() and Career.current.trust==after.trust+2 and Career.load_saved(PATH).composure==after.composure+8,"actual click persists exactly one answer "+str(extent))
		view.queue_free()
		await settle()
	if "--render-proof" in OS.get_cmdline_user_args():
		check(RenderingServer.get_rendering_device()!=null and RenderingServer.get_current_rendering_driver_name()=="vulkan","actual Vulkan renderer")
		Career.current=after.duplicate(true)
		var hub=load("res://career.tscn").instantiate()
		root.add_child(hub)
		await settle()
		check(hub.open_interview(),"actual broadcast modal opened")
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		var folder:="user://visual_interview/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		check(img!=null and not img.is_empty() and img.get_size()==Vector2i(1280,576) and img.save_png(folder+"interview_20x9.png")==OK,"actual 20:9 interview screenshot")
		print("INTERVIEW_VULKAN ",img.get_size()," driver=",RenderingServer.get_current_rendering_driver_name())
		hub.queue_free()
		await settle()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	Career.current={}; Career.session={}
	print("INTERVIEW_0220 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
