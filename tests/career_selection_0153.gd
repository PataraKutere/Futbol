extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Selection=preload("res://scripts/career_selection.gd")
var checks:=0
var failures:=0
func check(v:bool,msg:String)->void:
	checks+=1
	if not v:
		failures+=1
		push_error(msg)
func _initialize()->void: call_deferred("run")
func state_for(club:String)->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"
	d.club=club
	d.trust=85
	d.contract={"salary":Career.club(club).salary,"club":club,"seasons":1}
	d.league=League.fresh(club)
	Career.normalize_competitions(d)
	return d
func event(good:bool)->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":220.0 if good else 30.0,"pass_attempts":9,"pass_completed":8 if good else 1,"shots":3 if good else 0,"on_target":2 if good else 0,"goals":1 if good else 0,"assists":1 if good else 0,"recoveries":2 if good else 0},true)
	return e
func run()->void:
	Career.save_path="user://career_selection_0153.json"
	Profile.current=Profile.defaults()
	Profile.current.merge({"first":"Test","last":"Player","role":"CM","country":"Nijerya","age":17},true)
	for stat in Profile.STATS: Profile.current[stat]=75
	var good:=state_for("anadolu")
	var bad:=state_for("anadolu")
	for i in range(4):
		good=Career.apply_result(good,"starter",event(true),"CM",[2,0])
		bad=Career.apply_result(bad,"starter",event(false),"CM",[0,2])
	good.trust=85
	bad.trust=85
	check(good.selection_history.size()==4 and bad.selection_history.size()==4,"Actual reducer records fixture evidence")
	check(Career.selection(good)=="starter" and Career.selection(bad)=="bench","Same trust, real form determines coach decision")
	var no_show:=good.duplicate(true)
	for i in 5:
		Selection.record(no_show,"bench","CM",Career.events(),5.0,{})
	check(not Selection.lineup(no_show,"CM",true).starter,"Unused bench cannot count as match evidence")
	var switched:=good.duplicate(true)
	check(not Selection.lineup(switched,"GK",true).starter and not Selection.national(switched,{"role":"GK"},75,7.5).eligible,"Position changes cannot import role-specific proof")
	check(not Career.competition_fixture("national",Profile.current,good).is_empty(),"Eligible Nigerian national invitation")
	check(Career.competition_fixture("national",Profile.current,bad).is_empty(),"Poor form no invitation")
	var n:=Career.national_selection(Profile.current,good)
	check(n.eligible and n.score>=n.target and n.form.appearances==4,"National positional rank derives from played events")
	var weak_n:=Career.national_selection(Profile.current,bad)
	check(not weak_n.eligible and weak_n.score<n.score,"National ranking reacts to poor performance")
	Career.current=good.duplicate(true)
	Career.session={}
	check(Career.persist(Career.current),"Save evidence")
	var reload:=Career.load_saved(Career.save_path)
	check(reload.selection_history==good.selection_history,"History round trip")
	var hub=load("res://career.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	await process_frame
	check(hub.find_child("CareerLineupEvidence",true,false)!=null,"Actual dashboard lineup evidence")
	check(hub.find_child("CareerNationalSelection",true,false)!=null,"Actual dashboard national score")
	hub.queue_free()
	await process_frame
	check(Career.begin_competition("national",Profile.current),"Real national fixture entry")
	check(Career.session.country=="Nijerya","Nigeria selection respects creator nationality")
	Career.abandon()
	for i in range(10):
		good=Career.apply_result(good,"starter",event(true),"CM",[2,0])
		bad=Career.apply_result(bad,"bench",event(false),"CM",[0,2])
	good.trust=85
	bad.trust=85
	var good_market:=Career.offers(Profile.current,good)
	var bad_market:=Career.offers(Profile.current,bad)
	check(good_market.any(func(offer):return offer.kind=="transfer" and offer.club=="zirve"),"Strong recent evidence qualifies for upper club")
	check(not bad_market.any(func(offer):return offer.kind=="transfer" and offer.club=="zirve"),"Poor recent evidence blocks elite offer")
	check(good.selection_history.size()==Selection.LIMIT,"Window bounded")
	var a:=Selection.scouting(good,Profile.current,"marmara")
	var b:=Selection.scouting(good,Profile.current,"zirve")
	check(a.need and not b.need and a.target<b.target,"Distinct club positional needs")
	var older:=good.duplicate(true)
	older.league.season=10
	check(Selection.scouting(older,Profile.current,"zirve").target>b.target,"Age changes modeled recruitment threshold")
	var old:=state_for("anadolu")
	old.erase("selection_history")
	old.wallet=12345
	old.training={"pass":3}
	check(Career.save(old,Career.save_path),"Legacy exact save")
	var migrated:=Career.load_saved(Career.save_path)
	check(migrated.selection_history.is_empty() and migrated.wallet==12345 and migrated.training.pass==3,"Legacy migration preserves earned data without fabricated evidence")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.save_path))
	print("CAREER_SELECTION_0153 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
