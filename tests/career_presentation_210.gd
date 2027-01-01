extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Story=preload("res://scripts/career_interview.gd")
const PATH:="user://career_presentation_210.json"
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CAREER_PRESENTATION ",label)
	else:
		failures+=1
		push_error("CAREER_PRESENTATION "+label)
func settle()->void:
	for i in 10: await process_frame
func pro()->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"
	d.club="anadolu"
	d.trust=98
	d.composure=99
	d.contract={"club":d.club,"salary":Career.club(d.club).salary,"seasons":1}
	d.league=League.fresh(d.club)
	d.season_objective=Career.Depth.new_objective(d.club,1)
	d.season_journey=Career.SeasonJourney.new_tracker(d.club,1,"CM")
	Career.normalize_competitions(d)
	return d
func game()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":216.0,"pass_attempts":9,"pass_completed":8,"shots":3,"on_target":2,"goals":1,"assists":1,"recoveries":2},true)
	return e
func click(view:Viewport,button:Button)->void:
	var pos:=button.get_global_rect().get_center()
	for press in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=press
		ev.position=pos
		ev.global_position=pos
		view.push_input(ev,true)
		await process_frame
	await settle()
func run()->void:
	Profile.current=Profile.defaults()
	Profile.current.merge({"first":"Berat","last":"Test","role":"CM","age":19},true)
	for stat in Profile.STATS: Profile.current[stat]=78
	Profile.save_path="user://career_presentation_210_profile.json"
	Career.save_path=PATH
	Career.session={}
	var played:=Career.apply_result(pro(),"starter",game(),"CM",[3,0])
	var finished:=pro()
	for i in League.WEEKS:
		finished=Career.apply_result(finished,"starter",game(),"CM",[3,0])
	var transfer_offers:=Career.offers(Profile.current,finished).filter(func(o):return o.kind=="transfer")
	check(not transfer_offers.is_empty(),"real completed season generates available transfers")
	for extent in [Vector2i(1280,576),Vector2i(1280,720)]:
		var view:=SubViewport.new()
		view.size=extent
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		root.add_child(view)
		Career.current=played.duplicate(true)
		check(Career.persist(Career.current),"real match state saved "+str(extent))
		var hub=load("res://career.tscn").instantiate()
		view.add_child(hub)
		await settle()
		var score:=hub.find_child("CareerLastOutcome",true,false) as Label
		check(score!=null and score.text=="GALİBİYET","measured 3-0 match verdict "+str(extent))
		var locker:=hub.find_child("CareerLockerRoomMessage",true,false) as Label
		check(locker!=null and locker.text==Career.current.last.microcard.text,"actual locker room quote, no invented story "+str(extent))

		var scene_contexts:Dictionary={}
		for id in Story.events():
			var fixture:=played.duplicate(true)
			fixture.journey_story=Story.fresh()
			fixture.trust=98
			fixture.composure=99
			Story.queue(fixture,id)
			Career.current=fixture
			check(Career.persist(fixture),"isolated event "+id)
			var sha:=FileAccess.get_sha256(PATH)
			hub.render()
			await settle()
			check(hub.open_interview(),"actual production modal "+id+" "+str(extent))
			await settle()
			var overlay:=hub.find_child("CareerInterviewOverlay",true,false) as Control
			var body:=overlay.find_child("InterviewBodyScroll",true,false) as ScrollContainer
			var context:=overlay.find_child("InterviewSceneContext",true,false) as Label
			scene_contexts[context.text]=true
			var all_reachable:=true
			for choice in Story.events()[id].choices:
				var btn:=overlay.find_child("InterviewChoice_"+str(choice.id),true,false) as Button
				var words:=overlay.find_child("InterviewQuote_"+str(choice.id),true,false) as Label
				body.ensure_control_visible(btn)
				await settle()
				all_reachable=all_reachable and body.get_global_rect().encloses(btn.get_global_rect()) and btn.size.y>=40 and words.text==choice.text
			check(all_reachable,"full authored answers reachable by actual scroll "+id)
			var close:=overlay.find_child("InterviewClose",true,false) as Button
			await click(view,close)
			check(hub.interview_overlay==null and FileAccess.get_sha256(PATH)==sha,"close never mutates actual save "+id)
		check(scene_contexts.size()>=9,"distinct context scene headings across 15 events")
		Career.current=played.duplicate(true)
		Career.current.journey_story=Story.fresh()
		Career.current.trust=98
		Career.current.composure=99
		Career.current.journey_story.fans=99
		Story.queue(Career.current,"comeback")
		check(Career.persist(Career.current),"bounded choice fixture")
		hub.render()
		await settle()
		check(hub.open_interview(),"actual locker-room interview opens")
		await settle()
		var overlay:Control=hub.interview_overlay
		var reply:=overlay.find_child("InterviewChoice_team",true,false) as Button
		var sc:=overlay.find_child("InterviewBodyScroll",true,false) as ScrollContainer
		var capped_label:=overlay.find_child("InterviewEffect_team_composure",true,false) as Label
		check(capped_label!=null and capped_label.text=="Soğukkanlılık +1","visible effect shows bounded +1 not authored +8")
		var prior:=Career.load_saved(PATH)
		var expected:=Story.apply_choice(prior,str(Story.pending(prior).stamp),"team")
		sc.ensure_control_visible(reply)
		await settle()
		await click(view,reply)
		var persisted:=Career.load_saved(PATH)
		check(persisted.trust==expected.trust and persisted.composure==expected.composure and persisted.journey_story==expected.journey_story and persisted.last==prior.last and persisted.league==prior.league,"actual answer follows bounded rules and preserves measured data "+str(extent))
		var journal:=hub.find_child("CareerJournalEntryText0",true,false) as Label
		check(journal!=null and journal.text==persisted.journey_story.history[-1].text,"journal displays exact persisted entry")
		if not transfer_offers.is_empty():
			Career.current=finished.duplicate(true)
			check(Career.persist(Career.current),"real transfer fixture")
			hub.render()
			await settle()
			var offer:Dictionary=transfer_offers[0]
			var key:=str(offer.id).replace(":","_")
			var salary:=hub.find_child("OfferSalary_"+key,true,false) as Label
			var counter:=hub.find_child("ContractCounter_"+key,true,false) as Button
			check(salary!=null and salary.text=="₺%d"%offer.salary and counter!=null,"real offer metrics and negotiation action")
			hub.scroll.ensure_control_visible(counter)
			await settle()
			var sha:=FileAccess.get_sha256(PATH)
			await click(view,counter)
			var dialog:=hub.find_child("MarketDecisionDialog",true,false) as ConfirmationDialog
			check(dialog!=null and dialog.dialog_text.contains("%10") and FileAccess.get_sha256(PATH)==sha,"review before negotiation, no contract changes")
			if dialog!=null: dialog.canceled.emit()
			await settle()
			check(FileAccess.get_sha256(PATH)==sha,"cancel negotiation byte-exact save")
			await click(view,counter)
			dialog=hub.find_child("MarketDecisionDialog",true,false) as ConfirmationDialog
			if dialog!=null: dialog.confirmed.emit()
			await settle()
			var result:=Career.load_saved(PATH)
			check(result.negotiations.has(offer.id) and result.contract==finished.contract and result.club==finished.club and result.league==finished.league,"confirmed negotiation persists only offer outcome")
			var outcome:=hub.find_child("CareerNegotiation_"+key,true,false) as Label
			check(outcome!=null and not outcome.text.is_empty(),"real negotiated outcome visible")
		view.queue_free()
		await settle()
	if "--render-proof" in OS.get_cmdline_user_args():
		check(RenderingServer.get_rendering_device()!=null and RenderingServer.get_current_rendering_driver_name()=="vulkan","real Vulkan renderer")
		var folder:="user://visual_career_210/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		Career.current=played.duplicate(true)
		Career.current.journey_story=Story.fresh()
		Story.queue(Career.current,"comeback")
		var hub=load("res://career.tscn").instantiate()
		root.add_child(hub)
		await settle()
		check(hub.open_interview(),"actual locker room dialog capture")
		for i in 20: await process_frame
		await RenderingServer.frame_post_draw
		var shot:=root.get_texture().get_image()
		check(not shot.is_empty() and shot.save_png(folder+"locker_room.png")==OK,"captured actual locker room dialogue")
		hub.answer_interview(str(Story.pending(Career.current).stamp),"team")
		hub.jump_to("story_journal")
		await settle()
		await RenderingServer.frame_post_draw
		shot=root.get_texture().get_image()
		check(not shot.is_empty() and shot.save_png(folder+"career_journal.png")==OK,"captured actual career journal")
		Career.current=finished.duplicate(true)
		hub.render()
		await settle()
		hub.jump_to("market")
		await settle()
		await RenderingServer.frame_post_draw
		shot=root.get_texture().get_image()
		check(not shot.is_empty() and shot.save_png(folder+"transfer_offers.png")==OK,"captured actual transfer offers")
		hub.queue_free()
		await settle()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("CAREER_PRESENTATION ",checks-failures,"/",checks)
	quit(1 if failures else 0)
