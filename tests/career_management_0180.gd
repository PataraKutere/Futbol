extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Management=preload("res://scripts/career_management.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if ok: print("PASS CAREER_MANAGEMENT_0180 ",msg)
	else:
		failures+=1
		push_error("CAREER_MANAGEMENT_0180 "+msg)
func state_for(club:String,years:int=2)->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"
	d.club=club
	d.trust=70
	d.contract={"salary":Career.club(club).salary,"club":club,"seasons":years}
	d.league=League.fresh(club)
	d.season_objective=Career.Depth.new_objective(club,1)
	d.season_journey=Career.SeasonJourney.new_tracker(club,1,"CM")
	Career.normalize_competitions(d)
	return d
func good_match()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":216.0,"pass_attempts":9,"pass_completed":8,"shots":3,"on_target":2,"goals":1,"assists":1,"recoveries":2},true)
	return e
func weak_match()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":180.0,"position_seconds":180.0,"position_score_sum":35.0,"pass_attempts":4,"pass_completed":1,"losses":4,"fouls":2},true)
	return e
func season(d:Dictionary,kind:String,e:Dictionary,score:Array)->Dictionary:
	var next:=d.duplicate(true)
	for i in range(int(next.league.round),League.WEEKS):
		next=Career.apply_result(next,kind,e,"CM",score)
	return next
func awards(d:Dictionary)->Array:
	return d.trophies.filter(func(x): return Management.AWARDS.has(x.kind))
func loans(d:Dictionary)->Array:
	return Career.offers(Profile.current,d).filter(func(x): return x.kind=="loan")
func hub()->Node:
	var h=load("res://career.tscn").instantiate()
	root.add_child(h)
	return h
func run()->void:
	Career.save_path="user://career_management_0180.json"
	Profile.save_path="user://career_management_0180_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.merge({"first":"Berat","last":"Test","role":"CM","country":"Türkiye","age":19},true)
	for stat in Profile.STATS: Profile.current[stat]=75
	check(Profile.save(Profile.current,Profile.save_path),"isolated profile")
	Career.session={}
	var original:=state_for("zirve",2)
	original.wallet=123456
	original.training={"pass":3}
	for key in ["agent_priority","loan","national_callup"]: original.erase(key)
	check(Career.save(original,Career.save_path),"legacy schema-3 save written")
	var migrated:=Career.load_saved(Career.save_path)
	check(migrated.loan.is_empty() and migrated.national_callup.is_empty() and migrated.agent_priority=="minutes","legacy optional fields migrate without invented contract or callup")
	check(migrated.wallet==original.wallet and migrated.training.pass==original.training.pass and migrated.training.speed==0 and migrated.contract==original.contract and migrated.league.history==original.league.history,"legacy economic and sporting state unchanged")
	var qualified:=state_for("anadolu")
	check(Career.national_callup(Profile.current,qualified).is_empty(),"no early invitation")
	for i in 4:
		qualified=Career.apply_result(qualified,"starter",good_match(),"CM",[2,0])
	check(Career.national_callup(Profile.current,qualified).get("status","")=="invited" and qualified.national.country=="","real four-appearance form unlocks invitation without silently joining")
	var poor:=state_for("anadolu")
	for i in 4: poor=Career.apply_result(poor,"starter",weak_match(),"CM",[0,2])
	check(Career.national_callup(Profile.current,poor).is_empty(),"poor actual form cannot trigger invitation")
	Career.current=qualified.duplicate(true)
	check(Career.persist(Career.current),"save before invitation review")
	var view:=hub()
	await process_frame
	await process_frame
	var invitation:=view.find_child("CareerCallupNotice",true,false) as Button
	var accept:=view.find_child("CareerCallupAccept",true,false) as Button
	var decline:=view.find_child("CareerCallupDecline",true,false) as Button
	check(invitation!=null and accept!=null and decline!=null,"actual dashboard notice and both invitation choices")
	var before_sha:=FileAccess.get_sha256(Career.save_path)
	if decline:
		decline.pressed.emit()
		await process_frame
	var dialog:=view.find_child("MarketDecisionDialog",true,false) as ConfirmationDialog
	check(dialog!=null and dialog.dialog_text.contains("Bu sezon"),"decline dialog describes consequences")
	check(FileAccess.get_sha256(Career.save_path)==before_sha,"opening invitation dialog is read-only")
	if dialog:
		dialog.canceled.emit()
		await process_frame
	check(Career.national_callup(Profile.current,Career.current).status=="invited","cancel leaves invitation intact")
	if decline:
		decline.pressed.emit()
		await process_frame
		dialog=view.find_child("MarketDecisionDialog",true,false)
		if dialog: dialog.confirmed.emit()
	await process_frame
	await process_frame
	check(Career.current.national_callup.get("status","")=="declined" and Career.current.national.country=="","actual decline button records refusal, not cap")
	check(Career.national_callup(Profile.current,Career.load_saved(Career.save_path)).status=="declined","decline persists on reload")
	check(not Career.begin_competition("national",Profile.current) and Career.current.national_caps==0,"same-season refusal blocks entry and grants no caps")
	check(not Career.decide_callup(Profile.current,true),"decline cannot be silently reversed")
	Career.current=qualified.duplicate(true)
	check(Career.persist(Career.current),"restore distinct accepted invitation fixture")
	view.render()
	await process_frame
	accept=view.find_child("CareerCallupAccept",true,false)
	check(accept!=null,"reopened real invitation")
	if accept: accept.pressed.emit()
	await process_frame
	await process_frame
	check(Career.current.national_callup.get("status","")=="accepted" and Career.current.national.country=="Türkiye","accept joins correct national squad")
	check(Career.current.national_caps==0 and Career.current.xp==qualified.xp,"joining alone gives no cap or XP")
	check(Career.load_saved(Career.save_path).national_callup==Career.current.national_callup,"accept persists without losing eligibility")
	check(view.find_child("CareerCompetition_national",true,false)!=null,"accepted invite actual match button")
	check(Career.begin_competition("national",Profile.current) and Career.session.country=="Türkiye","real national fixture can be launched")
	check(Career.finish(good_match(),"CM",[2,0]) and Career.current.national_caps==1,"played national result grants actual cap")
	check(Career.current.league.round==4,"national fixture does not advance club league")
	view.queue_free()
	await process_frame
	# Actual season reducer (no fabricated season form / synthetic histories).
	var starter:=season(state_for("zirve"),"starter",good_match(),[2,0])
	var bench:=season(state_for("zirve"),"bench",good_match(),[2,0])
	var low:=season(state_for("zirve"),"bench",weak_match(),[0,2])
	check(starter.league.finished and starter.season_form.appearances==14 and starter.season_journey.entries.size()==14,"actual league reducer produces complete season ledger")
	check(awards(starter).size()==2,"complete strong season earns two measured personal awards")
	check(awards(low).is_empty(),"low actual grades and failed positional tasks earn no awards")
	var incomplete:=starter.duplicate(true)
	incomplete.season_journey.start_week=8
	incomplete.season_journey.entries=incomplete.season_journey.entries.slice(7)
	check(Management.personal_awards(incomplete).is_empty(),"partially observed legacy season cannot invent whole-season prizes")
	var before:=starter.duplicate(true)
	Career.season_personal_awards(starter)
	check(starter==before,"personal awards idempotent")
	check(Career.apply_result(starter,"starter",good_match(),"CM",[4,0])==starter,"finished season cannot award additional match")
	check(loans(starter).is_empty() and loans(low).is_empty(),"regular starter and failed scout evidence never create development loan")
	check(loans(bench).size()>0 and loans(bench).size()<=3,"limited starts with adequate observed bench form create bounded loan offers")
	var missing:=bench.duplicate(true)
	missing.selection_history=[]
	check(loans(missing).is_empty(),"legacy save without match evidence cannot claim loan interest")
	var chosen:Dictionary=loans(bench)[0] if not loans(bench).is_empty() else {}
	if chosen.is_empty():
		quit(1)
		return
	check(chosen.salary==bench.contract.salary and chosen.years==1 and chosen.parent_remaining==2 and chosen.parent_extension,"loan terms preserve wage, guarantee a parent contract after return and disclose extension")
	check(chosen.depth_relief>=4 and chosen.club!=bench.club and chosen.parent==bench.club,"loan only to a lower positional depth club")
	Career.current=bench.duplicate(true)
	check(Career.persist(Career.current),"save real bench window")
	view=hub()
	await process_frame
	await process_frame
	var priority:=view.find_child("CareerAgentPriority",true,false) as OptionButton
	check(priority!=null and priority.item_count==3,"actual agent priority selector")
	var before_offer_sha:=FileAccess.get_sha256(Career.save_path)
	var advice:=Career.agent_advice(Profile.current,Career.current)
	check(not advice.is_empty() and view.find_child("CareerAgentAdvice",true,false)!=null,"actual offer advice shown")
	check(Career.offers(Profile.current,Career.current).any(func(o):return o.id==advice.id),"agent recommends only real available offers")
	check(FileAccess.get_sha256(Career.save_path)==before_offer_sha,"reading recommendation is nonmutating")
	if priority:
		priority.select(1)
		priority.item_selected.emit(1)
	await process_frame
	await process_frame
	check(Career.current.agent_priority=="earnings" and Career.load_saved(Career.save_path).agent_priority=="earnings","agent decision persists from actual UI")
	var wages_advice:=Career.agent_advice(Profile.current,Career.current)
	var wage_offer:Dictionary={}
	var max_wages:=-1
	for offer in Career.offers(Profile.current,Career.current):
		max_wages=maxi(max_wages,int(offer.salary)*12*int(offer.years)+int(offer.bonus))
		if offer.id==wages_advice.id: wage_offer=offer
	check(not wage_offer.is_empty() and int(wage_offer.salary)*12*int(wage_offer.years)+int(wage_offer.bonus)==max_wages,"earnings recommendation uses actual term total")
	var name_key:=str(chosen.id).replace(":","_")
	var review:=view.find_child("ContractReview_"+name_key,true,false) as Button
	check(view.find_child("CareerLoanTerms_"+name_key,true,false)!=null and review!=null,"actual loan contract card and terms")
	before_offer_sha=FileAccess.get_sha256(Career.save_path)
	if review: review.pressed.emit()
	await process_frame
	dialog=view.find_child("MarketDecisionDialog",true,false)
	check(dialog!=null and dialog.dialog_text.contains("kiralık") and dialog.dialog_text.contains("Bonservis") and dialog.dialog_text.contains("uzatılır"),"review discloses parent, duration and contract extension")
	check(FileAccess.get_sha256(Career.save_path)==before_offer_sha,"reviewing loan does not mutate save")
	if dialog: dialog.confirmed.emit()
	await process_frame
	await process_frame
	var borrowed:=Career.current.duplicate(true)
	check(borrowed.club==chosen.club and borrowed.league.season==2 and borrowed.league.round==0,"accepted UI offer moves to real new team's next season")
	check(borrowed.loan.parent==bench.club and borrowed.loan.borrower==borrowed.club and borrowed.contract.seasons==1,"temporary club and parent separately persisted")
	check(borrowed.wallet==bench.wallet and borrowed.matches==bench.matches and borrowed.training==bench.training and borrowed.season_archive.size()==1,"loan has no unearned bonus and preserves existing career data")
	check(borrowed.transfers[-1].kind=="loan" and borrowed.national_callup.is_empty(),"loan history marked; invitation resets for new season")
	check(Career.load_saved(Career.save_path).loan==borrowed.loan,"load restores real parent contract")
	check(view.find_child("CareerActiveLoan",true,false)!=null,"new career hub shows active loan")
	check(Career.begin() and Career.session.club==borrowed.club,"actual loan team plays fixture")
	Career.session={}
	var loan_finished:=season(borrowed,"starter",good_match(),[2,0])
	Career.current=loan_finished
	check(Career.persist(Career.current),"complete loan season saved")
	var returns:=Career.offers(Profile.current,Career.current)
	check(returns.size()==1 and returns[0].kind=="return" and returns[0].club==bench.club,"end of loan mandates parent return rather than permanent ownership")
	check(not Career.accept_contract(Profile.current,chosen.id),"stale loan offer cannot be accepted again")
	view.render()
	await process_frame
	var return_button:=view.find_child("ContractReview_"+str(returns[0].id).replace(":","_"),true,false) as Button
	check(return_button!=null,"return contract actually displayed")
	if return_button: return_button.pressed.emit()
	await process_frame
	dialog=view.find_child("MarketDecisionDialog",true,false)
	check(dialog!=null and dialog.dialog_text.contains("Ana sözleşmenin kalan süresi"),"return confirmation explains parent contract")
	if dialog: dialog.confirmed.emit()
	await process_frame
	await process_frame
	var returned:=Career.current
	check(returned.club==bench.club and returned.loan.is_empty() and returned.contract.salary==bench.contract.salary,"return restores parent club and contract wage")
	check(returned.contract.seasons==1 and returned.league.season==3 and returned.transfers[-1].kind=="return","return consumes one contracted season, records history")
	check(returned.trust==Management.return_trust(borrowed.loan,loan_finished,Career.season_average(loan_finished)),"parent trust reflects measured loan season")
	check(returned.matches==loan_finished.matches and returned.wallet==loan_finished.wallet and returned.season_archive.size()==2,"return preserves match history and earnings")
	check(Career.load_saved(Career.save_path).loan.is_empty() and Career.load_saved(Career.save_path).agent_priority=="earnings","returned state and agent choice survive reload")
	check(not Career.set_agent_priority("invalid"),"unknown agent strategy rejected")
	check(Career.begin() and not Career.set_agent_priority("development"),"active match blocks changing career management contract preference")
	Career.session={}
	check(Career.set_agent_priority("development") and Career.load_saved(Career.save_path).agent_priority=="development","development strategy is a real persisted choice")
	var corrupted:=returned.duplicate(true)
	corrupted.loan={"parent":corrupted.club,"borrower":corrupted.club,"season":corrupted.league.season,"parent_salary":1,"parent_remaining":0,"parent_trust":95}
	corrupted.national_callup={"season":1,"country":"Türkiye","week":4,"status":"declined"}
	corrupted.agent_priority="invalid"
	check(Career.save(corrupted,Career.save_path),"invalid optional metadata fixture")
	var cleaned:=Career.load_saved(Career.save_path)
	check(cleaned.loan.is_empty() and cleaned.national_callup.is_empty() and cleaned.agent_priority=="minutes" and cleaned.club==corrupted.club and cleaned.wallet==corrupted.wallet,"invalid optional metadata is discarded without resetting legitimate career data")
	view.queue_free()
	await process_frame
	for path in [Career.save_path,Profile.save_path,Career.save_path+".match"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("CAREER_MANAGEMENT_0180 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
