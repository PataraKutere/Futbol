extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
func _initialize()->void:
	call_deferred("run")
func run()->void:
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.session={"kind":"league","club":"marmara","opponent":OS.get_environment("FUTBOL_STYLE_OPPONENT")}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	m.diagnostics_enabled=true
	root.add_child(m)
	var frames:=0
	var defense_samples:=0
	var enemy_mean_depth:=0.0
	var regains:=0
	var last_team:=-1
	while m.clock<90.0 and frames<7600:
		await physics_frame
		frames+=1
		if m.restart=="Santra" and m.taker==m.user and "PAS" not in m.controls.actions:
			m.controls.axis=Vector2(0,1)
			m.controls.actions.append("PAS")
		var c:CharacterBody3D=m.carrier
		if c!=null:
			if last_team==0 and c.team==1: regains+=1
			last_team=c.team
		if c!=null and c.team==0 and frames%12==0:
			defense_samples+=1
			var d:=0.0
			var defenders:=0
			for p in m.active_roster:
				if p.team==1 and not p.is_keeper:
					d+=p.position.z
					defenders+=1
			enemy_mean_depth+=d/maxi(1,defenders)
		if frames%8==0:
			var offset:Vector3=m.ball.position-m.user.position
			var dd:=Vector2(offset.x,offset.z)
			if c==m.user:
				m.controls.axis=Vector2(-signf(m.user.position.x)*0.25,-1)
				if m.cooldown<=0 and m.user.position.z<-28: m.controls.actions.append("ŞUT")
				elif m.cooldown<=0 and m.clearance(m.user.position,0)<1.7: m.controls.actions.append("PAS")
			else:
				m.controls.axis=dd.normalized() if dd.length()>0.75 else Vector2.ZERO
				if m.restart=="" and dd.length()<1.0 and m.cooldown<=0 and m.defense_active(): m.controls.actions.append("MÜDAHALE")
	print("STYLE_REPORT ",JSON.stringify({"clock":m.clock,"style":m.tactic_profiles[1],"passes":m.match_passes,"completed":m.match_pass_completed,"shots":m.match_shots,"score":m.score,"opponent_regains":regains,"opponent_mean_defensive_depth":enemy_mean_depth/maxi(1,defense_samples),"diagnostics":m.diagnostic_counts,"referee_report":m.referee_report()}))
	var complete:bool=m.clock>=90.0
	m.queue_free()
	await process_frame
	quit(0 if complete else 1)
