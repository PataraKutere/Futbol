extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	Engine.max_fps=0
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	print("REPLAY FUTBOL_MATCH_SEED=",m.match_rng.seed)
	m.match_duration_seconds=360
	for p in m.players: p.stamina_clock_scale=240.0/360.0
	var outer:=0
	var active:=0
	var frames:=0
	var changes:=0
	var max_progress:=[0.0,0.0]
	var zones:=[0,0,0]
	var last:CharacterBody3D
	var restarts:Dictionary={}
	var previous_restart:=""
	var kick_count:=0
	var previous_speed:=0.0
	# Drive the controlled career footballer toward the ball and act when in reach.
	while m.clock<360.0 and frames<30000:
		await physics_frame
		frames+=1
		if m.restart=="":
			active+=1
			if absf(m.ball.position.x)>=30: outer+=1
		var c:CharacterBody3D=m.carrier
		if c!=last and c!=null:
			changes+=1
		last=c
		if m.restart!="" and previous_restart!=m.restart:
			restarts[m.restart]=int(restarts.get(m.restart,0))+1
		previous_restart=m.restart
		if c!=null:
			zones[c.team]+=1
			max_progress[c.team]=maxf(max_progress[c.team],m.ball.position.z*(-1 if c.team==0 else 1))
		else:
			zones[2]+=1
		var speed:float=m.ball.linear_velocity.length()
		if speed>10.0 and speed-previous_speed>5.0:
			kick_count+=1
		previous_speed=speed
		if frames%8==0:
			var offset:Vector3=m.ball.position-m.user.position
			var d:=Vector2(offset.x,offset.z)
			if c==m.user:
				m.controls.axis=Vector2(-signf(m.user.position.x)*0.25,-1)
				if m.cooldown<=0 and m.user.position.z<-28:
					m.controls.actions.append("ŞUT")
				elif m.cooldown<=0 and m.clearance(m.user.position,0)<1.7:
					m.controls.actions.append("PAS")
			else:
				m.controls.axis=d.normalized() if d.length()>0.75 else Vector2.ZERO
				if m.restart=="" and d.length()<1.0 and m.cooldown<=0 and m.defense_active():
					m.controls.actions.append("MÜDAHALE")
	print("EDGE ",outer," / ",active)
	print("MATCH_FLOW frames=",frames," clock=",m.clock," score=",m.score," possession_changes=",changes," max_progress=",max_progress," ownership_frames=",zones," kicks=",kick_count," ai_passes=",m.passes," saves=",m.saves," shots=",m.match_shots," completed_passes=",m.match_pass_completed," restarts=",restarts)
	var controlled:float=float(zones[0]+zones[1])/maxi(1,frames)
	var valid:bool=m.clock>=360.0 and controlled>=0.50 and maxf(max_progress[0],max_progress[1])>34.0 and m.match_shots[0]+m.match_shots[1]>=2 and m.match_pass_completed[0]+m.match_pass_completed[1]>=10
	if not valid:
		push_error("MATCH_FLOW failed possession, progression, receiving or shooting gate")
	m.queue_free()
	await process_frame
	quit(0 if valid else 1)
