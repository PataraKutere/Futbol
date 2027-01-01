extends SceneTree
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const Profile=preload("res://scripts/profile.gd")
const Depth=preload("res://scripts/career_depth.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func _initialize()->void: run.call_deferred()
func good_match()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":216.0,"pass_attempts":9,"pass_completed":8,"shots":3,"on_target":2,"goals":1,"assists":1,"recoveries":2},true)
	return e
func run()->void:
	var venue_history:Dictionary={"history":[]}
	for i in 4:
		venue_history.history.append([{"home":"yildirim","away":"marti","hs":3,"as":0}])
	check(League.venue_form_factor(venue_history,"yildirim",true)>1.0 and League.venue_form_factor(venue_history,"marti",false)<1.0,"home/away history influences future fixtures")
	check(League.venue_form_factor(venue_history,"yildirim",false)==1.0,"unknown venue stays neutral")
	check(League.simulated_fixture_score(venue_history,"yildirim","marti")==League.simulated_fixture_score(venue_history,"yildirim","marti"),"simulation remains deterministic")

	Career.save_path="user://career_depth_0149.json"
	Profile.save_path="user://career_depth_0149_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Kariyer"
	Profile.current.role="CM"
	for key in Profile.STATS: Profile.current[key]=75
	check(Profile.save(Profile.current,Profile.save_path),"profile fixture save")
	var original:=Career.fresh()
	original.stage="professional"
	original.club="anadolu"
	original.contract={"salary":45000,"seasons":1,"club":original.club}
	original.league=League.fresh(original.club)
	original.league=League.advance(original.league,original.club,[2,0])
	original.league=League.advance(original.league,original.club,[1,1])
	original.league=League.advance(original.league,original.club,[0,1])
	original.wallet=12345
	original.training={"pass":2}
	original.trust=75
	for key in ["season_objective","contract_promise","season_archive"]:
		original.erase(key)
	original.league.erase("strengths")
	var old:=FileAccess.open(Career.save_path,FileAccess.WRITE)
	old.store_string(JSON.stringify({"schema":1,"career":original}))
	old.close()
	Career.current=Career.load_saved(Career.save_path)
	check(Career.current.season_objective.is_empty() and Career.current.contract_promise.is_empty() and Career.current.season_archive.is_empty(),"legacy save invents no goals/promises/season history")
	check(Career.current.wallet==12345 and Career.current.training.pass==2 and Career.current.league.history==original.league.history and Career.current.league.table==original.league.table,"old standings and economics unchanged")
	var form:=League.form(Career.current.league,original.club)
	check(form.results==["G","B","M"] and form.points==4 and form.gf==3 and form.ga==2,"form from real fixture ledger")
	var fixture:=League.next_fixture(Career.current.league,original.club)
	check(fixture.context.own_form==form and fixture.context.opponent_form.played==3 and fixture.context.rank==League.row_for(Career.current.league,original.club).rank,"next fixture reflects actual standings and rival form")
	var first:=League.advance(Career.current.league,original.club,[3,1])
	var second:=League.advance(Career.current.league,original.club,[3,1])
	check(first==second and first.history.slice(0,3)==original.league.history and first.table[original.club].points==7,"deterministic simulation only fills next week")
	# New season/contract initialized as production would: league outcomes
	# come exclusively from result reducer, not from fabricated history entries.
	var state:=Career.fresh()
	state.stage="offer"
	state.club="anadolu"
	state.trust=75
	Career.current=state
	check(Career.sign_offer() and Career.current.season_objective.target_rank==4,"professional contract creates club-specific season target")
	for i in range(League.WEEKS):
		check(Career.begin(),"actual league session opens week "+str(i+1))
		check(Career.finish(good_match(),"CM",[2,0]),"actual league result saves week "+str(i+1))
	check(Career.current.league.finished and Career.current.season_objective.status=="passed" and Career.current.season_objective.appearances==14,"season objective resolves from real final rank and appearances")
	check(Career.current.season_form.appearances==14 and Career.season_average(Career.current)>7.4,"season form records actual appearance ratings")
	var finished:=Career.current.duplicate(true)
	check(Career.apply_result(finished,"starter",good_match(),"CM",[3,0])==finished,"season cannot duplicate league results or goal reward")
	var offers:=Career.offers(Profile.current,finished)
	var elite:Dictionary={}
	var development:Dictionary={}
	for offer in offers:
		if offer.club=="zirve": elite=offer
		if offer.club=="kayisdagi": development=offer
	check(not elite.is_empty() and not development.is_empty() and elite.expectation.role=="rotation" and development.expectation.role=="starter","same real performance receives different squad role by club requirements")
	check(Depth.expectation_text(elite).contains("ilk 5 hafta") and not Depth.expectation_text(development).is_empty(),"transfer terms include concrete real performance promises")
	var before_sha:=FileAccess.get_sha256(Career.save_path)
	var hub=load("res://career.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	await process_frame
	var role_label:=hub.find_child("CareerMarketExpectation_"+str(elite.id).replace(":","_"),true,false) as Label
	check(role_label!=null and role_label.text.contains("Rotasyon"),"actual transfer window displays squad role and target")
	var review:=hub.find_child("ContractReview_"+str(elite.id).replace(":","_"),true,false) as Button
	check(review!=null,"actual offer review available")
	if review==null:
		quit(1)
		return
	review.pressed.emit()
	await process_frame
	var dialog:=hub.find_child("MarketDecisionDialog",true,false) as ConfirmationDialog
	check(dialog!=null and dialog.dialog_text.contains("Rotasyon") and dialog.dialog_text.contains("ilk 5 hafta"),"contract review shows performance obligations")
	check(FileAccess.get_sha256(Career.save_path)==before_sha,"reading terms does not mutate save")
	dialog.confirmed.emit()
	await process_frame
	await process_frame
	var transferred:=Career.current.duplicate(true)
	check(transferred.club=="zirve" and transferred.league.season==2 and transferred.league.round==0 and transferred.season_objective.target_rank==1,"accepted transfer creates new club-specific trophy target")
	check(transferred.contract_promise.role=="rotation" and transferred.contract_promise.appearances==0 and transferred.season_archive.size()==1 and transferred.season_archive[0].matches==14,"transfer archives real previous record and starts unplayed promise")
	check(transferred.matches==finished.matches and transferred.wallet==finished.wallet+elite.bonus and transferred.training==finished.training,"signed transfer preserves career and prior statistics")
	check(transferred.league.strengths.size()==7 and League.restore(transferred.league,transferred.club).strengths==transferred.league.strengths,"evolved opponent season strengths survive league restore")
	var changes:=0
	for rival in League.OPPONENTS:
		if int(transferred.league.strengths[rival.id])!=int(rival.power): changes+=1
	check(changes>0,"season actual results evolve opposing clubs")
	check(hub.find_child("CareerSeasonObjective",true,false)!=null and hub.find_child("CareerContractPromise",true,false)!=null and hub.find_child("CareerArchivedSeason1",true,false)!=null and hub.find_child("CareerFixtureStakes",true,false)!=null,"actual career menu shows objective, contract progress, archive and match context")
	hub.queue_free()
	await process_frame
	var reloaded:=Career.load_saved(Career.save_path)
	check(reloaded.contract_promise==transferred.contract_promise and reloaded.season_archive==transferred.season_archive and reloaded.league.strengths==transferred.league.strengths,"new season evidence persists across load")
	check(Career.begin(),"new career season starts real fixture")
	var strength:int=Career.session.opponent_strength
	var match_scene=load("res://main.tscn").instantiate()
	root.add_child(match_scene)
	await physics_frame
	match_scene.set_physics_process(false)
	var opponent_identity:Dictionary=match_scene.players[11].identity
	var expected_gen:=clampi(clampi(strength,45,90)+1,40,99)
	check(match_scene.career_match and opponent_identity.role=="ST" and Profile.rating(opponent_identity)==expected_gen and int(opponent_identity.shot)>int(opponent_identity.defense),"actual role-weighted opponent ability exactly reflects fixture strength")
	check(match_scene.user.identity.pass==Career.effective_profile(Profile.current).pass,"controlled player attributes unchanged")
	match_scene.queue_free()
	await process_frame
	Career.session={}
	# Compare a successful first-five-week promise to five unused appearances.
	var high:=transferred.duplicate(true)
	var low:=transferred.duplicate(true)
	var idle:=Career.events()
	for i in range(5):
		high=Career.apply_result(high,"starter",good_match(),"CM",[1,0])
		low=Career.apply_result(low,"bench",idle,"CM",[0,1])
	check(high.contract_promise.status=="passed" and high.contract_promise.appearances==5 and high.contract_promise.starts==5,"actual performances resolve promise success")
	check(low.contract_promise.status=="missed" and low.contract_promise.appearances==0 and low.season_form.appearances==0 and Career.season_average(low)==0.0,"unused bench games cannot fabricate appearances or satisfy contract")
	var subsequent:=Career.apply_result(high,"starter",good_match(),"CM",[1,0])
	check(subsequent.contract_promise.appearances==5 and subsequent.contract_promise.status=="passed","contract outcome cannot award itself twice")
	var injured:=transferred.duplicate(true)
	injured.story_pending={"kind":"injury"}
	var rested:=Career.story_choice(injured,"rest")
	check(rested.league.round==1 and rested.contract_promise.deadline==6 and rested.contract_promise.appearances==0 and rested.matches==injured.matches and rested.xp==injured.xp,"injury extends promise, not personal stats")
	print("CAREER_DEPTH_0149: %d/%d checks passed" % [checks-failures,checks])
	quit(1 if failures else 0)
