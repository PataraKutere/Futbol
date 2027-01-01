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
	var direction_test:bool="--direction-test" in OS.get_cmdline_user_args()
	var manual_pass_sequence:=0
	var direction_log_cursor:=0
	var verified_normal:=0
	var verified_through:=0
	var team_styles:=PackedStringArray()
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--team-styles="):
			team_styles=option.trim_prefix("--team-styles=").split(",")
			if team_styles.size()!=2 or team_styles[0] not in ["BALANCED","PRESS","COUNTER","SHORT_PASS"] or team_styles[1] not in ["BALANCED","PRESS","COUNTER","SHORT_PASS"]:
				push_error("Invalid --team-styles (two tactical profiles)")
				quit(2)
				return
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
	if team_styles.size()==2:
		m.tactic_profiles.assign([team_styles[0],team_styles[1]])
	var frames:=0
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
	var last_offside_flags:=0
	var offside_audit:Dictionary={"shot_flags":0,"pass_intended_flagged":0,"pass_other_flagged":0,"unclassified":0,"observations":[]}
	var receiver_distance_sum:=0.0
	var receiver_frames:=0
	var receiver_closing_frames:=0
	var previous_receiver:CharacterBody3D
	var previous_receiver_gap:=0.0
	while not m.finished and frames<frame_limit:
		await physics_frame
		frames+=1
		if m.restart=="Santra" and m.taker==m.user and "PAS" not in m.controls.actions:
			m.controls.axis=Vector2(0,1)
			m.controls.pass_power=0.5
			m.controls.actions.append("PAS")
		if m.restart!="" and m.restart!=last_restart and is_instance_valid(m.taker):
			if not events.has(m.restart): events[m.restart]=[0,0]
			events[m.restart][m.taker.team]+=1
		last_restart=m.restart
		var shots_total:int=m.match_shots[0]+m.match_shots[1]
		var flag_total:int=m.diagnostic_counts.offside_flagged_kicks[0]+m.diagnostic_counts.offside_flagged_kicks[1]
		if flag_total>last_offside_flags:
			var has_receiver:=is_instance_valid(m.intended_receiver)
			var type: String="shot_flags" if shots_total>last_shots else ("pass_intended_flagged" if has_receiver and m.flagged.has(m.intended_receiver) else ("pass_other_flagged" if m.pass_awaited else "unclassified"))
			offside_audit[type]+=flag_total-last_offside_flags
			if offside_audit.observations.size()<64:
				offside_audit.observations.append({"clock":m.clock,"type":type,"flagged_slots":m.flagged.map(func(p):return m.players.find(p)),"receiver_slot":m.players.find(m.intended_receiver) if has_receiver else -1})
			last_offside_flags=flag_total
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
		if direction_test:
			# Track accepted non-fallback intents, not button presses that may
			# have been rejected during a pending animation or restart.
			if direction_log_cursor>m.pass_intent_log.size(): direction_log_cursor=0
			while direction_log_cursor<m.pass_intent_log.size():
				var intent:Dictionary=m.pass_intent_log[direction_log_cursor]
				direction_log_cursor+=1
				if not intent.user or intent.override_reason=="fallback_nearest": continue
				if intent.action=="PAS": verified_normal+=1
				elif intent.action=="ARA PAS": verified_through+=1
		var offset:Vector3=m.ball.position-m.user.position
		var gap:=Vector2(offset.x,offset.z)
		if m.carrier==m.user:
			m.controls.axis=Vector2(-signf(m.user.position.x)*0.30,-1).normalized()
			m.controls.sprint=m.user.stamina>0.35 and m.clearance(m.user.position,0)>2.8
			if m.cooldown<=0 and m.user.position.z<-28 and (not direction_test or (verified_normal>0 and verified_through>0)):
				m.controls.shot_power=0.62
				m.controls.actions.append("ŞUT")
			elif m.cooldown<=0 and (m.clearance(m.user.position,0)<1.7 or (direction_test and (m.held_time>1.05 or verified_normal==0 or verified_through==0))) and (not direction_test or m.pending_kick.is_empty()):
				if direction_test:
					# Scripted one-athlete policy picks a visible teammate and
					# points the actual joystick there. No forced score or contact.
					var mate:CharacterBody3D=null
					var cost:=INF
					for candidate in m.players:
						if candidate==m.user or candidate.team!=m.user.team or candidate.is_keeper: continue
						var mate_offset:Vector3=m.flat(candidate.position-m.ball.position)
						if mate_offset.length()<4.0 or mate_offset.length()>30.0: continue
						var rank:float=absf(mate_offset.length()-13.0)+maxf(0.0,2.0-m.clearance(candidate.position,0))*3.0
						if rank<cost:
							cost=rank
							mate=candidate
					if is_instance_valid(mate):
						var heading:Vector3=m.flat(mate.position-m.ball.position).normalized()
						m.controls.axis=Vector2(heading.dot(m.controls.camera_pitch_axis(Vector2.RIGHT)),heading.dot(m.controls.camera_pitch_axis(Vector2.DOWN)))
					var action: String="PAS" if manual_pass_sequence%2==0 else "ARA PAS"
					if verified_normal==0: action="PAS"
					elif verified_through==0: action="ARA PAS"
					manual_pass_sequence+=1
					m.controls.kick_input_axis=m.controls.movement()
					m.controls.capture_kick_axis()
					m.controls.actions.append(action)
				else:
					m.controls.actions.append("PAS")
		else:
			# Play the test athlete through the real camera and controls.
			# Chase a physical meeting point on an incoming pass rather
			# than sprint after its stale position. In team possession,
			# maintain a usable supporting angle and request when open.
			var move_world:=Vector3(gap.x,0.0,gap.y)
			if direction_test:
				if m.carrier==null and m.intended_receiver==m.user and m.receive_window>0:
					move_world=m.flat(m.intended_receive_target(m.user)-m.user.position)
				elif is_instance_valid(m.carrier) and m.carrier.team==m.user.team:
					var side:float=-1.0 if m.user.team==0 else 1.0
					var flank:float=1.0 if m.user.position.x>=m.carrier.position.x else -1.0
					var support:Vector3=m.flat(m.carrier.position)+Vector3(flank*7.0,0.0,side*4.0)
					support.z=side*minf(support.z*side,maxf(m.ball.position.z*side,m.offside_line(m.user.team))-0.8)
					support.x=clampf(support.x,-30.0,30.0)
					move_world=support-m.flat(m.user.position)
					if gap.length()>4.0 and gap.length()<16.0 and m.clearance(m.user.position,m.user.team)>2.2 and m.request<=0.0 and not m.likely_offside(m.user,m.user.team):
						m.controls.actions.append("İSTE")
				var heading:=move_world.normalized() if move_world.length()>0.75 else Vector3.ZERO
				m.controls.axis=Vector2(heading.dot(m.controls.camera_pitch_axis(Vector2.RIGHT)),heading.dot(m.controls.camera_pitch_axis(Vector2.DOWN)))
				m.controls.sprint=move_world.length()>7.0 and m.user.stamina>0.38
			else:
				m.controls.axis=gap.normalized() if gap.length()>0.75 else Vector2.ZERO
				m.controls.sprint=gap.length()>7.0 and m.user.stamina>0.38
			if m.carrier!=null and m.carrier.team!=0 and gap.length()<1.0 and m.cooldown<=0 and m.defense_active():
				m.controls.actions.append("MÜDAHALE")
	print("REPORT ",JSON.stringify({"complete":m.finished,"match_duration_seconds":m.match_duration_seconds,"clock":m.clock,"frames":frames,"score":m.score,"shots":m.match_shots,"passes":m.match_passes,"completed_passes":m.match_pass_completed,"keeper_saves":keeper_saves,"restart_awarded":events,"possession_frames":owners,"user_distance_m":user_distance,"user_possession_frames":user_possession_ticks,"user_active_frames":user_ticks,"user_stamina":m.user.stamina,"diagnostics":m.diagnostic_counts,"boundary_trace":m.boundary_trace_report(),"referee_report":m.referee_report(),"tactic_profiles":m.tactic_profiles.duplicate(),"loose_breakdown":loose,"receiver_frames":receiver_frames,"receiver_mean_distance":receiver_distance_sum/maxi(1,receiver_frames),"receiver_closing_frames":receiver_closing_frames,"offside_audit":offside_audit}))
	var complete:bool=m.finished
	if direction_test:
		var normal:=0
		var through:=0
		var kickoff:=0
		var invalid:=0
		for row in m.pass_intent_log:
			if not row.user or row.override_reason=="fallback_nearest": continue
			if row.action=="PAS": normal+=1
			elif row.action=="ARA PAS": through+=1
			elif row.action=="SANTRA": kickoff+=1
			if row.angle_deg>(10.1 if row.action=="SANTRA" else 32.1): invalid+=1
		print("DIRECTION_MATCH_GATE ",JSON.stringify({"normal":normal,"through":through,"kickoff":kickoff,"invalid":invalid}))
		complete=complete and invalid==0 and normal>0 and through>0
	m.queue_free()
	await process_frame
	Preferences.set_match_minutes(previous_minutes)
	quit(0 if complete else 1)
