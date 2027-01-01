extends SceneTree
# Exercise normal slot paths, begin/finish, contract and retirement reducers
# from a 16-year-old academy prospect through 25 complete league seasons.
# Match event payloads are deterministic fixtures (physical match/drill
# entry-point tests run separately); no state/age or league counters are forced.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Entry=preload("res://scripts/entry.gd")
const LIFE=preload("res://scripts/career_lifecycle.gd")
const PROFILE_BASE:="user://lifecycle_100_footballer.json"
const CAREER_BASE:="user://lifecycle_100_career.json"
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("CAREER_LIFECYCLE_100 "+msg)

func use_slot(i:int)->void:
	Profile.save_path=Entry.slot_path(PROFILE_BASE,i)
	Career.save_path=Entry.slot_path(CAREER_BASE,i)
	Profile.current=Profile.load_saved(Profile.save_path)
	Career.current={}
	Career.session={}
	Career.weekly_drill_ticket={}
	Career.ensure()

func good_events()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":216.0,"pass_attempts":10,"pass_completed":9,"shots":3,"on_target":2,"goals":1,"assists":1,"recoveries":3,"key_passes":2,"pressured_passes":3,"pressured_completed":3,"stamina_samples":4,"stamina_sum":3.8,"xg":0.8},true)
	return e

func run()->void:
	for slot in [1,2,3]:
		for path in [Entry.slot_path(PROFILE_BASE,slot),Entry.slot_path(CAREER_BASE,slot),Entry.slot_path(CAREER_BASE,slot)+".match"]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var base:=Profile.defaults()
	base.merge({"first":"Onaltı","last":"Kariyer","role":"CM","age":16},true)
	check(Profile.save(base,Entry.slot_path(PROFILE_BASE,1)),"slot 1 young profile saved")
	var other:=base.duplicate(true)
	other.first="Başka"
	other.age=19
	check(Profile.save(other,Entry.slot_path(PROFILE_BASE,2)),"slot 2 age-19 profile saved")
	var legacy:=Career.fresh()
	legacy.erase("start_age")
	legacy.erase("retirement")
	legacy.stage="professional"
	legacy.club="anadolu"
	legacy.contract={"club":"anadolu","salary":45000,"seasons":2}
	legacy.wallet=73250
	legacy.earnings=93250
	legacy.training={"pass":7}
	legacy.league=League.fresh(legacy.club,6)
	legacy.league=League.advance(legacy.league,legacy.club,[2,0])
	Career.normalize_competitions(legacy)
	check(Career.save(legacy,Entry.slot_path(CAREER_BASE,2)),"schema-3 optional-field-free save from season 6")
	var slot2_hash:=FileAccess.get_sha256(Entry.slot_path(CAREER_BASE,2))
	var slot2_profile_hash:=FileAccess.get_sha256(Entry.slot_path(PROFILE_BASE,2))
	use_slot(1)
	check(Career.current.start_age==16 and LIFE.age(Profile.current,Career.current)==16,"slot 1 starts age 16")
	check(LIFE.chapter(Profile.current,Career.current).title=="İlk adım","academy story uses initial stage")
	check(LIFE.chapter_context({"stage":"academy","trial_count":1}).contains("1/2"),"journal follows actual academy progress")
	check(LIFE.chapter_context({"stage":"professional","injury_weeks":2}).contains("2 hafta"),"injury return context is derived")
	check(LIFE.chapter_context({"stage":"professional","trust":25})!=LIFE.chapter_context({"stage":"professional","trust":80}),"selection context responds to trust")
	check(LIFE.chapter_context({"stage":"professional","league":{"finished":true}}).contains("Sezon tamamlandı"),"season story follows real completion")
	check(Career.choose("marmara"),"choose real academy")
	check(not Career.retire(Profile.current),"young active academy cannot retire")
	for i in 2:
		check(Career.begin() and Career.session.kind=="trial","launch actual academy trial")
		check(Career.finish(good_events(),"CM",[2,0]),"finish actual academy trial")
	check(Career.current.stage=="offer" and Career.current.academy_matches==2 and Career.current.matches==0,"qualified trials do not become professional stats")
	check(Career.sign_offer() and Career.current.stage=="professional" and Career.current.league.season==1,"actual professional contract")
	check(Career.current.contract.salary==12500 and Career.current.trust>=48,"contract wage and trust")
	var peak:Dictionary={}
	for year in range(1,26):
		var actual_age:=15+year
		var chapter:=LIFE.chapter(Profile.current,Career.current,"Marmara")
		var expected:="Kendini kanıtla" if actual_age<=20 else ("Zirveye yürüyüş" if actual_age<=30 else ("Sahanın tecrübesi" if actual_age<35 else "Son forma"))
		check(chapter.title==expected and not str(chapter.text).is_empty(),"correct chapter at age %d"%actual_age)
		check(Career.current.league.season==year and LIFE.age(Profile.current,Career.current)==actual_age and Career.effective_profile(Profile.current,Career.current).age==actual_age,"age from actual rollover: %d"%actual_age)
		check(Profile.current.age==16 and Career.current.start_age==16,"base profile remains stable")
		check(not Career.retire(Profile.current),"active season cannot retire even at final age")
		if year==1:
			var ticket:=Career.begin_weekly_drill("pass")
			check(not ticket.is_empty() and Career.complete_weekly_drill(ticket,6,6),"weekly reward reducer consumes legitimate slot ticket")
			check(not Career.weekly_drill_available(Career.current) and not Career.complete_weekly_drill(ticket,6,6),"weekly reward cannot duplicate")
			var practice:=Career.begin_weekly_drill("dribble",true)
			var before_practice:=Career.current.duplicate(true)
			check(not practice.is_empty() and Career.complete_weekly_drill(practice,3,6) and Career.current==before_practice,"free practice awards no XP and changes no career")
		for week in League.WEEKS:
			check(Career.begin() and Career.session.kind in ["starter","bench"],"real fixture launch %d/%d"%[year,week+1])
			if Career.session.is_empty(): quit(1); return
			check(Career.finish(good_events(),"CM",[2,0]),"real fixture finish %d/%d"%[year,week+1])
			check(Career.current.league.round==week+1,"fixture advances exactly once")
		check(Career.current.league.finished and Career.current.season_journey.entries.size()==League.WEEKS,"complete season journal")
		check(Career.current.matches==year*League.WEEKS and Career.current.goals==year*League.WEEKS,"cumulative stats never reset")
		check(Career.current.earnings>0 and Career.current.wallet==Career.current.earnings,"actual wages and match bonus preserved")
		if year==1:
			check(Career.current.starts>0 and Career.current.trust>=65 and Career.current.level>1,"earned starter trust and XP")
			check(Career.current.training.get("shot",0)+Career.current.training.get("pass",0)>0,"sustained performances grow a real attribute")
		if year==15:
			peak=Career.effective_profile(Profile.current,Career.current)
		if actual_age<35:
			check(not LIFE.can_retire(Profile.current,Career.current) and not Career.retire(Profile.current),"retirement before age 35 rejected")
		elif actual_age<40:
			check(LIFE.can_retire(Profile.current,Career.current) and not LIFE.must_retire(Profile.current,Career.current),"optional retirement after 35")
		if year<25:
			check(not Career.offers(Profile.current,Career.current).is_empty(),"real available contract")
			check(Career.new_season(),"roll into next signed season")
			check(Career.current.season_archive.size()==year and Career.current.season_journey_archive.size()==year,"archive keeps every observed season")
			# Reopen the same disk slot every year to validate persisted age, history and salary.
			var previous:=Career.current.duplicate(true)
			use_slot(1)
			check(Career.current.league.season==year+1 and Career.current.earnings==previous.earnings and Career.current.goals==previous.goals and Career.current.start_age==16,"real load after signed rollover")
		else:
			check(LIFE.must_retire(Profile.current,Career.current) and Career.offers(Profile.current,Career.current).is_empty() and not Career.new_season(),"age 40 final season cannot sign another")
			var live:=Career.effective_profile(Profile.current,Career.current)
			check(int(live.speed)<int(peak.speed) and int(live.stamina)<int(peak.stamina) and int(live.pass)>=int(peak.pass),"aging reduces physical capability, not earned technique")
	check(FileAccess.get_sha256(Entry.slot_path(CAREER_BASE,2))==slot2_hash and FileAccess.get_sha256(Entry.slot_path(PROFILE_BASE,2))==slot2_profile_hash,"25 seasons leave another occupied slot byte-for-byte untouched")
	# Verify final retirement truthfully through the real career scene and its
	# explicit confirm/cancel button, not just through a static model function.
	var view:Node=load("res://career.tscn").instantiate()
	root.add_child(view)
	await process_frame
	await process_frame
	var age_label:=view.find_child("CareerAge",true,false) as Label
	check(age_label!=null and age_label.text.contains("40 yaş"),"actual UI shows age 40")
	var button:=view.find_child("CareerRetireButton",true,false) as Button
	check(button!=null and view.find_child("CareerMatchPrimary",true,false)==null,"mandatory final choice not a replay or contract button")
	var before_sha:=FileAccess.get_sha256(Career.save_path)
	if button: button.pressed.emit()
	await process_frame
	var dialog:=view.find_child("MarketDecisionDialog",true,false) as ConfirmationDialog
	check(dialog!=null and dialog.dialog_text.contains("40 yaş"),"actual retirement dialog states age and outcome")
	if dialog: dialog.canceled.emit()
	await process_frame
	check(FileAccess.get_sha256(Career.save_path)==before_sha,"cancel leaves career intact")
	if button: button.pressed.emit()
	await process_frame
	dialog=view.find_child("MarketDecisionDialog",true,false) as ConfirmationDialog
	if dialog: dialog.confirmed.emit()
	await process_frame
	await process_frame
	check(Career.current.stage=="retired" and Career.selection(Career.current)=="retired" and Career.current.retirement.age==40 and Career.current.retirement.reason=="age_limit","confirmed real retirement")
	check(Career.current.season_archive.size()==25 and Career.current.season_journey_archive.size()==25,"final season archived without truncating prior career")
	check(view.find_child("CareerRetiredSummary",true,false)!=null and view.find_child("CareerMatchPrimary",true,false)==null,"retired dashboard contains no game launch")
	var all_button:=view.find_child("CareerToggleSeasonHistory",true,false) as Button
	check(all_button!=null,"full season history available")
	if all_button: all_button.pressed.emit()
	await process_frame
	await process_frame
	check(view.find_child("CareerArchivedSeason1",true,false)!=null and view.find_child("CareerArchivedSeason25",true,false)!=null,"full history UI displays both first and final season")
	check(LIFE.chapter(Profile.current,Career.current).title=="Mirasın","retired story reflects terminal state")
	var terminal:=Career.current.duplicate(true)
	var terminal_sha:=FileAccess.get_sha256(Career.save_path)
	check(not Career.begin() and not Career.begin_competition("club_cup",Profile.current) and not Career.train(Profile.current,"speed") and Career.begin_weekly_drill("pass").is_empty(),"retirement blocks new matches, XP and training")
	check(Career.apply_result(Career.current,"starter",good_events(),"CM",[2,0])==terminal and not Career.retire(Profile.current),"retirement is idempotent and freezes match results")
	check(FileAccess.get_sha256(Career.save_path)==terminal_sha,"terminal actions do not mutate disk")
	view.queue_free()
	await process_frame
	# Reopen earlier schema-3 slot after finishing another slot.
	use_slot(2)
	check(LIFE.age(Profile.current,Career.current)==24 and Career.current.start_age==19,"legacy age inferred using its own profile and season")
	check(Career.current.wallet==73250 and Career.current.training.pass==7 and Career.current.league.round==1 and Career.current.retirement.is_empty(),"legacy progress, training and money survive")
	check(FileAccess.get_sha256(Career.save_path)==slot2_hash,"opening legacy slot is read-only")
	check(Career.persist(Career.current) and Career.load_saved(Career.save_path).start_age==19,"first normal legacy write persists age")
	# A player still in the reserve squad has an explicit calendar choice:
	# the existing reserve match never advances the first team's league;
	# this separate simulated team fixture does and grants no personal XP.
	var reserve:=Career.current.duplicate(true)
	reserve.trust=20
	reserve.skill_points=3
	reserve.xp=10
	check(Career.persist(reserve) and Career.selection(Career.current)=="reserve","low trust reserve fixture setup")
	check(Career.begin() and Career.session.kind=="reserve" and not Career.advance_reserve_week() and not Career.retire(Profile.current),"active reserve match cannot skip team fixture or retire")
	Career.session={}
	var ticket:=Career.begin_weekly_drill("pass")
	check(not ticket.is_empty() and not Career.advance_reserve_week(),"active training cannot be silently skipped")
	Career.cancel_weekly_drill(ticket)
	view=load("res://career.tscn").instantiate()
	root.add_child(view)
	await process_frame
	await process_frame
	var advance:=view.find_child("CareerReserveAdvance",true,false) as Button
	check(advance!=null,"reserve calendar advance offered through actual hub")
	var reserve_sha:=FileAccess.get_sha256(Career.save_path)
	if advance: advance.pressed.emit()
	await process_frame
	dialog=view.find_child("MarketDecisionDialog",true,false)
	check(dialog!=null and dialog.dialog_text.contains("XP"),"simulate confirms no personal result")
	if dialog: dialog.canceled.emit()
	await process_frame
	check(FileAccess.get_sha256(Career.save_path)==reserve_sha,"cancel reserve calendar advancement changes nothing")
	if advance: advance.pressed.emit()
	await process_frame
	dialog=view.find_child("MarketDecisionDialog",true,false)
	if dialog: dialog.confirmed.emit()
	await process_frame
	await process_frame
	check(Career.current.league.round==2 and Career.current.matches==reserve.matches and Career.current.xp==reserve.xp and Career.current.training==reserve.training and Career.current.trust==reserve.trust,"simulated first-team fixture advances league only")
	check(Career.advance_reserve_week() and Career.advance_reserve_week() and Career.current.league.round==4,"reserve can continue calendar and reach payday")
	check(Career.current.wallet==reserve.wallet+reserve.contract.salary and Career.current.earnings==reserve.earnings+reserve.contract.salary,"reserve calendar pays ordinary contracted wage, no match bonus")
	var ledger:=Career.SeasonJourney.evaluate(Career.current.season_journey)
	check(ledger.unselected==3 and ledger.appearances==0 and ledger.rated==0 and Career.load_saved(Career.save_path).season_journey==Career.current.season_journey,"reserve weeks have honest journal entries and persist")
	view.queue_free()
	await process_frame
	use_slot(1)
	check(Career.current.stage=="retired" and Career.current.retirement==terminal.retirement and Career.current.earnings==terminal.earnings and Career.current.goals==terminal.goals and Career.current.season_archive.size()==25,"retirement summary survives actual reopened save")
	check(FileAccess.get_sha256(Career.save_path)==terminal_sha,"opening retired slot does not rewrite archive")
	check(not FileAccess.file_exists(Entry.slot_path(PROFILE_BASE,3)) and not FileAccess.file_exists(Entry.slot_path(CAREER_BASE,3)),"third empty slot not created by career activity")
	print("CAREER_LIFECYCLE_100 %d/%d | completed seasons=%d, age=%d, league appearances=%d, earnings=%d" % [checks-failures,checks,Career.current.retirement.season,Career.current.retirement.age,Career.current.matches,Career.current.earnings])
	quit(1 if failures else 0)
