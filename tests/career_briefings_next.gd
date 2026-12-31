extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Story=preload("res://scripts/career_interview.gd")
const PATH="user://career_briefings_next.json"
var failures:=0
var checks:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CAREER_BRIEFINGS ",label)
	else: failures+=1; push_error("FAIL CAREER_BRIEFINGS "+label)
func pro()->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"; d.club="anadolu"; d.trust=70
	d.contract={"salary":45000,"seasons":2,"club":d.club}
	d.league=League.fresh(d.club)
	Career.normalize_competitions(d)
	return d
func settle(n:int=10)->void:
	for i in n: await process_frame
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
func tap(view:Viewport,b:Button)->void:
	var pos:=b.get_global_rect().get_center()
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.index=0; ev.pressed=down; ev.position=pos
		view.push_input(ev,true)
		await process_frame
	await settle()
func run()->void:
	Profile.current=Profile.defaults(); Profile.current.role="CM"
	for stat in Profile.STATS: Profile.current[stat]=75
	Career.save_path=PATH
	Career.session={}
	var state:=pro()
	check(Story.briefing_id(state,"starter")=="prematch" and Story.briefing_id(state,"bench")=="lineup","context picks starter or first-11 competition")
	Story.queue(state,"signing")
	check(Story.briefing_id(state,"starter")=="" and Story.pending(state).event_id=="signing","existing pending signing not overwritten")
	state=pro()
	state.journey_story.mode="important"
	check(Story.briefing_id(state,"starter")=="" and Story.briefing_id(state,"bench")=="lineup","optional setting filters ordinary briefing")
	for extent in [Vector2i(1280,576),Vector2i(1280,720)]:
		Career.current=pro()
		check(Career.persist(Career.current),"isolated career saved")
		var view:=SubViewport.new(); view.size=extent
		root.add_child(view)
		var hub=load("res://career.tscn").instantiate(); view.add_child(hub)
		await settle()
		var btn:=hub.find_child("CareerBriefingButton",true,false) as Button
		check(btn!=null,"real career screen briefing hook "+str(extent))
		if btn!=null:
			hub.scroll.ensure_control_visible(btn)
			await settle()
			await click(view,btn)
			var overlay:Node=hub.find_child("CareerInterviewOverlay",true,false)
			check(overlay!=null,"briefing click opens choice panel")
			if overlay!=null:
				var answer:=overlay.find_child("InterviewChoice_star",true,false) as Button
				await click(view,answer)
				check(Story.pending(Career.current).is_empty() and Career.load_saved(PATH).journey_story.promise.goal=="role","real choice stores measurable next appearance promise")
				check(Story.briefing_id(Career.current,Career.selection(Career.current))=="" and Career.current.matches==0 and Career.current.xp==0,"no repeated briefing or synthetic match/XP")
		view.queue_free(); await settle()
	var e:=Career.events()
	e.merge({"seconds":180.0,"pass_attempts":6,"pass_completed":5,"goals":1,"shots":2},true)
	var season:=pro()
	for i in League.WEEKS: season=Career.apply_result(season,"starter",e,"CM",[2,0])
	Career.current=season
	var choices:=Career.offers(Profile.current,season)
	check(not choices.is_empty(),"actual completed season offers renewal")
	if not choices.is_empty():
		check(Career.accept_contract(Profile.current,choices[0].id) and Story.pending(Career.current).event_id=="renewal","actual contract acceptance queues newly stamped renewal")
	var transfer:=choices.filter(func(x):return x.kind=="transfer")
	if not transfer.is_empty():
		Career.current=season
		check(Career.accept_contract(Profile.current,transfer[0].id) and Story.pending(Career.current).event_id=="transfer","real transfer creates destination-club event")
	for extent in [Vector2i(1280,576),Vector2i(1280,720)]:
		Career.current=pro(); Career.session={}
		check(Career.persist(Career.current) and Career.begin(),"actual league fixture begins")
		var view:=SubViewport.new();view.size=extent
		root.add_child(view)
		var m=load("res://main.tscn").instantiate();view.add_child(m)
		await settle()
		m.set_physics_process(false)
		m.on_field=true
		m.clock=float(m.match_duration_seconds)*0.5
		m.career_stats=e.duplicate(true)
		m.finish_current_period()
		var panel:=m.find_child("HalfBriefing",true,false) as Control
		check(panel!=null and m.half and m.restart=="Santra" and not paused,"real half transition offers optional card without pausing")
		if panel!=null:
			await settle()
			var b:=panel.find_child("HalfChoice_team",true,false) as Button
			check(Rect2(Vector2.ZERO,Vector2(extent)).encloses(b.get_global_rect()),"half choice fits viewport "+str(extent))
			var before_wait:float=m.wait_time
			if extent.y==720: await tap(view,b)
			else: await click(view,b)
			check(Career.session.get("halftime_story",{}).get("choice","")=="team" and m.wait_time==before_wait and m.controls.actions.is_empty(),"actual UI click chooses goal without altering restart")
			check(not Career.choose_half_briefing("star",e,[1,0]),"duplicate choice rejected")
			var baseline:Dictionary=Career.session.halftime_story.baseline.duplicate(true)
			Career.session.resume=m.match_resume_snapshot()
			check(Career.save_resume(),"actual match resume writes choice")
			Career.session={}; Career.load_resume()
			check(Career.session.halftime_story.baseline==baseline,"choice and measured counter baseline survive resume")
			m.queue_free();await settle()
			var resumed=load("res://main.tscn").instantiate();view.add_child(resumed)
			resumed.set_physics_process(false)
			await settle()
			check(resumed.half and resumed.find_child("HalfBriefing",true,false)==null and resumed.career_stats.pass_attempts==e.pass_attempts,"actual resumed main scene retains counters and does not replay answered choice")
			var final:=e.duplicate(true)
			final.seconds+=60;final.pass_attempts+=4;final.pass_completed+=3
			var control:=Career.apply_result(Career.current,Career.session.kind,final,"CM",[1,0])
			check(Career.finish(final,"CM",[1,0]),"real career finish commits second-half result")
			check(Career.current.trust==mini(100,control.trust+2) and Career.current.xp==control.xp and Career.current.last.stats==control.last.stats,"actual qualifying second-half effort only adjusts trust/composure")
			check(not Career.finish(final,"CM",[1,0]),"second finish rejected")
		view.queue_free();await settle()
	Career.current=pro();Career.session={}
	Career.begin()
	var control_state:=Career.current.duplicate(true)
	var fake_session:=Career.session.duplicate(true)
	fake_session.halftime_story={"choice":"team","club":fake_session.club,"serial":fake_session.serial,"baseline":Story.half_baseline(e)}
	var bad_half:=e.duplicate(true)
	bad_half.seconds+=60;bad_half.pass_attempts+=3;bad_half.losses+=3
	Story.half_outcome(control_state,fake_session,bad_half)
	check(control_state.trust==Career.current.trust-1 and control_state.xp==Career.current.xp,"measured unsuccessful half target penalizes bounded trust only")
	var no_half:=Career.current.duplicate(true)
	Story.half_outcome(no_half,fake_session,e)
	check(no_half.trust==Career.current.trust and no_half.xp==Career.current.xp,"no actual second-half play produces no effects")
	var skipped:=Career.current.duplicate(true)
	fake_session.halftime_story.choice="skip"
	Story.half_outcome(skipped,fake_session,bad_half)
	check(skipped.trust==Career.current.trust and skipped.composure==Career.current.composure,"explicit skip has no progression effect")
	
	var m=load("res://main.tscn").instantiate();root.add_child(m)
	await settle();m.set_physics_process(false)
	m.on_field=true;m.clock=float(m.match_duration_seconds)*0.5
	m.lan_mode=true;m.finish_current_period()
	check(m.find_child("HalfBriefing",true,false)==null and not paused and Career.session.get("halftime_story",{}).is_empty(),"LAN explicitly bypasses optional scene")
	m.queue_free();await settle()
	Career.session={};Career.clear_resume()
	print("CAREER_BRIEFINGS ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
