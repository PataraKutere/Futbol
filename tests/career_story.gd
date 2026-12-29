extends SceneTree
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func professional() -> Dictionary:
	var state:=Career.fresh()
	state.club="marmara"
	state.stage="professional"
	state.trust=70
	state.league=League.fresh(state.club)
	state.contract={"salary":12500,"seasons":1,"club":state.club}
	Career.normalize_competitions(state)
	return state
func game(stamina:float=0.7) -> Dictionary:
	var e:=Career.events()
	e.seconds=240
	e.pass_attempts=8
	e.pass_completed=7
	e.pressured_passes=3
	e.pressured_completed=2
	e.key_passes=1
	e.stamina_samples=10
	e.stamina_sum=stamina*10.0
	return e
func _initialize() -> void:
	var path:="user://career_story_fixture.json"
	var legacy:=professional()
	legacy.wallet=30000
	legacy.training={"pass":2}
	for key in ["story_pending","story_history","story_tactic","composure","injury_risk","injury_weeks","rested_matches"]:
		legacy.erase(key)
	legacy.save_version=2
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema":1,"career":legacy}))
	file.close()
	var state:=Career.load_saved(path)
	check(state.save_version==3 and state.composure==50 and state.injury_risk==0.0 and state.story_pending.is_empty(),"legacy story defaults")
	check(state.wallet==30000 and state.training.pass==2 and state.contract.salary==12500,"legacy career progress preserved")
	var tired:=game(0.05)
	state=Career.apply_result(state,"starter",tired,"CM",[2,1])
	check(state.story_pending.kind=="injury","actual high exertion triggers minor injury decision")
	check(Career.story_choice(state,"risk").is_empty(),"invalid injury choice rejected")
	var rest:=Career.story_choice(state,"rest")
	check(rest.league.round==state.league.round+1 and rest.matches==state.matches,"rest simulates fixture without player appearance")
	check(rest.xp==state.xp and rest.injury_risk<state.injury_risk and rest.injury_weeks==0,"rest reduces risk without free XP")
	check(rest.rested_matches==1 and not rest.story_history.is_empty(),"rest recorded")
	check(rest.story_pending.is_empty() and Career.story_choice(rest,"rest").is_empty(),"decision cannot repeat")
	var play:=Career.story_choice(state,"play")
	check(play.league.round==state.league.round and play.injury_risk>state.injury_risk,"play maintains actual fixture and raises risk")
	var base:Dictionary={"speed":70,"pass":60,"physical":60,"stamina":70}
	check(Career.effective_profile(base,play).speed==65 and Career.effective_profile(base,rest).speed==70,"real effective attribute consequence")
	var tactical:=professional()
	tactical=Career.apply_result(tactical,"starter",game(),"CM",[1,0])
	tactical=Career.apply_result(tactical,"starter",game(),"CM",[1,0])
	check(tactical.story_pending.kind=="tactics","close competitive match triggers tactical decision")
	var risk:=Career.story_choice(tactical,"risk")
	var safe:=Career.story_choice(tactical,"safe")
	check(risk.story_tactic=="risk" and safe.story_tactic=="safe","valid tactical choices selected")
	check(Career.save(risk,path),"pending tactic saved")
	risk=Career.load_saved(path)
	check(risk.story_tactic=="risk" and not risk.story_history.is_empty(),"tactic and choice history survive reload")
	var success:=Career.apply_result(risk,"starter",game(),"CM",[1,1])
	var safe_result:=Career.apply_result(safe,"starter",game(),"CM",[1,1])
	check(success.story_tactic.is_empty() and success.composure==54 and success.story_history[-1].text.contains("başarıldı"),"risky tactical target resolved from actual match")
	check(success.trust>=safe_result.trust and safe_result.composure==54,"safe target succeeds on accurate actual passing")
	var poor:=game()
	poor.key_passes=0
	poor.pressured_completed=0
	poor.losses=3
	var failure:=Career.apply_result(risk,"starter",poor,"CM",[0,1])
	check(failure.composure==48 and failure.story_history[-1].text.contains("gerçekleşmedi"),"risky target failure has consequences")
	check(Career.effective_profile(base,success).pass>=Career.effective_profile(base,failure).pass,"composure feeds effective pass skill")
	var academy:=Career.fresh()
	academy.club="marmara"
	academy=Career.apply_result(academy,"trial",game(),"CM",[1,0])
	check(academy.stage=="academy" and academy.story_pending.kind=="tactics","actual first trial creates tactical decision")
	var chosen:=Career.story_choice(academy,"safe")
	var second:=Career.apply_result(chosen,"trial",game(),"CM",[1,0])
	check(second.story_tactic.is_empty() and second.composure==54,"second trial resolves actual choice even when offer earned")
	var sore:=Career.fresh()
	sore.club="marmara"
	sore=Career.apply_result(sore,"trial",game(0.05),"CM",[1,0])
	var delayed:=Career.story_choice(sore,"rest")
	check(sore.story_pending.kind=="injury" and delayed.trial_count==sore.trial_count and delayed.xp==sore.xp and delayed.injury_weeks==0,"academy rest postpones selection without fabricating match")
	Career.current=tactical
	Career.save_path=path
	Career.session={}
	check(not Career.begin(),"unresolved story decision blocks next match")
	check(Career.choose_story("safe") and Career.current.story_tactic=="safe","UI action commits persistent choice")
	check(Career.begin() and not Career.choose_story("risk"),"active fixture cannot repeat decision")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("CAREER_STORY: %d/%d checks passed" % [checks-failures,checks])
	quit(1 if failures else 0)
