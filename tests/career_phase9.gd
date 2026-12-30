extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func _initialize()->void:
	run.call_deferred()
func run()->void:
	Career.save_path="user://phase9_career.json"
	Profile.save_path="user://phase9_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Test"
	Profile.current.last="Oyuncu"
	for key in Profile.STATS:
		Profile.current[key]=75
	check(Profile.save(Profile.current,Profile.save_path),"profile saved")
	var old:=Career.fresh()
	old.stage="professional"
	old.club="anadolu"
	old.contract={"salary":45000,"seasons":1,"club":old.club}
	old.league=League.fresh(old.club)
	for i in range(14):
		old.league=League.advance(old.league,old.club,[2,1])
	old.wallet=34000
	old.xp=25
	old.trust=80
	old.matches=14
	old.goals=4
	old.season_form={"matches":14,"rating_sum":112.0}
	old.weekly_training_last={"week_key":"season:1:week:0","hits":5,"attempts":6,"xp":25}
	check(Career.save(old,Career.save_path),"legacy weekly fixture saved")
	Career.current=Career.load_saved(Career.save_path)
	var offer:Dictionary={}
	for candidate in Career.offers(Profile.current,Career.current):
		if candidate.kind=="transfer":
			offer=candidate
			break
	check(not offer.is_empty(),"actual transfer offer qualified")
	if offer.is_empty():
		quit(1)
		return
	var sha:=FileAccess.get_sha256(Career.save_path)
	change_scene_to_file("res://career.tscn")
	for i in range(10):
		await process_frame
	var review:=current_scene.find_child("ContractReview_"+str(offer.id).replace(":","_"),true,false) as Button
	check(review!=null,"market review control visible")
	if review==null:
		quit(1)
		return
	review.pressed.emit()
	await process_frame
	var dialog:=current_scene.find_child("MarketDecisionDialog",true,false) as ConfirmationDialog
	check(dialog!=null and dialog.visible and dialog.dialog_text.contains(str(offer.salary)) and dialog.dialog_text.contains("İmza primi"),"real offer terms shown")
	check(FileAccess.get_sha256(Career.save_path)==sha,"review makes no save alteration")
	if dialog==null:
		quit(1)
		return
	dialog.canceled.emit()
	await process_frame
	check(FileAccess.get_sha256(Career.save_path)==sha,"cancel preserves career")
	review.pressed.emit()
	await process_frame
	dialog=current_scene.find_child("MarketDecisionDialog",true,false) as ConfirmationDialog
	check(dialog!=null,"review opens again")
	dialog.confirmed.emit()
	await process_frame
	check(Career.current.club==offer.club and Career.current.league.season==2,"confirmation transfers and starts new season")
	check(Career.current.wallet==34000+offer.bonus and Career.current.goals==4 and Career.current.xp==25,"bonus correct, previous stats and XP preserved")
	var reloaded:=Career.load_saved(Career.save_path)
	check(reloaded.club==offer.club and reloaded.weekly_training_last.hits==5,"transfer and old weekly record persisted")
	print("CAREER_PHASE9: %d/%d checks passed" % [checks-failures,checks])
	quit(1 if failures else 0)
