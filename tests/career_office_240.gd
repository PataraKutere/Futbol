extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Office=preload("res://scripts/career_office.gd")
const Story=preload("res://scripts/career_interview.gd")
const PATH:="user://career_office_240.json"
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CAREER_OFFICE_240 ",label)
	else: failures+=1; push_error("CAREER_OFFICE_240 "+label)
func settle()->void:
	for i in 12: await process_frame
func pro()->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"
	d.club="anadolu"
	d.trust=68
	d.contract={"club":d.club,"salary":45000,"seasons":1}
	d.league=League.fresh(d.club)
	d.season_journey=Career.SeasonJourney.new_tracker(d.club,1,"CM")
	d.season_objective=Career.Depth.new_objective(d.club,1)
	Career.normalize_competitions(d)
	return d
func good()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":216.0,"pass_attempts":8,"pass_completed":7,"key_passes":1,"recoveries":3,"losses":1},true)
	return e
func bad()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":180.0,"position_seconds":180.0,"position_score_sum":30.0,"pass_attempts":4,"pass_completed":1,"losses":4},true)
	return e
func set_state(state:Dictionary)->void:
	Career.current=state.duplicate(true)
	Career.session={}
	check(Career.persist(Career.current),"isolated fixture saved")
func click(view:Viewport,b:Button)->void:
	var pos:=b.get_global_rect().get_center()
	for press in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=press
		event.position=pos
		event.global_position=pos
		view.push_input(event,true)
		await process_frame
	await settle()
func run()->void:
	Profile.current=Profile.defaults()
	Profile.current.merge({"first":"Berat","last":"Demir","role":"CM","age":19},true)
	for stat in Profile.STATS: Profile.current[stat]=78
	Career.save_path=PATH
	Career.session={}
	Career.clear_resume()
	var base:=pro()
	var legacy:=base.duplicate(true)
	legacy.erase("career_office")
	legacy.wallet=12345
	legacy.training={"pass":3}
	check(Career.save(legacy,PATH),"legacy schema written")
	var loaded:=Career.load_saved(PATH)
	check(loaded.wallet==12345 and loaded.training.pass==3 and loaded.career_office==Office.fresh() and loaded.save_version==Career.SAVE_VERSION,"legacy office fields default without changing history")
	check(Story.events().size()==15,"authored story events unchanged")
	set_state(base)
	var old:=Career.current.duplicate(true)
	check(not Career.choose_agent_meeting("stale","earnings") and not Career.choose_agent_meeting(Office.stamp(old),"bogus"),"unknown/stale agent requests rejected")
	check(Career.choose_agent_meeting(Office.stamp(old),"earnings") and Career.current.agent_priority=="earnings" and Career.current.wallet==old.wallet and Career.current.trust==old.trust and Career.current.xp==old.xp,"agent choice real priority, no progression reward")
	check(not Career.choose_agent_meeting(Office.stamp(old),"minutes"),"same checkpoint cannot repeat agent meeting")
	check(Career.load_saved(PATH).career_office.history[-1].kind=="agent","agent record survives save")
	# Press rotates only into a genuinely unclaimed measured match.
	var after:=Career.apply_result(base,"starter",good(),"CM",[1,1])
	check(not Office.can_press(after) and not Story.pending(after).is_empty(),"authored debut prevents duplicate press reward")
	after=Story.apply_choice(after,str(Story.pending(after).stamp),"skip")
	check(not Office.can_press(after),"answering authored narrative does not unlock duplicate press")
	after=Career.apply_result(after,"starter",good(),"CM",[1,1])
	check(Office.can_press(after) and Office.press_prompt(after).contains("1-1") and Office.press_prompt(after).contains("%.1f"%after.last.rating),"real second measured league result opens contextual press")
	after.journey_story.fans=99
	after.journey_story.media=99
	after.composure=99
	set_state(after)
	old=Career.current.duplicate(true)
	check(Career.choose_press_conference(Office.stamp(old),"ambitious") and Career.current.journey_story.fans==100 and Career.current.journey_story.media==100 and Career.current.composure==98,"press choice actual bounded consequences")
	check(Career.current.last==old.last and Career.current.league==old.league and Career.current.trust==old.trust and Career.current.xp==old.xp and Career.current.wallet==old.wallet,"press never rewrites match records, XP or wage")
	check(not Career.choose_press_conference(Office.stamp(old),"team") and not Office.can_press(Career.load_saved(PATH)),"press token consumed on disk")
	# Coaching plan earned only through actual future measured results.
	base=Story.set_mode(pro(),"off")
	set_state(base)
	old=Career.current.duplicate(true)
	check(Career.choose_coach_plan(Office.stamp(old),"passing") and Career.current.trust==old.trust and Career.current.xp==old.xp,"coach meeting sets measured plan without instant starting XI boost")
	check(not Career.choose_coach_plan(Office.stamp(old),"role"),"cannot replace live plan")
	var planned:=Career.load_saved(PATH)
	check(planned.career_office.coach.goal=="passing" and planned.career_office.coach.end==3,"coach plan persists")
	var control:=planned.duplicate(true)
	control.career_office=Office.fresh()
	var a:=Career.apply_result(planned,"starter",good(),"CM",[1,1])
	var c:=Career.apply_result(control,"starter",good(),"CM",[1,1])
	check(a.career_office.coach.hits==1 and a.trust==c.trust and a.xp==c.xp,"first real success counted without premature bonus")
	a=Career.apply_result(a,"starter",good(),"CM",[1,1])
	c=Career.apply_result(c,"starter",good(),"CM",[1,1])
	check(a.career_office.coach.is_empty() and a.trust==mini(100,c.trust+3) and a.xp==c.xp and a.career_office.history[-1].kind=="result","two measured successes resolve exactly bounded +3 trust, no XP bonus")
	check(not Office.can_coach(a),"cannot repeat coaching reward before three-week checkpoint")
	var fail_plan:=Office.coach(base,Office.stamp(base),"CM","passing")
	var fail_control:=base.duplicate(true)
	for i in 3:
		fail_plan=Career.apply_result(fail_plan,"starter",bad(),"CM",[0,1])
		fail_control=Career.apply_result(fail_control,"starter",bad(),"CM",[0,1])
	check(fail_plan.career_office.coach.is_empty() and fail_plan.trust==maxi(0,fail_control.trust-2) and fail_plan.xp==fail_control.xp,"failed measured plan resolves bounded -2")
	var no_plan:=Office.coach(base,Office.stamp(base),"CM","role")
	var no_control:=base.duplicate(true)
	for i in 3:
		no_plan=Career.apply_result(no_plan,"bench",Career.events(),"CM",[0,0])
		no_control=Career.apply_result(no_control,"bench",Career.events(),"CM",[0,0])
	check(no_plan.career_office.coach.is_empty() and no_plan.trust==no_control.trust and no_plan.career_office.history[-1].text.contains("ceza yok"),"unused bench cannot fabricate success or punish missing evidence")
	set_state(Office.coach(base,Office.stamp(base),"CM","position"))
	check(Career.begin(),"real active fixture")
	check(not Career.choose_agent_meeting(Office.stamp(Career.current),"minutes") and not Career.choose_coach_plan(Office.stamp(Career.current),"role") and not Career.choose_press_conference(Office.stamp(Career.current),"team"),"active fixture locks every new mutation")
	check(Career.forfeit_active_match() and Career.current.career_office.coach.played==0 and Career.current.career_office.coach.hits==0,"forfeited fixture consumes week but never a coaching success")
	var injured:=Office.coach(base,Office.stamp(base),"CM","role")
	for i in 3:
		injured.story_pending={"kind":"injury"}
		injured=Career.story_choice(injured,"rest")
	check(injured.league.round==3 and injured.career_office.coach.is_empty() and injured.career_office.history[-1].text.contains("ceza yok"),"three medically rested fixture weeks expire plan neutrally")
	# Real completed season offers; negotiate exactly the selected term.
	var season:=pro()
	for i in League.WEEKS:
		var event:=good()
		event.goals=1
		event.assists=1
		event.shots=3
		event.on_target=2
		season=Career.apply_result(season,"starter",event,"CM",[3,0])
	var offers:=Career.offers(Profile.current,season).filter(func(o):return o.kind=="transfer")
	check(not offers.is_empty(),"real season generates genuine offers")
	if offers.is_empty(): quit(1); return
	var offer:Dictionary=offers[0]
	for mode in ["salary5","salary10","duration"]:
		set_state(season)
		old=Career.current.duplicate(true)
		check(Career.negotiate_terms(Profile.current,offer.id,mode),"negotiation request "+mode)
		var result:Dictionary={}
		for item in Career.offers(Profile.current,Career.load_saved(PATH)):
			if item.id==offer.id: result=item
		var salary:int=int(offer.salary)+roundi(float(offer.salary)*(0.05 if mode=="salary5" else (0.1 if mode=="salary10" else 0.0)))
		check(result.get("counter_accepted",false) and result.salary==salary and result.years==int(offer.years)+(1 if mode=="duration" else 0),"accepted exact real updated term "+mode)
		check(Career.current.contract==old.contract and Career.current.wallet==old.wallet and Career.current.league==old.league and not Career.negotiate_terms(Profile.current,offer.id,"salary5"),"one negotiation not a signed contract "+mode)
	# A rejected higher demand keeps the genuine original offer; an old
	# save's accepted negotiation without mode is still exactly +10%.
	var modest:=season.duplicate(true)
	modest.trust=60
	var modest_offers:=Career.offers(Profile.current,modest).filter(func(o):return o.kind=="transfer")
	check(not modest_offers.is_empty(),"lower-trust genuine offer fixture")
	if not modest_offers.is_empty():
		var modest_offer:Dictionary=modest_offers[0]
		set_state(modest)
		check(Career.negotiate_terms(Profile.current,modest_offer.id,"duration"),"club considers lower-trust counter")
		var renewed:Dictionary={}
		for item in Career.offers(Profile.current,Career.current):
			if item.id==modest_offer.id: renewed=item
		check(not renewed.get("counter_accepted",true) and renewed.salary==modest_offer.salary and renewed.years==modest_offer.years,"rejected duration keeps first offer")
	var classic:=season.duplicate(true)
	classic.negotiations[offer.id]={"attempted":true,"accepted":true}
	set_state(classic)
	var migrated_offer:Dictionary={}
	for item in Career.offers(Profile.current,Career.load_saved(PATH)):
		if item.id==offer.id: migrated_offer=item
	check(migrated_offer.salary==int(offer.salary)+roundi(float(offer.salary)*0.1) and migrated_offer.years==offer.years,"legacy counter accepted without mode remains exactly +10%")
	# Direct UI uses native buttons at both supported screen shapes.
	for extent in [Vector2i(1280,576),Vector2i(1280,720)]:
		set_state(after)
		var view:=SubViewport.new()
		view.size=extent
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		root.add_child(view)
		var hub=load("res://career.tscn").instantiate()
		view.add_child(hub)
		await settle()
		hub.jump_to("office")
		await settle()
		var agent:=hub.find_child("CareerOfficeAgent",true,false) as Button
		var press:=hub.find_child("CareerOfficePress",true,false) as Button
		var coach:=hub.find_child("CareerOfficeCoach",true,false) as Button
		check(agent!=null and press!=null and coach!=null and press.size.y>=48 and not press.disabled,"actual three office entry buttons "+str(extent))
		hub.scroll.ensure_control_visible(press)
		await settle()
		var sha:=FileAccess.get_sha256(PATH)
		await click(view,press)
		var overlay:Control=hub.office_overlay
		check(overlay!=null and FileAccess.get_sha256(PATH)==sha,"native press modal read-only "+str(extent))
		var sc:=overlay.find_child("OfficeScroll",true,false) as ScrollContainer
		var action:=overlay.find_child("OfficeChoice_focus",true,false) as Button
		sc.ensure_control_visible(action)
		await settle()
		check(sc.get_global_rect().encloses(action.get_global_rect()) and action.size.y>=48,"choice reaches safe viewport "+str(extent))
		await click(view,overlay.find_child("OfficeClose",true,false) as Button)
		check(hub.office_overlay==null and FileAccess.get_sha256(PATH)==sha,"close without answer byte-exact "+str(extent))
		await click(view,press)
		overlay=hub.office_overlay
		action=overlay.find_child("OfficeChoice_focus",true,false) as Button
		sc=overlay.find_child("OfficeScroll",true,false)
		sc.ensure_control_visible(action)
		await settle()
		await click(view,action)
		check(not Office.can_press(Career.current) and Career.load_saved(PATH).career_office.history[-1].kind=="press","actual native answer persists "+str(extent))
		agent=hub.find_child("CareerOfficeAgent",true,false) as Button
		hub.scroll.ensure_control_visible(agent)
		await settle()
		await click(view,agent)
		overlay=hub.office_overlay
		action=overlay.find_child("OfficeChoice_development",true,false) as Button
		sc=overlay.find_child("OfficeScroll",true,false)
		sc.ensure_control_visible(action)
		await settle()
		await click(view,action)
		check(Career.load_saved(PATH).agent_priority=="development" and Career.current.career_office.history[-1].kind=="agent","actual agent priority choice persists "+str(extent))
		coach=hub.find_child("CareerOfficeCoach",true,false) as Button
		hub.scroll.ensure_control_visible(coach)
		await settle()
		await click(view,coach)
		overlay=hub.office_overlay
		action=overlay.find_child("OfficeChoice_role",true,false) as Button
		sc=overlay.find_child("OfficeScroll",true,false)
		sc.ensure_control_visible(action)
		await settle()
		var trust:int=Career.current.trust
		await click(view,action)
		check(Career.load_saved(PATH).career_office.coach.goal=="role" and Career.current.trust==trust and hub.find_child("CareerOfficePlanProgress",true,false)!=null,"actual coach plan chosen, progress shown without bonus "+str(extent))
		# New duration counter via actual transfer card + confirmation.
		set_state(season)
		hub.render()
		await settle()
		var key:=str(offer.id).replace(":","_")
		var counter:=hub.find_child("ContractCounterDuration_"+key,true,false) as Button
		hub.scroll.ensure_control_visible(counter)
		await settle()
		sha=FileAccess.get_sha256(PATH)
		await click(view,counter)
		var confirmation:=hub.find_child("MarketDecisionDialog",true,false) as ConfirmationDialog
		check(confirmation!=null and confirmation.dialog_text.contains("+1 sezon") and FileAccess.get_sha256(PATH)==sha,"native duration review discloses one request, read-only "+str(extent))
		if confirmation!=null: confirmation.confirmed.emit()
		await settle()
		check(Career.load_saved(PATH).negotiations[offer.id].mode=="duration" and Career.current.contract==season.contract,"native confirmed term persisted without signing "+str(extent))
		view.queue_free()
		await settle()
	Career.session={}
	Career.current={}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("CAREER_OFFICE_240 ",checks-failures,"/",checks)
	quit(failures)
