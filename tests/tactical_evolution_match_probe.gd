extends SceneTree
# Optional paired full-match telemetry; production fixed-step physics and
# manual control path, no synthetic play or events.
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Preferences=preload("res://scripts/control_preferences.gd")
func _initialize()->void: call_deferred("run")
func run()->void:
	Engine.max_fps=0
	Career.session={}
	Profile.current={}
	var old_minutes:=Preferences.get_match_minutes()
	Preferences.set_match_minutes(4)
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	m.formation_evolution_enabled="--baseline" not in OS.get_cmdline_user_args()
	var rival:="COUNTER" if "--counter" in OS.get_cmdline_user_args() else "SHORT_PASS"
	m.tactic_profiles.assign(["PRESS",rival])
	var frames:=0
	var ownership:=[0,0,0]
	var phases:=[{},{}]
	var restarts:Dictionary={}
	var prev_restart:=""
	var previous_phase:=["",""]
	var switches:=[0,0]
	var shape:=[{"defensive_depth":0.0,"defensive_samples":0,"attack_depth":0.0,"attack_samples":0},{"defensive_depth":0.0,"defensive_samples":0,"attack_depth":0.0,"attack_samples":0}]
	while not m.finished and frames<26000:
		await physics_frame
		frames+=1
		if m.restart!="" and m.restart!=prev_restart and is_instance_valid(m.taker):
			restarts[m.restart]=int(restarts.get(m.restart,0))+1
		prev_restart=m.restart
		if m.restart=="Santra" and m.taker==m.user and "PAS" not in m.controls.actions:
			m.controls.axis=Vector2(0,1)
			m.controls.pass_power=0.50
			m.controls.actions.append("PAS")
		if m.restart!="": continue
		if m.carrier==null: ownership[2]+=1
		else: ownership[m.carrier.team]+=1
		if frames%60==0:
			for team in range(2):
				var phase_name:String=m.formation_evolution[team].phase
				phases[team][phase_name]=int(phases[team].get(phase_name,0))+1
				if previous_phase[team]!="" and previous_phase[team]!=phase_name: switches[team]+=1
				previous_phase[team]=phase_name
				if not is_instance_valid(m.carrier): continue
				var attacking:bool=m.carrier.team==team
				var side:float=-1.0 if team==0 else 1.0
				var total:=0.0
				var count:=0
				for p in m.active_roster:
					if p.team!=team or p==m.user or p.is_keeper or p==m.carrier: continue
					total+=p.position.z*side
					count+=1
				if count>0:
					var prefix:="attack" if attacking else "defensive"
					shape[team][prefix+"_depth"]+=total/count
					shape[team][prefix+"_samples"]+=1
		if frames%8!=0: continue
		var gap3:Vector3=m.ball.position-m.user.position
		var gap:=Vector2(gap3.x,gap3.z)
		if m.carrier==m.user:
			m.controls.axis=Vector2(-signf(m.user.position.x)*0.30,-1).normalized()
			m.controls.sprint=m.user.stamina>0.35 and m.clearance(m.user.position,0)>2.8
			if m.cooldown<=0 and m.user.position.z<-28:
				m.controls.shot_power=0.62
				m.controls.actions.append("ŞUT")
			elif m.cooldown<=0 and m.clearance(m.user.position,0)<1.7:
				m.controls.actions.append("PAS")
		else:
			m.controls.axis=gap.normalized() if gap.length()>0.75 else Vector2.ZERO
			m.controls.sprint=gap.length()>7.0 and m.user.stamina>0.38
			if m.carrier!=null and m.carrier.team!=0 and gap.length()<1.0 and m.cooldown<=0 and m.defense_active():
				m.controls.actions.append("MÜDAHALE")
	for row in shape:
		for prefix in ["attack","defensive"]:
			row[prefix+"_depth"]/=maxi(1,row[prefix+"_samples"])
	print("EVOLUTION_MATCH ",JSON.stringify({"seed":m.match_rng.seed,"enabled":m.formation_evolution_enabled,"styles":m.tactic_profiles,"complete":m.finished,"clock":m.clock,"frames":frames,"score":m.score,"shots":m.match_shots,"passes":m.match_passes,"completed":m.match_pass_completed,"saves":m.saves,"restarts":restarts,"owners":ownership,"shape":shape,"phases":phases,"switches":switches}))
	Preferences.set_match_minutes(old_minutes)
	var complete:bool=m.finished
	m.queue_free()
	await process_frame
	quit(0 if complete else 1)
