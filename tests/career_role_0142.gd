extends SceneTree
const Career=preload("res://scripts/career.gd")
const RoleForm=preload("res://scripts/career_role.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	Career.save_path="user://career_role_0142.json"
	Profile.save_path="user://career_role_0142_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Konum"
	Profile.current.last="Test"
	Profile.current.role="CM"
	for k in Profile.STATS: Profile.current[k]=75
	check(Profile.save(Profile.current,Profile.save_path),"profile save")
	var original:=Career.fresh()
	original.stage="professional"
	original.club="anadolu"
	original.contract={"salary":45000,"seasons":1,"club":original.club}
	original.league=League.fresh(original.club)
	original.trust=70
	original.wallet=12345
	original.training={"pass":2}
	original.erase("role_form")
	original.erase("season_role_form")
	var f:=FileAccess.open(Career.save_path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema":1,"career":original}))
	f.close()
	Career.current=Career.load_saved(Career.save_path)
	check(Career.current.role_form.is_empty() and Career.current.season_role_form.is_empty() and Career.current.wallet==12345 and Career.current.training.pass==2,"legacy role evidence not fabricated; old progression preserved")
	check(Career.selection(Career.current)=="starter","legacy trust starter")
	var task_titles:Dictionary={}
	for role in Profile.ROLES:
		var task:=RoleForm.assignment(role)
		task_titles[task.title]=true
		check(task.target>0 and task.zone>=60 and RoleForm.assignment(role,"bench").target<=task.target,"role and bench task "+role)
	check(task_titles.size()==Profile.ROLES.size(),"all current roles get distinct coach instructions")
	check(Career.begin(),"actual league match begins")
	var match_scene=load("res://main.tscn").instantiate()
	root.add_child(match_scene)
	await physics_frame
	match_scene.set_physics_process(false)
	check(match_scene.career_match and match_scene.on_field and match_scene.user.identity.role=="CM","actual career match and chosen role")
	match_scene.match_duration_seconds=240
	match_scene.carrier=null
	match_scene.ball.position=Vector3(0,0.12,0)
	match_scene.user.position=Vector3(-7,0.02,10)
	var e:Dictionary=match_scene.career_stats
	for i in range(1800):
		match_scene.record_career_active_tick(1.0/60.0)
	var correct:int=RoleForm.position_rating(e)
	check(correct>=95 and float(e.position_seconds)>=29.0,"actual active ticks measure correct midfield position")
	match_scene.user.position=Vector3(33,0.02,-49)
	for i in range(1800):
		match_scene.record_career_active_tick(1.0/60.0)
	var poor:int=RoleForm.position_rating(e)
	check(poor<correct-30 and poor>=40,"actual misplaced athlete loses positional rating")
	var before:float=e.position_seconds
	match_scene.on_field=false
	for i in range(60):
		match_scene.record_career_active_tick(1.0/60.0)
	check(is_equal_approx(before,float(e.position_seconds)),"bench/dismissed player has no active positional evidence")
	match_scene.on_field=true
	# Genuine spatial evidence but no fabricated pass/shot events: this cannot
	# finish the task despite being positioned correctly for some of the match.
	var score:Dictionary=RoleForm.evaluation(e,"CM","starter",Career.rating(e,"CM",0))
	check(score.measured and not score.passed and score.actual==0,"idle player cannot complete coach assignment")
	check(Career.finish(e,"CM",[0,0]),"actual career result persists measured evidence")
	var saved:=Career.load_saved(Career.save_path)
	check(saved.role_form.size()==1 and saved.season_role_form.matches==1 and saved.last.role_objective.position==poor and saved.wallet==12345,"measured evidence and legacy wallet persist")
	match_scene.queue_free()
	await process_frame
	Career.current=saved
	var hub=load("res://career.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	await process_frame
	var goal_label:=hub.find_child("CareerRoleTask",true,false) as Label
	var result_label:=hub.find_child("CareerPositionResult",true,false) as Label
	check(goal_label!=null and goal_label.text.contains("Pas bağlantısını") and result_label!=null and result_label.text.contains(str(poor)),"actual career screen shows assignment and observed position result")
	hub.queue_free()
	await process_frame
	# Fixed result fixtures exercise competitive decisions; no live-game stats
	# are invented or saved. Same trust, same role, distinct real-evidence input.
	var strong:=saved.duplicate(true)
	var weak:=saved.duplicate(true)
	strong.role_form=[]
	weak.role_form=[]
	strong.trust=72
	weak.trust=72
	var good:=Career.events()
	good.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":220.0,"pass_attempts":8,"pass_completed":8,"key_passes":2},true)
	var bad:=Career.events()
	bad.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":35.0,"pass_attempts":8,"pass_completed":2,"losses":4},true)
	for i in range(5):
		RoleForm.append_result(strong,RoleForm.evaluation(good,"CM","starter",Career.rating(good,"CM",1)),true)
		RoleForm.append_result(weak,RoleForm.evaluation(bad,"CM","starter",Career.rating(bad,"CM",0)),true)
		Career.Selection.record(strong,"starter","CM",good,Career.rating(good,"CM",1),RoleForm.evaluation(good,"CM","starter",Career.rating(good,"CM",1)))
		Career.Selection.record(weak,"starter","CM",bad,Career.rating(bad,"CM",0),RoleForm.evaluation(bad,"CM","starter",Career.rating(bad,"CM",0)))
	check(Career.selection(strong)=="starter" and Career.selection(weak)=="bench","same trust: measured form changes actual starting XI selection")
	check(RoleForm.competition(strong).samples==5 and RoleForm.competition(strong).uses_form,"rolling evidence bounded")
	for i in range(14):
		if not strong.league.finished: strong.league=League.advance(strong.league,strong.club,[2,1])
		if not weak.league.finished: weak.league=League.advance(weak.league,weak.club,[2,1])
	for state in [strong,weak]:
		state.trust=88
		state.season_form={"matches":14,"rating_sum":112.0}
	var strong_z:=false
	var weak_z:=false
	for offer in Career.offers(Profile.current,strong):
		if offer.club=="zirve": strong_z=true
	for offer in Career.offers(Profile.current,weak):
		if offer.club=="zirve": weak_z=true
	check(strong_z and not weak_z,"season role evidence independently influences higher-club transfer offers")
	check(RoleForm.scouting(strong).points>RoleForm.scouting(weak).points,"scouting uses accumulated actual-input fixture evidence")
	print("CAREER_ROLE_0142: %d/%d checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
