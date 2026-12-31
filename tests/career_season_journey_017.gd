extends SceneTree
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const Profile=preload("res://scripts/profile.gd")
const Journey=preload("res://scripts/career_season_journey.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("CAREER_SEASON_JOURNEY "+label)
func _initialize()->void: run.call_deferred()
func actual_good()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":240.0,"position_seconds":220.0,"position_score_sum":194.0,"pass_attempts":9,"pass_completed":8,"goals":1,"assists":1,"shots":3,"on_target":2,"recoveries":2},true)
	return e
func actual_poor()->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":180.0,"position_seconds":160.0,"position_score_sum":64.0,"pass_attempts":5,"pass_completed":1,"losses":7,"fouls":2},true)
	return e
func setup_professional()->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"
	d.club="anadolu"
	d.league=League.fresh(d.club)
	d.contract={"club":d.club,"salary":45000,"seasons":2}
	d.trust=75
	return d
func run()->void:
	Career.save_path="user://career_journey_017.json"
	Profile.save_path="user://career_journey_017_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Futbolcu"
	Profile.current.role="CM"
	check(Profile.save(Profile.current,Profile.save_path),"profile written")
	var legacy:=setup_professional()
	for week in range(3): legacy.league=League.advance(legacy.league,legacy.club,[1,0])
	legacy.wallet=12345
	legacy.training={"pass":2}
	legacy.season_form={"matches":3,"rating_sum":21.0,"goals":1,"assists":1}
	legacy.erase("season_journey")
	legacy.erase("season_journey_archive")
	check(Career.save(legacy,Career.save_path),"pre-tracker career written")
	var old:=Career.load_saved(Career.save_path)
	check(old.season_journey.is_empty() and old.season_journey_archive.is_empty(),"legacy career has no fabricated personal form")
	check(old.wallet==12345 and old.training.pass==2 and old.league.history==legacy.league.history and int(old.season_form.matches)==3 and int(old.season_form.goals)==1 and int(old.season_form.assists)==1 and is_equal_approx(float(old.season_form.rating_sum),21.0),"old history and economics unchanged")
	var preview:=Journey.tracker_for(old,"CM")
	check(preview.start_week==4 and preview.entries.is_empty() and old.season_journey.is_empty(),"mid-season preview begins next fixture without mutating save")
	check(Journey.targets(preview).appearances==6 and Journey.targets(preview).tasks==4,"partial season goals proportional to remaining 11 weeks")
	var left:=Career.apply_result(old,"starter",actual_good(),"CM",[2,0])
	check(left.season_journey.entries.size()==1 and left.season_journey.entries[0].week==4 and left.season_journey.role=="CM","actual first tracked league fixture")
	var grade:=float(left.last.rating)
	check(is_equal_approx(left.season_journey.entries[0].grade,grade) and left.season_journey.entries[0].passed,"real career grade and measured role outcome")
	var before:=left.duplicate(true)
	Journey.record(left,3,"starter",actual_good(),"CM",grade,left.last.role_objective)
	check(left==before,"same week cannot add duplicate results")
	var reserved:=Career.apply_result(left,"reserve",actual_good(),"CM",[1,0])
	check(reserved.season_journey==left.season_journey and reserved.league.round==4,"reserve match excluded from league graph")
	var cup:=Career.apply_result(left,"club_cup",actual_good(),"CM",[2,0])
	check(cup.season_journey==left.season_journey and cup.league.round==left.league.round,"cup cannot invent a league week")
	left=Career.apply_result(left,"bench",Career.events(),"CM",[0,1])
	check(left.season_journey.entries[-1].kind=="bench" and left.season_journey.entries[-1].grade==0.0 and left.season_journey.entries[-1].seconds==0.0,"unused bench is real week not rated")
	var cameo:=actual_good()
	cameo.seconds=8.0
	cameo.position_seconds=8.0
	left=Career.apply_result(left,"bench",cameo,"CM",[2,0])
	check(left.season_journey.entries[-1].grade==0.0 and is_equal_approx(left.season_journey.entries[-1].seconds,8.0),"short cameo recorded but excluded from comparative rating")
	var injured:=left.duplicate(true)
	injured.story_pending={"kind":"injury"}
	left=Career.story_choice(injured,"rest")
	check(left.league.round==7 and left.season_journey.entries[-1].kind=="rest" and left.season_journey.entries[-1].grade==0.0,"rest advances real fixture without rating")
	check(left.matches==injured.matches and left.xp==injured.xp and left.skill_points==injured.skill_points,"rest still grants no player stats or XP")
	var partial:=Journey.evaluate(left.season_journey)
	check(partial.appearances==2 and partial.rated==1 and partial.role_rated==1 and partial.fixtures==4 and partial.rested==1 and partial.average==grade,"form averages exclude unused bench, cameo and injury rest")
	left=Career.apply_result(left,"starter",actual_good(),"ST",[2,0])
	partial=Journey.evaluate(left.season_journey)
	check(left.season_journey.role=="CM" and partial.rated==2 and partial.role_rated==1 and partial.tasks_passed==1,"other role is genuine graph form but cannot satisfy locked target")
	check(Journey.targets(Journey.new_tracker("anadolu",1,"ST")).metric=="İsabetli şut" and Journey.targets(Journey.new_tracker("anadolu",1,"GK")).metric.contains("Kurtarış"),"role-specific goals from existing actual match assignments")
	var bad:Dictionary=left.season_journey.duplicate(true)
	bad.entries.append({"week":9,"role":"CM","kind":"starter","grade":10.0,"seconds":200.0,"position":90,"measured":true,"passed":true})
	bad.entries.append(bad.entries[0].duplicate(true))
	bad.entries.append({"week":8,"role":"XX","kind":"starter","grade":"ten","seconds":10.0,"position":90})
	check(Journey.clean_tracker(bad,left.club,1,8)==left.season_journey,"invalid, future and duplicate rows rejected")
	check(Career.save(left,Career.save_path) and Career.load_saved(Career.save_path).season_journey==left.season_journey,"exact partial ledger survives save/reload")
	# Six and then fourteen real league fixture completions via production session entry.
	var offered:=Career.fresh()
	offered.stage="offer"
	offered.club="anadolu"
	offered.trust=80
	Career.current=offered
	Career.session={}
	check(Career.sign_offer() and Career.current.season_journey.start_week==1 and Career.current.season_journey.entries.is_empty(),"real first contract initializes unplayed season goal")
	for i in range(League.WEEKS):
		check(Career.begin(),"actual league entry "+str(i+1))
		check(Career.finish(actual_good(),"CM",[2,0]),"actual finish writes week "+str(i+1))
	var final:=Career.current.duplicate(true)
	var report:=Journey.evaluate(final.season_journey,true)
	check(final.league.finished and final.season_journey.entries.size()==14 and report.role_rated==14 and report.tasks_passed==14,"all 14 actual league results reflected")
	check(report.status=="passed" and report.average>=report.goals.grade,"real performance meets season goal")
	check(report.trend!=null and absf(float(report.trend))<=0.1,"stable performances have stable last-three trend")
	check(Career.apply_result(final,"starter",actual_good(),"CM",[3,0])==final,"finished season cannot double-count")
	var failed_state:=setup_professional()
	for i in range(League.WEEKS): failed_state=Career.apply_result(failed_state,"starter",actual_poor(),"CM",[0,2])
	var failed_report:=Journey.evaluate(failed_state.season_journey,true)
	check(failed_report.status=="missed" and failed_report.position_measured==14 and failed_report.tasks_passed==0 and failed_report.average<failed_report.goals.grade,"low genuine performance misses the personal target")
	var improving:=setup_professional()
	for i in range(6): improving=Career.apply_result(improving,"starter",actual_poor() if i<3 else actual_good(),"CM",[2,0])
	var improvement:=Journey.evaluate(improving.season_journey)
	check(improvement.trend!=null and float(improvement.trend)>0.0,"three recent actual stronger performances improve trend")
	var unused:=setup_professional()
	for i in range(League.WEEKS): unused=Career.apply_result(unused,"bench",Career.events(),"CM",[0,1])
	var unused_report:=Journey.evaluate(unused.season_journey,true)
	check(unused_report.status=="insufficient" and unused_report.appearances==0 and unused_report.rated==0 and unused_report.trend==null,"unused bench season not graded zero or falsely failed")
	# Actual career UI navigation, label values and rendered-size constraints.
	var before_hash:=FileAccess.get_sha256(Career.save_path)
	for target_size in [Vector2i(1280,576),Vector2i(960,540)]:
		var viewport:=SubViewport.new()
		viewport.size=target_size
		root.add_child(viewport)
		var hub=load("res://career.tscn").instantiate()
		viewport.add_child(hub)
		for i in range(20): await process_frame
		var nav:=hub.find_child("CareerJumpJourney",true,false) as Button
		var chart:=hub.find_child("CareerSeasonFormChart",true,false) as Control
		var status:=hub.find_child("CareerPersonalSeasonStatus",true,false) as Label
		var task:=hub.find_child("CareerSeasonTaskProgress",true,false) as ProgressBar
		check(nav!=null and chart!=null and status!=null and status.text.contains("Başarıldı") and task!=null and task.max_value==5,"real menu card with original data "+str(target_size))
		if nav!=null and chart!=null:
			nav.pressed.emit()
			for i in range(12): await process_frame
			check(chart.tracker.entries==final.season_journey.entries and chart.size.x>=100.0 and chart.get_global_rect().end.x<=float(target_size.x),"real navigation and chart fits "+str(target_size))
			check(hub.scroll.scroll_vertical>0,"career journal navigation scrolls")
		viewport.queue_free()
		await process_frame
	check(FileAccess.get_sha256(Career.save_path)==before_hash,"reading form never mutates save")
	# Renew/stay action archives the tracked performance before reset.
	var offer:Dictionary={}
	for item in Career.offers(Profile.current,final):
		if item.kind in ["stay","renew"]:
			offer=item
			break
	check(not offer.is_empty() and Career.accept_contract(Profile.current,offer.id),"actual renewal starts next season")
	var next:=Career.current
	check(next.league.season==2 and next.season_journey.entries.is_empty() and next.season_journey.role=="CM" and next.season_journey_archive.size()==1,"new season resets current only")
	check(Journey.evaluate(next.season_journey_archive[0],true).status=="passed" and next.season_journey_archive[0].entries==final.season_journey.entries,"finished real form archived unchanged")
	check(Career.load_saved(Career.save_path).season_journey_archive==next.season_journey_archive and next.matches==final.matches,"archive persisted without overwriting career statistics")
	print("CAREER_SEASON_JOURNEY_017 %d/%d" % [checks-failures,checks])
	quit(failures)
