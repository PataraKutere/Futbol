extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Setup=preload("res://scripts/test_match_setup.gd")
const Career=preload("res://scripts/career.gd")
const Role=preload("res://scripts/career_role.gd")
const Office=preload("res://scripts/career_office.gd")
const Analysis=preload("res://scripts/player_match_analysis.gd")
const League=preload("res://scripts/league.gd")
const Selection=preload("res://scripts/career_selection.gd")
const P:="user://extended250_profile.json"
const C:="user://extended250_career.json"
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS EXTENDED_ROLES ",label)
	else: failures+=1; push_error("FAIL EXTENDED_ROLES "+label)
func fixture()->Dictionary:
	var d:=Career.fresh()
	d.stage="professional"
	d.club="anadolu"
	d.trust=72
	d.contract={"club":d.club,"salary":45000,"seasons":2}
	d.league=League.fresh(d.club)
	d.season_journey=Career.SeasonJourney.new_tracker(d.club,1,"CAM")
	d.season_objective=Career.Depth.new_objective(d.club,1)
	Career.normalize_competitions(d)
	return Career.Interview.set_mode(d,"off")
func played(key_passes:int=2)->Dictionary:
	var e:=Career.events()
	e.merge({"seconds":240.0,"position_seconds":240.0,"position_score_sum":216.0,"pass_attempts":8,"pass_completed":7,"key_passes":key_passes,"recoveries":2,"losses":1},true)
	return e
func run()->void:
	Profile.save_path=P
	Career.save_path=C
	for path in [P,C]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var legacy:=Profile.defaults()
	legacy.merge({"first":"Mevki","last":"Test","role":"CM"},true)
	check(Profile.save(legacy,P),"legacy saved profile")
	var old_bytes:=FileAccess.get_file_as_string(P)
	check(Profile.load_saved(P)==Profile.clean(legacy) and FileAccess.get_file_as_string(P)==old_bytes,"legacy profile load read-only")
	check(Profile.ROLES.slice(0,9)==["ST","LW","RW","CM","DM","LB","CB","RB","GK"],"old indices stable")
	check(Profile.role_label("CAM")=="10 numara" and Role.ROLES==Profile.ROLES,"shared 10 numara role")
	for role in Profile.EXTENDED_ROLES:
		var data:=legacy.duplicate(true)
		data.role=role
		check(Profile.save(data,P) and Profile.load_saved(P).role==role,"actual profile roundtrip "+role)
		check(Profile.rating(Setup.rated(role,60))==60,"role weighted generation score "+role)
		var task:=Role.assignment(role)
		check(task.target>0 and task.zone>=60 and Role.assignment(role,"bench").target<=task.target,"role coaching target "+role)
		for formation in Setup.FORMATIONS:
			var original:=Setup.formation(formation)
			var adjusted:=Setup.with_user_role(original,role,formation)
			var slot:=Setup.slot_for(role,formation)
			var same:bool=adjusted.size()==11 and slot>0 and slot<10 and adjusted[10]==original[10]
			for i in 11:
				if i!=slot: same=same and adjusted[i]==original[i] and adjusted[i].distance_to(adjusted[slot])>=3.0
			check(same,"selected role formation only moves requested nonkeeper slot "+role+" "+formation)
		var center:=Vector3(Setup.with_user_role(Setup.formation("4-3-3"),role,"4-3-3")[Setup.slot_for(role,"4-3-3")].x,0,0)
		var ideal_x:float={"CAM":0.0,"SS":2.7,"LCM":-11.0,"RCM":11.0,"LM":-23.0,"RM":23.0,"LWB":-25.0,"RWB":25.0}[role]
		var ideal_z:float={"CAM":-3.0,"SS":-7.0,"LCM":5.0,"RCM":5.0,"LM":0.0,"RM":0.0,"LWB":5.0,"RWB":5.0}[role]
		check(Role.spatial_score(role,Vector3(ideal_x,0,ideal_z),center,Vector3.ZERO,1)>=0.99 and Role.spatial_score(role,Vector3(-ideal_x if absf(ideal_x)>10 else 33.0,0,49),center,Vector3.ZERO,1)<0.3,"role measures actual distinct useful position "+role)
		var overview:=Analysis.fresh()
		for tick in 180: Analysis.sample(overview,Vector3(ideal_x,0,ideal_z),1.0/60.0,role,1.0)
		check(Analysis.clean(overview).get("role","")==role,"match analysis retains new role "+role)
	# Actual production creator's role picker shows the new labels, updates the
	# real player preview/draft and does not touch an existing saved profile.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P))
	Profile.current={}
	var creator=load("res://creator.tscn").instantiate()
	root.add_child(creator)
	await process_frame
	var menu:OptionButton=creator.fields.role
	var selection:=Profile.ROLES.find("CAM")
	check(menu.item_count==Profile.ROLES.size() and menu.get_item_text(selection)=="10 numara","real creator CAM selector")
	menu.select(selection)
	menu.item_selected.emit(selection)
	check(creator.data.role=="CAM" and creator.avatar.identity.role=="CAM" and not FileAccess.file_exists(P),"real draft CAM and preview identity")
	creator.queue_free()
	await process_frame
	# Every role in an actual match scene, with selected formations and no career writes.
	Profile.current=legacy.duplicate(true)
	Career.current={"sentinel":"unchanged"}
	Career.session={}
	var old_profile:=Profile.current.duplicate(true)
	for i in Profile.EXTENDED_ROLES.size():
		var role:String=Profile.EXTENDED_ROLES[i]
		var formation:String=Setup.FORMATIONS[i%Setup.FORMATIONS.size()]
		Setup.arm({"role":role,"own_formation":formation,"ovr":60})
		var game=load("res://main.tscn").instantiate()
		root.add_child(game)
		await physics_frame
		game.set_physics_process(false)
		var slot:=Setup.slot_for(role,formation)
		var anchor:Vector2=Setup.with_user_role(Setup.formation(formation),role,formation)[slot]
		check(game.user==game.players[slot] and game.user.identity.role==role and game.players.size()==22 and not game.user.is_keeper,"real playable role and 22 athletes "+role)
		check(game.user.home.x==anchor.x and game.user.home.z==anchor.y,"real match home anchor "+role)
		game.queue_free()
		await process_frame
	check(Profile.current==old_profile and Career.current=={"sentinel":"unchanged"} and Career.session.is_empty(),"test matches never write progression")
	# Role-specific coach plan resolves only from measured future league events.
	Profile.current=legacy.duplicate(true)
	Profile.current.role="CAM"
	check(Profile.save(Profile.current,P),"CAM career profile")
	var base:=fixture()
	Career.current=base.duplicate(true)
	check(Career.persist(base),"CAM career saved")
	check("creation" in Office.goals_for("CAM") and "creation" not in Office.goals_for("GK"),"role-specific coaching choices")
	check(Career.begin(),"10-number actual league fixture begins")
	var league_game=load("res://main.tscn").instantiate()
	root.add_child(league_game)
	await physics_frame
	league_game.set_physics_process(false)
	check(league_game.career_match and league_game.on_field and league_game.user.identity.role=="CAM" and league_game.user.home.x==0 and league_game.user.home.z==12,"actual career match uses CAM anchor and midfield identity")
	league_game.queue_free()
	await process_frame
	check(Career.abandon(),"test league session safely abandoned")
	Career.session={}
	Career.current=base.duplicate(true)
	check(Career.persist(base),"isolated state restored")
	var hub=load("res://career.tscn").instantiate()
	root.add_child(hub)
	for frame in 12: await process_frame
	check(hub.open_office("coach"),"real CAM coaching dialog")
	var choose:Button=hub.find_child("OfficeChoice_creation",true,false)
	check(is_instance_valid(choose),"real 10-number creativity option")
	if choose: choose.pressed.emit()
	for frame in 12: await process_frame
	check(Career.current.career_office.coach.goal=="creation","actual career chooses 10-number creativity plan")
	hub.queue_free()
	await process_frame
	var plan:=Career.load_saved(C)
	check(plan.career_office.coach.role=="CAM" and plan.career_office.coach.goal=="creation","role-specific plan survives reload")
	var neutral:=plan.duplicate(true)
	neutral.career_office=Office.fresh()
	var result:=Career.apply_result(plan,"starter",played(),"CAM",[1,1])
	var control:=Career.apply_result(neutral,"starter",played(),"CAM",[1,1])
	check(result.career_office.coach.hits==1 and result.trust==control.trust and result.xp==control.xp,"first measured creative success no premature reward")
	result=Career.apply_result(result,"starter",played(),"CAM",[1,1])
	control=Career.apply_result(control,"starter",played(),"CAM",[1,1])
	check(result.career_office.coach.is_empty() and result.trust==mini(100,control.trust+3) and result.xp==control.xp,"two real creative successes award bounded trust only")
	check(result.role_form[-1].role=="CAM" and result.selection_history[-1].role=="CAM" and result.season_journey.entries[-1].role=="CAM","role evidence enters form, selection and season ledger")
	check(Selection.needs_role("bogaz","CAM") and not Selection.needs_role("marmara","CAM"),"modeled club-specific role vacancies")
	check(Career.persist(result) and Career.load_saved(C).role_form[-1].role=="CAM","persisted career retains CAM evidence")
	var loan_base:=base.duplicate(true)
	loan_base.club="zirve"
	loan_base.league=League.fresh("zirve")
	loan_base.contract={"club":"zirve","salary":45000,"seasons":2}
	loan_base.season_journey=Career.SeasonJourney.new_tracker("zirve",1,"CAM")
	for stat in Profile.STATS: Profile.current[stat]=75
	for week in League.WEEKS:
		var e:=played()
		e.goals=1; e.shots=2; e.on_target=2
		loan_base=Career.apply_result(loan_base,"bench",e,"CAM",[2,0])
	var loans:=Career.offers(Profile.current,loan_base).filter(func(offer):return offer.kind=="loan")
	check(not loans.is_empty() and loans.size()<=3 and int(loans[0].depth_relief)>=4,"measured CAM bench form unlocks lower depth loans")
	var no_evidence:=loan_base.duplicate(true)
	no_evidence.selection_history=[]
	check(Career.offers(Profile.current,no_evidence).filter(func(offer):return offer.kind=="loan").is_empty(),"no fabricated CAM loan evidence")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(C))
	print("EXTENDED_ROLES_250 %d/%d"%[checks-failures,checks])
	quit(failures)
