extends SceneTree

const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _initialize() -> void:
	var path:="user://career_quality_legacy.json"
	var original:=Career.fresh()
	original.stage="professional"
	original.club="marmara"
	original.contract={"salary":12500,"seasons":1,"club":"marmara"}
	original.league=League.fresh(original.club)
	original.trust=70
	original.wallet=32100
	original.training={"speed":3}
	original.matches=2
	original.starts=1
	original.goals=1
	Career.normalize_competitions(original)
	for key in ["save_version","growth_window","coach_feedback","milestones"]:
		original.erase(key)
	var legacy:=FileAccess.open(path,FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"schema":1,"career":original}))
	legacy.close()
	var state:=Career.load_saved(path)
	check(state.save_version==Career.SAVE_VERSION and state.growth_window.is_empty(),"schema-1 migration initializes growth")
	check(state.wallet==32100 and state.training.speed==3 and state.contract.salary==12500 and state.matches==2 and state.goals==1,"legacy career balances, stats, training and contract survive")
	check(state.milestones.size()>=3,"existing achievements reconstructed")
	var idle:=Career.events()
	state=Career.apply_result(state,"starter",idle,"CM",[0,0])
	check(state.growth_window.is_empty(),"idle match is ineligible for growth")
	check(not state.coach_feedback.is_empty(),"coach provides engagement feedback")
	var low:=Career.events()
	low.seconds=240
	low.shots=1
	low.goals=1
	low.pass_attempts=2
	low.pass_completed=1
	low.xg=0.05
	var high:=Career.events()
	high.seconds=240
	high.pass_attempts=10
	high.pass_completed=9
	high.pressured_passes=5
	high.pressured_completed=4
	high.key_passes=2
	high.stamina_samples=4
	high.stamina_sum=2.8
	check(Career.development_sample(high,"CM").pass>Career.development_sample(low,"CM").pass,"quality pass and pressure matter")
	var pressured_failure:=high.duplicate(true)
	pressured_failure.pressured_completed=0
	check(Career.development_sample(high,"CM").pass>Career.development_sample(pressured_failure,"CM").pass,"successful pressured passing matters")
	var fatigued:=high.duplicate(true)
	fatigued.stamina_sum=0.8
	check(Career.development_sample(fatigued,"CM").stamina<Career.development_sample(high,"CM").stamina,"fatigue changes development")
	state=Career.apply_result(state,"starter",low,"CM",[1,0])
	check(int(state.training.get("shot",0))==0 and state.growth_window.size()==1,"lucky isolated goal not an automatic stat increase")
	state=Career.apply_result(state,"starter",high,"CM",[1,0])
	check(int(state.training.get("pass",0))==0 and state.growth_window.size()==2,"two matches do not grant stat growth")
	check(Career.save(state,path),"versioned save")
	state=Career.load_saved(path)
	check(state.growth_window.size()==2 and state.coach_feedback.contains("Tehlikeli"),"coach and growth window persist")
	state=Career.apply_result(state,"starter",high,"CM",[1,0])
	# Three sustained high-quality games are the strongest form case; first sample was weak.
	check(state.growth_window.is_empty(),"three games evaluate and close the window")
	for i in range(3):
		state=Career.apply_result(state,"starter",high,"CM",[1,0])
	check(int(state.training.get("pass",0))>=1,"repeated high-quality passing grows attribute")
	var ids:Dictionary={}
	for milestone in state.milestones:
		ids[milestone.id]=true
	check(ids.size()==state.milestones.size(),"milestones are idempotent")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("CAREER_QUALITY: %d/%d checks passed" % [checks-failures,checks])
	quit(1 if failures else 0)
