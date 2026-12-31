extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Football=preload("res://scripts/football.gd")
const Analysis=preload("res://scripts/player_match_analysis.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
var m

func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PLAYER_ANALYSIS ",label)
	else:
		failures+=1
		push_error("FAIL PLAYER_ANALYSIS "+label)

func arrange(origin:Vector3,receiver_target:Vector3,cut:bool=false)->CharacterBody3D:
	for i in range(m.players.size()):
		var p=m.players[i]
		p.position=Vector3(-24 if i%2==0 else 24,0.02,40.0 if p.team==0 else -45.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.identity.pass=60
	m.restart=""
	m.finished=false
	m.user.position=origin+Vector3(0,0,0.6)
	m.user.facing=Vector3.FORWARD
	m.user.velocity=Vector3.ZERO
	var receiver:CharacterBody3D=m.players[1]
	receiver.position=receiver_target
	receiver.facing=Vector3.FORWARD
	receiver.stamina=1.0
	if cut:
		m.players[12].position=origin.lerp(receiver_target,0.46)
	m.reset_ball(Vector3(origin.x,0.12,origin.z))
	m.ball.freeze=false
	m.cooldown=0
	m.touch_delay=0
	m.claim_lock=0
	m.carrier=m.user
	m.flagged.clear()
	m.held_time=0.9
	return receiver

func wait_control(cut:bool=false)->CharacterBody3D:
	for i in range(180):
		await physics_frame
		var previous:CharacterBody3D=m.carrier
		m.update_carrier(DT)
		m.record_control(previous)
		m.clock+=DT
		m.analysis_active_tick(DT)
		if m.carrier!=null: return m.carrier
		if cut:
			var defender:CharacterBody3D=m.players[12]
			defender.drive((m.receive_target(defender)-defender.position).normalized(),true,DT)
	return null

func run()->void:
	Career.save_path="user://analysis_0153_career.json"
	Profile.save_path="user://analysis_0153_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Analiz"
	Profile.current.last="Test"
	Profile.current.role="CM"
	check(Profile.save(Profile.current,Profile.save_path),"isolated real profile saved")
	var original:=Career.fresh()
	original.stage="professional"
	original.club="anadolu"
	original.contract={"salary":45000,"seasons":1,"club":original.club}
	original.league=League.fresh(original.club)
	original.trust=80
	original.wallet=123456
	original.training={"pass":2}
	original.last={"rating":6.2,"score":[0,0],"kind":"starter","stats":Career.events()}
	check(Career.save(original,Career.save_path),"legacy save fixture created")
	Career.current=Career.load_saved(Career.save_path)
	check(not Career.current.last.stats.has("match_analysis") and Career.current.wallet==123456,"legacy last match never gains fabricated data")
	check(Career.begin(),"actual league match begins")
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	check(m.career_match and m.on_field and m.user.identity.role=="CM","live controlled career athlete")
	m.player_match_analysis=Analysis.fresh()
	var p:CharacterBody3D=m.user
	var expected:=Analysis.fresh()
	# Actual physics movement through the production tick and joystick, not
	# a generated heatmap. Compare observed pre-tick body cells exactly.
	arrange(Vector3(0,0.02,0),Vector3(0,0.02,-14))
	m.carrier=null
	m.ball.position=Vector3(0,0.12,-20)
	p.position=Vector3(-7,0.02,5)
	m.controls.axis=Vector2.RIGHT
	var start:Vector3=p.position
	for i in range(120):
		if m.restart=="": Analysis.sample(expected,p.position,DT,"CM",0.0)
		m._physics_process(DT)
		await physics_frame
	check(p.position.distance_to(start)>1.0 and Analysis.heat_total(m.player_match_analysis)>1.0,"actual joystick physics moves athlete and records occupancy")
	var same:=true
	for i in range(expected.heat.size()):
		if absf(float(expected.heat[i])-float(m.player_match_analysis.heat[i]))>0.001: same=false
	check(same,"all recorded cell times equal direct actual physics positions")
	var old_time:float=m.player_match_analysis.position_seconds
	m.on_field=false
	for i in range(60): m.analysis_active_tick(DT)
	check(m.player_match_analysis.position_seconds==old_time,"bench/dismissed elapsed time excluded")
	m.on_field=true
	m.controls.clear_input()
	# Genuine pass reaches another team's member physically.
	var receiver:=arrange(Vector3(0,0.02,0),Vector3(0,0.02,-10))
	await physics_frame
	var origin:Vector3=m.ball.position
	var target:Vector3=receiver.position
	var denied:int=m.player_match_analysis.pass_attempts
	m.cooldown=1.0
	check(not m.kick(p,target,15,0.12,0,"pass",receiver,false,true) and m.player_match_analysis.pass_attempts==denied,"rejected kick never generates a map event")
	m.cooldown=0.0
	check(m.kick(p,target,m.ground_pass_speed(10),0.12,0,"pass",receiver,false,true),"actual ground pass released")
	check(m.player_match_analysis.passes.back().origin==Analysis.point(origin) and m.player_match_analysis.passes.back().aim==Analysis.point(target),"real origin and commanded target stored separately")
	var winner:=await wait_control()
	check(winner==receiver,"physical teammate boot controls pass")
	var row:Dictionary=m.player_match_analysis.passes.back()
	check(row.result=="complete" and row.end==Analysis.point(m.ball.position) and m.player_match_analysis.pass_completed==1,"solid endpoint derives from actual completed contact")
	# An in-flight pass persists in a real resume sidecar; after loading,
	# the existing physics and actual interception close that same row.
	receiver=arrange(Vector3(0,0.02,0),Vector3(0,0.02,-15),true)
	await physics_frame
	check(m.kick(p,receiver.position,m.ground_pass_speed(15),0.12,0,"pass",receiver,false,true),"second pass in flight")
	for i in range(4): await physics_frame
	var snapshot:Dictionary=m.match_resume_snapshot()
	check(Vector3(snapshot.velocity).length()>5.0,"resume snapshot captures real moving ball")
	check(snapshot.stats.match_analysis.pending=="pass" and snapshot.stats.match_analysis.passes.size()==2 and snapshot.stats.match_analysis.passes.back().result=="pending","resume snapshot includes bounded pending real action")
	Career.session.resume=snapshot
	check(Career.save_resume(),"actual resume sidecar saved")
	var elapsed:float=m.player_match_analysis.position_seconds
	m.free()
	await process_frame
	Career.session={}
	Career.load_resume()
	check(Career.session.has("resume"),"real sidecar reloaded")
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	p=m.user
	check(m.player_match_analysis.pending=="pass" and absf(m.player_match_analysis.position_seconds-elapsed)<0.1,"resume preserves actual occupancy and unresolved pass")
	var interceptor:=await wait_control(true)
	check(interceptor!=null and interceptor.team==1,"real defender intercepts resumed rigid-body pass")
	row=m.player_match_analysis.passes.back()
	check(row.result=="intercepted" and row.end==Analysis.point(m.ball.position) and m.player_match_analysis.pass_attempts==2,"actual intercepted endpoint retained without duplicate attempt")
	# A real goal-line crossing from a user shot; no generated xG, point,
	# scoreboard or outcome is injected by the analysis fixture.
	arrange(Vector3(0,0.02,-44),Vector3(20,0.02,20))
	await physics_frame
	check(m.kick(p,Vector3(0,0,-53),22,0,0,"shot"),"actual shot impulse")
	var crossed:=false
	for i in range(90):
		await physics_frame
		if m.ball.position.z< -52.5-Football.RADIUS:
			m._physics_process(DT)
			crossed=true
			break
		m.clock+=DT
		m.analysis_active_tick(DT)
	check(crossed and m.score[0]==1 and m.restart=="Santra","physical goal awarded by authoritative boundary")
	var shot:Dictionary=m.player_match_analysis.shots.back()
	check(shot.result=="goal" and float(shot.end[1])< -52.5 and shot.aim==[0.0,-53.0] and m.player_match_analysis.goals==1,"goal actual crossing point distinct from requested target")
	m.finish_at_fulltime()
	check(m.finished and m.result_saved and m.analysis_report_available(),"actual final whistle saves measured report")
	var open_pos:Vector2=m.controls.match_analysis_button_rect().get_center()
	m.controls.touch(75,open_pos,true)
	m.controls.touch(75,open_pos,false)
	check(is_instance_valid(m.controls.match_analysis_overlay) and not m.controls.down_touch_ids.has(75),"actual match-end touch button opens overlay and releases gesture")
	var overlay:Control=m.controls.match_analysis_overlay
	await process_frame
	check(overlay.name=="MatchAnalysisView" and overlay.pitch.data.passes.size()==2,"shared UI uses real saved map rows")
	overlay.set_mode("pass")
	overlay.step(1)
	check(overlay.detail.text.contains("Başlangıç") and overlay.detail.text.contains("Hedef") and overlay.detail.text.contains("Sonuç"),"pass map exposes real origin, intended target and observed end")
	overlay.set_mode("shot")
	overlay.step(1)
	check(overlay.detail.text.contains("Gol"),"shot map displays actual goal result")
	check(m.controls.close_match_analysis() and m.controls.actions.is_empty(),"close overlay returns to match end without input leak")
	var disk:=Career.load_saved(Career.save_path)
	check(disk.wallet==123456 and disk.training.pass==2 and disk.last.stats.match_analysis.shot_attempts==1,"career save/reload preserves legacy fields and measured analysis")
	var sha:=FileAccess.get_sha256(Career.save_path)
	m.free()
	await process_frame
	Career.current=disk
	var screen=load("res://career.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	await process_frame
	var review:=screen.find_child("LastMatchAnalysisButton",true,false) as Button
	check(review!=null,"actual career last-match analysis button visible")
	if review!=null: review.pressed.emit()
	await process_frame
	check(is_instance_valid(screen.last_match_analysis_overlay) and screen.last_match_analysis_overlay.report.data.goals==1,"career review reopens saved real data")
	check(FileAccess.get_sha256(Career.save_path)==sha,"viewing career report never mutates save")
	if is_instance_valid(screen.last_match_analysis_overlay):screen.last_match_analysis_overlay.close()
	screen.queue_free()
	await process_frame
	# Bound optional storage and reject malformed older fields without
	# inventing evidence; these rows are deliberate unit-only fixtures.
	var bounded:=Analysis.fresh()
	for i in range(100):
		Analysis.begin(bounded,"pass",Vector3.ZERO,Vector3.FORWARD,i)
		Analysis.finish(bounded,"complete",Vector3.FORWARD)
	var cleaned:=Analysis.clean(bounded)
	check(cleaned.passes.size()==Analysis.PASS_LIMIT and cleaned.pass_attempts==100 and cleaned.pass_completed==100,"bounded retained samples; honest total attempts/completions")
	var bad:=Analysis.fresh()
	bad.heat[0]=-10.0
	check(Analysis.clean(bad).is_empty(),"malformed heatmap rejected; no invented zero coordinate")
	print("PLAYER_MATCH_ANALYSIS_0153 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
