extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Lab=preload("res://scripts/first_touch_lab.gd")
const Preferences=preload("res://scripts/control_preferences.gd")
const MatchDuration=preload("res://scripts/match_duration.gd")
func _initialize()->void:
	call_deferred("run")
func run()->void:
	Engine.max_fps=0
	Career.session={}
	Profile.current={}
	var previous_minutes:=Preferences.get_match_minutes()
	var selected_minutes:=4
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--match-minutes="):
			var value:=option.trim_prefix("--match-minutes=")
			if value not in ["4","6","8"]:
				push_error("Invalid --match-minutes (use 4, 6, 8)")
				quit(2)
				return
			selected_minutes=int(value)
	if Preferences.set_match_minutes(selected_minutes)!=OK:
		push_error("Cannot save isolated simulation duration")
		quit(2)
		return
	if "--experimental-first-touch" in OS.get_cmdline_user_args(): Lab.arm()
	var m=load("res://main.tscn").instantiate()
	m.diagnostics_enabled=true
	root.add_child(m)
	var frames:=0
	var physics_ms:Array[float]=[]
	var frame_wall_ms:Array[float]=[]
	var previous_tick:=Time.get_ticks_usec()
	var start_tick:=previous_tick
	var frame_limit:=maxi(26000,roundi(float(m.match_duration_seconds)*60.0*1.8))
	var owners:=[0,0,0]
	var events:Dictionary={}
	var last_restart:=""
	var last_saves:=0
	var keeper_saves:=[0,0]
	var user_distance:=0.0
	var user_ticks:=0
	var user_possession_ticks:=0
	var user_last:=Vector3.ZERO
	var user_last_valid:=false
	var loose:Dictionary={"intended_pass":0,"pass_no_intended":0,"after_shot":0,"keeper_clear":0,"other_loose":0}
	var last_release_type:="other_loose"
	var last_shots:=0
	var receiver_distance_sum:=0.0
	var receiver_frames:=0
	var receiver_closing_frames:=0
	var previous_receiver:CharacterBody3D
	var previous_receiver_gap:=0.0
	while not m.finished and frames<frame_limit:
		await physics_frame
		frames+=1
		var now:=Time.get_ticks_usec()
		if frames>120:
			physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
			frame_wall_ms.append(float(now-previous_tick)/1000.0)
		previous_tick=now
		if m.restart!="" and m.restart!=last_restart and is_instance_valid(m.taker):
			if not events.has(m.restart): events[m.restart]=[0,0]
			events[m.restart][m.taker.team]+=1
		last_restart=m.restart
		var shots_total:int=m.match_shots[0]+m.match_shots[1]
		if shots_total>last_shots:
			last_release_type="after_shot"
			last_shots=shots_total
		if m.saves>last_saves:
			last_release_type="keeper_clear"
			keeper_saves[m.last_touch]+=m.saves-last_saves
			last_saves=m.saves
		if m.restart!="":
			user_last_valid=false
			continue
		if m.carrier==null:
			owners[2]+=1
			if m.pass_awaited:
				if is_instance_valid(m.intended_receiver):
					loose.intended_pass+=1
					var receiver:CharacterBody3D=m.intended_receiver
					var gap_to_receiver:float=m.flat(receiver.position-m.ball.position).length()
					receiver_frames+=1
					receiver_distance_sum+=gap_to_receiver
					if receiver==previous_receiver and gap_to_receiver<previous_receiver_gap:
						receiver_closing_frames+=1
					previous_receiver=receiver
					previous_receiver_gap=gap_to_receiver
				else:
					loose.pass_no_intended+=1
					previous_receiver=null
			else:
				loose[last_release_type]+=1
				previous_receiver=null
		else:
			last_release_type="other_loose"
			previous_receiver=null
			owners[m.carrier.team]+=1
			if m.carrier==m.user: user_possession_ticks+=1
		if user_last_valid:
			var traveled:float=m.flat(m.user.position-user_last).length()
			if traveled<1.25: user_distance+=traveled
		user_last=m.user.position
		user_last_valid=true
		user_ticks+=1
		if frames%8!=0: continue
		var offset:Vector3=m.ball.position-m.user.position
		var gap:=Vector2(offset.x,offset.z)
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
	print("REPORT ",JSON.stringify({"complete":m.finished,"match_duration_seconds":m.match_duration_seconds,"clock":m.clock,"frames":frames,"score":m.score,"shots":m.match_shots,"passes":m.match_passes,"completed_passes":m.match_pass_completed,"keeper_saves":keeper_saves,"restart_awarded":events,"possession_frames":owners,"user_distance_m":user_distance,"user_possession_frames":user_possession_ticks,"user_active_frames":user_ticks,"user_stamina":m.user.stamina,"diagnostics":m.diagnostic_counts,"boundary_trace":m.boundary_trace_report(),"loose_breakdown":loose,"receiver_frames":receiver_frames,"receiver_mean_distance":receiver_distance_sum/maxi(1,receiver_frames),"receiver_closing_frames":receiver_closing_frames}))
	physics_ms.sort()
	frame_wall_ms.sort()
	var p95:=clampi(ceili(physics_ms.size()*0.95)-1,0,maxi(0,physics_ms.size()-1))
	print("HEADLESS_BUDGET ",JSON.stringify({"physical_phone":false,"duration_s":m.match_duration_seconds,"frames":frames,"measured_frames":physics_ms.size(),"wall_elapsed_s":float(Time.get_ticks_usec()-start_tick)/1000000.0,"physics_monitor_p95_ms":physics_ms[p95] if not physics_ms.is_empty() else null,"frame_wall_p95_ms":frame_wall_ms[p95] if not frame_wall_ms.is_empty() else null,"physics_monitor_p50_ms":physics_ms[physics_ms.size()/2] if not physics_ms.is_empty() else null,"note":"Fixed 60Hz headless cloud simulation, render/device FPS not measured."}))
	var complete:bool=m.finished
	m.queue_free()
	await process_frame
	Preferences.set_match_minutes(previous_minutes)
	quit(0 if complete else 1)
