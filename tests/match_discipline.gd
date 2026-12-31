extends SceneTree
const Discipline=preload("res://scripts/match_discipline.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS DISCIPLINE ",label)
	else:
		failures+=1
		push_error("FAIL DISCIPLINE "+label)
func arrange(m:Node3D)->void:
	for p in m.active_roster:
		p.position=Vector3(-29 if p.jersey_number%2==0 else 29,0.02,25)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.cooldown=0.0
	m.touch_delay=0.0
func real_rear_foul(m:Node3D,holder:CharacterBody3D,offender:CharacterBody3D,depth:float)->void:
	arrange(m)
	holder.position=Vector3(0,0.02,depth)
	holder.facing=Vector3.FORWARD
	holder.velocity=Vector3(0,0,-2)
	offender.position=Vector3(0,0.02,depth+0.55)
	offender.velocity=Vector3(0,0,-6.5)
	m.reset_ball(Vector3(0,0.12,depth-0.65))
	m.carrier=holder
	m._physics_process(1.0/60.0)
func run()->void:
	check(Discipline.classify("reckless_rear",0.55,1.2,2.0,1.5,-0.9,false,false)==Discipline.NONE,"careless low-impact foul not automatic yellow")
	check(Discipline.classify("reckless_rear",0.55,1.2,4.5,4.5,-0.9,false,false)==Discipline.YELLOW,"actual reckless rear impact merits caution")
	check(Discipline.classify("late_slide",0.5,1.2,7.0,6.0,-0.9,false,true)==Discipline.RED,"excessive force late rear slide merits direct red")
	check(Discipline.classify("late_slide",0.5,0.3,7.0,6.0,-0.9,true,true)==Discipline.NONE,"ball-first contact not labelled excessive-force red")
	check(Discipline.resulting_card(Discipline.YELLOW,1)==Discipline.SECOND_YELLOW,"second yellow classified as dismissal")
	check(Discipline.classify("late_slide",0.5,1.2,2.5,6.0,-0.9,false,true)==Discipline.NONE,"inconsistent closing speed cannot invent red")
	check(Discipline.classify("late_slide",0.5,1.2,7.0,6.0,-1.5,false,true)==Discipline.NONE,"invalid rear angle cannot invent red")
	check(Discipline.classify("other",0.5,1.2,7.0,6.0,-0.9,false,true)==Discipline.NONE,"unknown incident cannot invent red")
	check(Discipline.classify("late_slide",NAN,1.2,7.0,6.0,-0.9,false,true)==Discipline.NONE,"nonfinite collision cannot invent red")
	check(Discipline.clean_state({"yellow":{},"direct_red":"false"})=={"yellow":0,"dismissed":false,"direct_red":false},"malformed save fields do not crash or invent dismissal")
	check(Discipline.clean_state({"yellow":2.0,"direct_red":false})=={"yellow":2,"dismissed":true,"direct_red":false},"legacy numeric JSON retains second-yellow dismissal")
	check(Discipline.clean_state({"yellow":1,"direct_red":true})=={"yellow":1,"dismissed":true,"direct_red":true},"real direct dismissal survives restore")
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	var holder:CharacterBody3D=m.players[3]
	var offender:CharacterBody3D=m.players[12]
	var no_cards:Dictionary=m.match_resume_snapshot()
	check(not no_cards.has("discipline") and m.active_roster.size()==22,"old no-card snapshot unchanged and all 22 active")
	real_rear_foul(m,holder,offender,-12)
	check(m.restart=="Serbest vuruş" and offender.discipline_yellows==1 and not offender.discipline_dismissed and m.discipline_yellow_totals[1]==1,"actual first foul books offender and preserves 11v11")
	real_rear_foul(m,holder,offender,-40)
	check(m.restart=="Penaltı" and offender.discipline_yellows==2 and offender.discipline_dismissed and m.discipline_red_totals[1]==1,"actual second reckless foul inside box awards penalty and sends offender off")
	check(m.players.size()==22 and m.active_roster.size()==21 and m.active_team_count(1)==10 and m.players[12]==offender,"stable slot preserved, actual 10v11 active roster")
	check(not offender.visible and offender.collision_layer==0 and offender.collision_mask==0,"dismissed player invisible and physically inactive")
	arrange(m)
	m.reset_ball(Vector3(0,0.12,-10))
	offender.position=m.ball.position
	check(m.nearest(1)!=offender and m.clearance(m.ball.position,0)>5.0,"dismissed athlete cannot press or affect clearance")
	check(not m.receive_eligible(offender) and not m.kick(offender,Vector3.ZERO,12.0,0.12),"dismissed athlete cannot be eligible or release ball")
	check(m.select_pass_receiver(m.players[11],false,Vector3.FORWARD)!=offender,"manual passing selection excludes dismissed teammate")
	m.players[21].position=Vector3(0,0.02,-50)
	m.players[19].position=Vector3(8,0.02,-35)
	offender.position=Vector3(0,0.02,-49)
	check(is_equal_approx(m.offside_line(0),35.0),"second-last defender ignores dismissed athlete")
	var keeper:CharacterBody3D=m.players[21]
	m.apply_match_card(keeper,Discipline.RED)
	var replacement:CharacterBody3D=m.team_keeper(1)
	check(keeper.discipline_dismissed and replacement!=null and replacement!=keeper and replacement.is_keeper and not replacement.discipline_dismissed,"keeper dismissal appoints real active replacement")
	m.stop_play("Aut",1,Vector3(0,0.12,-47))
	check(m.taker==replacement and m.active_team_count(1)==9,"goal kick uses replacement keeper and active 9v11 roster")
	check(m.referee_report().cards_supported and m.referee_report().yellow_cards[1]==2 and m.referee_report().red_cards[1]==2,"actual per-team card totals supported")
	m.stop_play("Korner",0,Vector3(33.4,0,-51.5))
	check(not m.set_piece_runs.attackers.has(offender) and not m.set_piece_runs.defenders.has(offender) and not m.set_piece_runs.defenders.has(keeper),"set-piece runners exclude both dismissed slots")
	m.restart=""
	m.ball.freeze=false
	var old_pos:Vector3=offender.position
	for i in range(20):
		await physics_frame
		m.team_step(1.0/60.0)
	check(offender.position==old_pos and offender.velocity==Vector3.ZERO,"actual active play never moves dismissed slot")
	# Direct red through the real slide resolution path, not a random card.
	arrange(m)
	var victim:CharacterBody3D=m.players[13]
	victim.position=Vector3(0,0.02,0)
	victim.facing=Vector3.BACK
	victim.velocity=Vector3(0,0,0.4)
	m.user.position=Vector3(0,0.02,-0.5)
	m.user.facing=Vector3.BACK
	m.user.velocity=Vector3(0,0,7.2)
	m.reset_ball(Vector3(0,0.12,0.95))
	m.carrier=victim
	check(m.begin_user_tackle(true,Vector3.BACK),"actual user slide initiates tackle animation")
	check(m.resolve_user_tackle(true,Vector3.BACK) and m.user.discipline_direct_red and m.user_dismissed and not m.on_field,"actual excessive-force rear slide issues direct red and disables manual play")
	# Seven is the minimum legal active roster: no invented replacement.
	for p in m.players:
		if p.team==1 and not p.discipline_dismissed and m.active_team_count(1)>=7:
			m.apply_match_card(p,Discipline.RED)
	check(m.match_abandoned_by_discipline and m.finished and m.active_team_count(1)==6,"match stops below seven active players without restoring dismissed athletes")
	m.queue_free()
	await process_frame
	# Isolated real career save/resume; user dismissal can't trigger bench return.
	var original_path:=Career.save_path
	Career.save_path="user://discipline_test_career.json"
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.session={"kind":"trial","club":"marmara","serial":1}
	Profile.current=Profile.defaults()
	var career=load("res://main.tscn").instantiate()
	root.add_child(career)
	await physics_frame
	career.set_physics_process(false)
	career.apply_match_card(career.user,Discipline.YELLOW)
	career.apply_match_card(career.user,Discipline.YELLOW)
	check(career.user_dismissed and not career.on_field and career.user.discipline_dismissed and career.active_team_count(0)==10,"career user second yellow actually removes from play")
	check(int(career.career_stats.get("yellow_cards",0))==2 and int(career.career_stats.get("red_cards",0))==1,"career player card counts recorded")
	career.enter_from_bench()
	check(not career.on_field and not career.active_roster.has(career.user),"dismissed user cannot re-enter as substitute")
	var outgoing_keeper:CharacterBody3D=career.team_keeper(1)
	career.apply_match_card(outgoing_keeper,Discipline.RED)
	var replacement_slot:int=career.players.find(career.team_keeper(1))
	check(replacement_slot!=21 and replacement_slot>=0,"career keeper replacement uses stable nonkeeper slot")
	var snap:Dictionary=career.match_resume_snapshot()
	check(snap.has("discipline") and snap.discipline.user_dismissed and snap.discipline.slots.size()==22,"optional stable-slot discipline state stored")
	Career.session["resume"]=snap
	check(Career.save_resume(),"actual career suspension save accepts discipline state")
	career.queue_free()
	await process_frame
	Career.session={}
	Career.load_resume()
	check(Career.session.has("resume") and Career.session.resume.discipline.user_dismissed,"discipline survives actual disk reload")
	var resumed=load("res://main.tscn").instantiate()
	root.add_child(resumed)
	await physics_frame
	resumed.set_physics_process(false)
	check(resumed.user_dismissed and not resumed.on_field and resumed.user.discipline_yellows==2 and resumed.active_team_count(0)==10,"resumed career dismissal stable, no roaming invisible player")
	check(resumed.players[21].discipline_dismissed and resumed.team_keeper(1)==resumed.players[replacement_slot] and resumed.active_team_count(1)==10,"replacement keeper and dismissed original persist across disk resume")
	var legacy:Dictionary=no_cards.duplicate(true)
	resumed.queue_free()
	await process_frame
	Career.session={"kind":"trial","club":"marmara","serial":2,"resume":legacy}
	var old=load("res://main.tscn").instantiate()
	root.add_child(old)
	await physics_frame
	old.set_physics_process(false)
	check(not old.user_dismissed and old.active_roster.size()==22 and old.discipline_red_totals==[0,0],"old save without discipline safely defaults all active")
	old.queue_free()
	await process_frame
	Career.session={"kind":"bench","club":"marmara","serial":3}
	var bench=load("res://main.tscn").instantiate()
	root.add_child(bench)
	await physics_frame
	bench.set_physics_process(false)
	check(not bench.on_field and is_instance_valid(bench.substitute),"real bench match contains replacement starter")
	bench.apply_match_card(bench.substitute,Discipline.RED)
	bench.enter_from_bench()
	check(not bench.on_field and bench.substitute.discipline_dismissed and bench.active_team_count(0)==10,"sent-off substitute slot cannot be illegally restored by bench user")
	var bench_snap:Dictionary=bench.match_resume_snapshot()
	bench.queue_free()
	await process_frame
	Career.session={"kind":"bench","club":"marmara","serial":3,"resume":bench_snap}
	var bench_resume=load("res://main.tscn").instantiate()
	root.add_child(bench_resume)
	await physics_frame
	bench_resume.set_physics_process(false)
	bench_resume.enter_from_bench()
	check(not bench_resume.on_field and bench_resume.substitute.discipline_dismissed and bench_resume.active_team_count(0)==10,"dismissed starter slot remains unavailable after bench resume")
	bench_resume.queue_free()
	await process_frame
	Career.session={}
	Career.save_path=original_path
	DirAccess.remove_absolute("user://discipline_test_career.json")
	print("MATCH_DISCIPLINE ",checks-failures,"/",checks)
	quit(1 if failures else 0)
