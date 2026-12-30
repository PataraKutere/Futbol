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
func pro() -> Dictionary:
	var s:=Career.fresh()
	s.stage="professional"
	s.club="marmara"
	s.trust=70
	s.contract={"salary":12500,"seasons":1,"club":"marmara"}
	s.league=League.fresh(s.club)
	Career.normalize_competitions(s)
	return s
func event(seconds:float=240.0) -> Dictionary:
	var e:=Career.events()
	e.seconds=seconds
	e.pass_attempts=5
	e.pass_completed=4
	return e
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var path:="user://microcard_legacy_fixture.json"
	var old:=pro()
	old.erase("press_history")
	old.wallet=12345
	old.training={"pass":3}
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema":1,"career":old}))
	file.close()
	var state:=Career.load_saved(path)
	check(state.press_history.is_empty() and state.wallet==12345 and state.training.pass==3 and state.save_version==3,"schema1 old saves migrate without inventing cards or changing balances")
	var goal:=event(96.0)
	goal.goals=1
	goal.assists=1
	var played:=Career.apply_result(state,"starter",goal,"ST",[2,1])
	var card:Dictionary=played.last.microcard
	var fixture:=League.next_fixture(state.league,state.club)
	var enemy:String=League.opponent(fixture.opponent).name
	check(card.source=="Tribünler" and card.text.contains("1 gol, 1 asist"),"fans respond to actual goal and assist")
	check(card.context.contains("Marmara Yıldızları") and card.context.contains(enemy) and card.context.contains("2-1") and card.context.contains("36 dk sahada"),"actual club, opposition, score and played minutes")
	check(played.press_history.size()==1 and played.wallet>=state.wallet and played.goals==1,"one card per completed result")
	var isolated:=played.duplicate(true)
	isolated.last.erase("microcard")
	isolated.press_history=[]
	var unchanged:=isolated.duplicate(true)
	Career.add_match_microcard(state,isolated,"starter",goal,"ST",[2,1])
	isolated.last.erase("microcard")
	isolated.press_history=[]
	check(isolated==unchanged,"card helper changes no career economics, trust, training or results")
	var poor:=event()
	poor.losses=5
	poor.fouls=2
	var bad:=Career.apply_result(state,"starter",poor,"CM",[0,3])
	check(bad.last.microcard.source.contains("Kaptan") and bad.last.microcard.text.contains("5 top kaybı") and bad.last.microcard.context.contains("0-3"),"captain warning from measured poor play")
	var bench:=Career.apply_result(state,"bench",Career.events(),"ST",[1,0])
	check(bench.last.microcard.source=="Yedek kulübesi" and bench.last.microcard.context.contains("Süre almadın") and bench.matches==0,"unused bench is not a fabricated appearance")
	bench=Career.apply_result(state,"bench",event(32.0),"CM",[0,0])
	check(bench.last.microcard.source=="Yedek kulübesi" and bench.last.microcard.text.contains("4 pas") and bench.last.microcard.context.contains("12 dk sahada"),"substitute reaction uses real minutes and passing")
	var keeper:=event()
	keeper.saves=4
	var defended:=Career.apply_result(state,"starter",keeper,"GK",[0,0])
	check(defended.last.microcard.text.contains("4 kurtarış"),"goalkeeper-specific press")
	var reserve:=Career.apply_result(state,"reserve",event(),"CM",[1,1])
	check(reserve.last.microcard.context.contains("Rezerv maçı") and reserve.last.microcard.opponent=="","unknown reserve opponent not fabricated")
	var cup:=state.duplicate(true)
	cup.league.round=2
	var cup_result:=Career.apply_result(cup,"club_cup",event(),"CM",[1,1])
	check(cup_result.last.microcard.context.contains("Penaltılar (sim.)") and cup_result.last.microcard.context.contains("1-1"),"cup draw safely distinguishes simulated penalties")
	var invalid:=Career.apply_result(state,"club_cup",event(),"CM",[1,0])
	check(invalid.press_history.is_empty(),"unavailable match does not invent card")
	var long_history:Array=[]
	for i in 25:
		long_history.append(card)
	long_history.append({"invalid":true})
	played.press_history=long_history
	check(Career.save(played,path),"card saved")
	var migrated:=Career.load_saved(path)
	check(migrated.press_history.size()==Career.MICROCARD_HISTORY and migrated.last.microcard==card,"history bounded, malformed card removed, latest restored")
	Career.current=migrated
	Career.session={}
	Profile.current=Profile.defaults()
	var screen=load("res://career.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var found:=false
	for label in screen.find_children("*","Label",true,false):
		if label.text.contains("MAÇ SONU") and label.text.contains("Tribünler"):
			found=true
	check(found,"actual career UI renders latest card")
	screen.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("CAREER_MICROCARDS: %d/%d checks passed" % [checks-failures,checks])
	quit(1 if failures else 0)
