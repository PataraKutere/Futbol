extends "res://scripts/match.gd"
const Link=preload("res://scripts/lan_link.gd")
var link
var local_team:=0
var selected:Array=[null,null]
var current_input:Array[Dictionary]=[{},{}]
var pending_inputs:Array=[[],[]]
var last_remote_input:=0
var send_tick:=0
var net_sequence:=0
var snapshot_seq:=0
var received_seq:=-1
var last_snapshot:Dictionary={}
var remote_target:Array=[]
var restart_key:=""
var restart_command:Dictionary={}
var leaving:=false
var rematch_transition:=false
var rematch_button:Button
var remote_ack:=-1
var previous_snapshot:Dictionary={}
var replica_elapsed:=0.0
var net_note:Label
var tracked_slide:Array=[null,null]

func _ready()->void:
	lan_mode=true
	link=Link.current if link==null else link
	if link==null:
		leave_match.call_deferred()
		return
	local_team=0 if link.host else 1
	lan_duration_seconds=int(link.duration)
	lan_team_ids.assign(link.teams)
	super._ready()
	selected=[players[0],players[11]]
	lan_remote_player=selected[1]
	choose_local_marker()
	if not link.host:
		ball.freeze=true
		for athlete in players:
			athlete.collision_layer=0; athlete.collision_mask=0
		referee.collision_layer=0; referee.collision_mask=0
	# Network status uses a small separate label, not synthetic score events.
	net_note=Label.new()
	net_note.name="LanConnectionStatus"
	net_note.add_theme_font_size_override("font_size",16)
	net_note.add_theme_color_override("font_color",Color("#e2edfa"))
	net_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	net_note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	controls.add_child(net_note)
	net_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	net_note.offset_left=-200; net_note.offset_right=200
	net_note.offset_top=4; net_note.offset_bottom=28
	rematch_button=Button.new()
	rematch_button.name="LanRematch"
	rematch_button.text="RÖVANŞ"
	rematch_button.custom_minimum_size=Vector2(180,42)
	controls.add_child(rematch_button)
	rematch_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	rematch_button.position=controls.size*0.5+Vector2(-90,-90)
	rematch_button.hide()
	rematch_button.pressed.connect(func():
		if finished and link.phase=="match": link.request_rematch())
	link.start_match()
func valid_selection(p:Variant,side:int)->bool:
	return is_instance_valid(p) and p in active_roster and p.team==side and not p.is_keeper and not p.discipline_dismissed
func choose_player(side:int,cycle:bool=false)->CharacterBody3D:
	var roster:Array[CharacterBody3D]=[]
	for p in active_roster:
		if valid_selection(p,side): roster.append(p)
	if roster.is_empty(): return null
	if is_instance_valid(taker) and restart!="" and valid_selection(taker,side):
		return taker
	if valid_selection(carrier,side): return carrier
	if not cycle and valid_selection(intended_receiver,side) and receive_window>0.0: return intended_receiver
	roster.sort_custom(func(a,b):return flat(a.position-ball.position).length_squared()<flat(b.position-ball.position).length_squared())
	if cycle:
		var i:=roster.find(selected[side])
		return roster[(i+1)%roster.size()]
	return selected[side] if valid_selection(selected[side],side) else roster[0]
func choose_local_marker()->void:
	var p:CharacterBody3D=selected[local_team]
	if not valid_selection(p,local_team): return
	if user!=p:
		user=p; previous_mode=-1
		if is_instance_valid(player_marker):
			player_marker.reparent(user,false)
			player_marker.position=Vector3(0,2.06,0)
	on_field=true; user_dismissed=false
	lan_remote_player=selected[1] if link.host else selected[0]
func set_piece_active()->bool:
	# Same ordinary touch controls on both peers, including manual restarts.
	return false
func replay_available()->bool: return false
func capture_controls()->Dictionary:
	net_sequence+=1
	if pause_menu_open():
		controls.clear_input()
		pending_inputs[local_team].clear()
		return Link.clean_input({"seq":net_sequence,"axis":Vector3.ZERO,"aim":Vector3.ZERO,"action":"","power":0.5,"sprint":false,"chase":false,"style":""})
	var action:=""
	var aim:=Vector3.ZERO
	var power:=0.5
	var action_style:=""
	for i in range(controls.actions.size()):
		var a:String=controls.actions[i]
		if a in Link.ACTIONS:
			action=a; aim=controls.kick_heading(i)
			power=controls.kick_power(i,a)
			action_style=controls.kick_style(i)
			if a=="DEĞİŞTİR": break
	var raw:Dictionary={"seq":net_sequence,"axis":controls.camera_pitch_axis(controls.movement()),"aim":aim,"action":action,"power":power,"sprint":controls.sprint or Input.is_physical_key_pressed(KEY_SHIFT),"chase":controls.chasing_ball() or controls.pressing(),"style":action_style}
	controls.clear_actions()
	return Link.clean_input(raw)
func accept_input(side:int,raw:Dictionary)->void:
	if raw.is_empty(): return
	current_input[side]=raw
	if not str(raw.action).is_empty():
		pending_inputs[side].append(raw)
		if pending_inputs[side].size()>4: pending_inputs[side].pop_front()
func _physics_process(dt:float)->void:
	if leaving or link==null: return
	link.poll()
	if link.phase=="lost":
		ball.freeze=true
		net_note.text=link.error+" • MENÜ ile çık"
		controls.clear_actions()
		return
	if link.phase=="start":
		rematch_transition=true; leaving=true
		Link.current=link
		SceneLoading.open.call_deferred(get_tree(),"res://lan_match.tscn")
		return
	update_rematch_ui()
	var local:=capture_controls()
	if not link.host:
		send_tick+=1
		if send_tick%2==0 or not str(local.get("action","")).is_empty(): link.submit_input(local)
		if not link.snapshots.is_empty():
			var newest:Dictionary=link.snapshots[-1]; link.snapshots.clear()
			if accept_snapshot(newest): link.note_snapshot(newest)
		render_replica(dt)
		net_note.text=("Wi-Fi 1v1 • "+ClubKits.Identity.short_for(lan_team_ids[1]) if restart=="" else "Wi-Fi 1v1 • "+restart+" • "+(ClubKits.Identity.short_for(lan_team_ids[0 if not is_instance_valid(taker) or taker.team==0 else 1]))) if received_seq>=0 else "Wi-Fi 1v1 • Kurucu bekleniyor"
		net_note.text+=network_metrics()
		if finished and local.get("action","") in ["PAS","SERT PAS"]: leave_match()
		return
	if not link.guest_ready:
		net_note.text="Wi-Fi 1v1 • Rakibin sahası yükleniyor"
		return
	net_note.text="Wi-Fi 1v1 • "+ClubKits.Identity.short_for(lan_team_ids[0]) if restart=="" else "Wi-Fi 1v1 • "+restart+" • "+(ClubKits.Identity.short_for(lan_team_ids[0 if not is_instance_valid(taker) or taker.team==0 else 1]))
	net_note.text+=network_metrics()
	accept_input(0,local)
	for raw in link.inputs:
		accept_input(1,raw)
		last_remote_input=Time.get_ticks_msec()
		remote_ack=int(raw.seq)
	link.inputs.clear()
	if Time.get_ticks_msec()-last_remote_input>450:
		current_input[1]={}
	for side in [0,1]:
		var cycle:=false
		for command in pending_inputs[side]:
			if command.action=="DEĞİŞTİR": cycle=true
		selected[side]=choose_player(side,cycle)
		pending_inputs[side]=pending_inputs[side].filter(func(c):return c.action!="DEĞİŞTİR")
	choose_local_marker()
	if finished:
		if local.get("action","") in ["PAS","SERT PAS"]: leave_match()
	elif restart!="":
		lan_restart(dt)
	else:
		restart_key=""
		restart_command={}
		super._physics_process(dt)
	send_tick+=1
	if send_tick%3==0: link.send({"type":"snapshot","epoch":link.epoch,"data":snapshot_state()})
func period_input_attack(team:int)->bool:
	if super.period_input_attack(team): return true
	if team not in [0,1] or not is_instance_valid(carrier) or carrier!=selected[team] or flat(carrier.position-ball.position).length()>1.10: return false
	var side:float=-1.0 if team==0 else 1.0
	if ball.position.z*side<12.0: return false
	for data in pending_inputs[team]:
		if data.action not in ["ŞUT","ORTA","ARA PAS","LOB"]: continue
		var aim:Vector3=flat(data.aim)
		if aim.length()<0.12: aim=carrier.facing
		if data.action=="ŞUT" and aim.normalized().dot(flat(Vector3(0,0,side*52.5)-ball.position).normalized())>0.64: return true
		if data.action!="ŞUT" and (aim.normalized().z*side>0.30 or dangerous_attack_position(team,ball.position)): return true
	return false

func manual_carry_intent(p:CharacterBody3D)->Vector3:
	if not is_instance_valid(p) or p.team not in [0,1] or selected[p.team]!=p: return Vector3.ZERO
	return Vector3(current_input[p.team].get("axis",Vector3.ZERO)).limit_length()

func lan_drive_both(dt:float)->void:
	skill_move_cooldown=maxf(0.0,skill_move_cooldown-dt)
	for side in [0,1]:
		var p:CharacterBody3D=selected[side]
		if not valid_selection(p,side): continue
		var data:Dictionary=current_input[side]
		var axis:Vector3=data.get("axis",Vector3.ZERO)
		if axis.length()<0.12 and data.get("chase",false) and carrier!=p:
			axis=flat(ball.position-p.position).limit_length()
		p.drive(skill_motion(p,axis,dt),bool(data.get("sprint",false)) or bool(data.get("chase",false)),dt)
		resolve_header(p)
		if p.slide_time>0 and not p.slide_resolved:
			resolve_actor_tackle(p,true,p.slide_direction,tracked_slide[side])
		if restart!="": return
func lan_actions_both()->void:
	for side in [0,1]:
		var p:CharacterBody3D=selected[side]
		if not valid_selection(p,side): continue
		for data in pending_inputs[side]:
			lan_action(p,data,side)
			if restart!="": break
		pending_inputs[side].clear()
		if restart!="": break
func manual_air_shot_input(p:CharacterBody3D)->bool:
	if not is_instance_valid(p) or p.team not in [0,1]: return false
	for data in pending_inputs[p.team]:
		if data.get("action","")=="ŞUT": return true
	return false

func lan_action(p:CharacterBody3D,data:Dictionary,side:int)->bool:
	if not valid_selection(p,side) or restart!="" or finished: return false
	var action:String=data.action
	var aim:Vector3=data.aim
	var direction:Vector3=aim.normalized() if aim.length()>0.12 else p.facing
	if action in ["KAY","MÜDAHALE"]:
		if not is_instance_valid(carrier) or carrier.team==side: return false
		var sliding:=action=="KAY"
		if not p.begin_tackle(direction if aim.length()>0.12 else flat(ball.position-p.position),sliding): return false
		tracked_slide[side]=carrier if sliding else null
		if not sliding: resolve_actor_tackle(p,false,direction if aim.length()>0.12 else flat(ball.position-p.position))
		return true
	var aerial_style:=manual_air_shot_style(p) if action=="ŞUT" else ""
	if action=="ŞUT" and can_request_header(p) and aerial_style not in ["VOLE","YARIM VOLE","RÖVEŞATA"]:
		return p.begin_header(direction if aim.length()>0.12 else flat(Vector3(0,0,-52.5 if side==0 else 52.5)-p.position),ball.position,ball.linear_velocity)
	if (carrier!=p and aerial_style not in ["VOLE","YARIM VOLE","RÖVEŞATA"]) or cooldown>0.0 or not pending_kick.is_empty(): return false
	if action=="ÇALIM": return begin_actor_skill_move(p,aim)
	cancel_skill_move("kick")
	queued_action=action; queued_style=str(data.style)
	if action=="ŞUT" and aerial_style in ["VOLE","YARIM VOLE","RÖVEŞATA"]:
		if offside_contact(p,"volley"):
			queued_action=""
			queued_style=""
			return false
		queued_style=aerial_style
	var ok:=false
	if action in ["ORTA","ORTA İSTE"]:
		var route:=cross_plan(p,aim,float(data.power),str(data.style),0)
		ok=schedule_kick(p,route.aim,route.power,route.lift,route.spin,"pass",route.receiver,true)
	elif action in ["PAS","SERT PAS","ARA PAS","İSTE","LOB"]:
		ok=play_pass(p,action=="ARA PAS" or (action=="LOB" and str(data.style)=="ARA LOB"),aim,action=="LOB",action=="SERT PAS",true,0,float(data.power),str(data.style))
	elif action=="ŞUT":
		# Shared manual ray and actual tuning on both sides, including an
		# intentional miss; no automatic goal-mouth targeting.
		var goal_z:float=-52.5 if side==0 else 52.5
		if aerial_style=="RÖVEŞATA" and aim.length()<=0.12:
			aim=flat(Vector3(0,0,goal_z)-ball.position).normalized()
		var dir:Vector3=ShotAssist.plan(ball.position,aim,p.facing,signf(goal_z),0,func(point:Vector3):return clear_shot_lane(p,point)).direction
		var target:=ball.position+dir*clampf(flat(Vector3(0,0,goal_z)-ball.position).length(),1.0,45.0)
		var power:float=clampf(float(data.power),0.2,1.0)
		var speed:=maxf(Tuning.SHOT_MIN,Tuning.shot_speed(power,p.skill("shot")))
		var lift:=Tuning.SHOT_LOW_LOFT
		if power>=Tuning.SHOT_AIR_THRESHOLD:
			var distance:=flat(target-ball.position).length()
			var t:=clampf((exp(Football.AIR_DRAG*distance)-1.0)/(Football.AIR_DRAG*speed),0.24,1.6)
			var height:=lerpf(0.72,1.93,(power-0.4)/0.6)
			lift=clampf((height-ball.position.y)/t+4.98*t,Tuning.SHOT_LOFT_MIN,Tuning.SHOT_LOFT_MAX)
		var foot:=1.0 if p.kick_leg==1 else -1.0
		var curve:=0.0
		match queued_style:
			"YARIM VOLE": speed=clampf(speed+1.0,14.0,28.0); lift=1.35+power*0.7
			"VOLE": speed=clampf(speed+2,18,29); lift=2.2
			"RÖVEŞATA": speed=clampf(speed*0.90+1.0,15.0,27.0); lift=1.65
			"PLASE","DIŞ","AŞIRT",ShotTechnique.POWER_STYLE:
				var range_m:=Delivery.ray_distance_to_goal(ball.position,dir,signf(goal_z))
				var plan:=ShotTechnique.profile(queued_style,power,p.skill("shot"),1.0,range_m,ball.position.y,speed,lift,contact_foot(p),weak_contact_factor(p),float(ProjectSettings.get_setting("physics/3d/default_linear_damp",0.1)))
				speed=plan.speed
				lift=plan.lift
				curve=plan.spin
				target=ball.position+dir.rotated(Vector3.UP,plan.offset)*range_m
			"GÜÇ": speed=maxf(Tuning.SHOT_MIN,SkillEffects.power_shot_speed(power,p.skill("shot"))); lift=lerpf(1.8,5.1,power)
		ok=schedule_kick(p,target,speed,lift,curve,"shot",null,false,false,"",false,false,false,queued_style)
		if ok and not pending_kick.is_empty() and queued_style in ["PLASE","DIŞ","AŞIRT",ShotTechnique.POWER_STYLE]:
			pending_kick["release_ray"]=flat(target-ball.position).normalized()
			pending_kick["release_range"]=flat(target-ball.position).length()

	queued_action=""; queued_style=""
	return ok
func lan_restart_axis(p:CharacterBody3D)->Vector3:
	return current_input[p.team].get("axis",Vector3.ZERO)
func lan_restart(dt:float)->void:
	if period_restart_step(dt): return
	advance_goal_reaction(dt)
	if not is_instance_valid(taker):
		return
	var key:=restart+":"+str(taker.team)+":"+str(spot)
	if restart_key!=key:
		restart_key=key; restart_command={}
	wait_time-=dt
	# Hold the kicker; both human sides can reposition their selected
	# non-taker as the ordinary restart arrangement allows.
	restart_move_step(dt)
	var side:int=taker.team
	for data in pending_inputs[side]:
		if data.action in ["PAS","SERT PAS","ARA PAS","ORTA","ORTA İSTE","LOB","ŞUT","İSTE"]:
			restart_command=data
	for commands in pending_inputs: commands.clear()
	if wait_time>0: camera_step(dt); return
	if not taker.is_keeper and restart_command.is_empty() and not (period_penalty_team>=0 and period_penalty_wait<=0.0): camera_step(dt); return
	var plan:=restart_plan(false)
	if not taker.is_keeper and not restart_command.is_empty():
		var a:String=restart_command.action
		var heading:Vector3=restart_command.aim
		if heading.length()<0.12: heading=flat(Vector3(0,0,-52.5 if side==0 else 52.5)-spot).normalized()
		var shot:=restart=="Penaltı" or (a=="ŞUT" and restart not in ["Taç","Aut"])
		var aerial:=a in ["ORTA","ORTA İSTE","LOB"] or restart in ["Taç","Korner"]
		var strength:=lerpf(12.0,27.0,float(restart_command.power)) if shot else lerpf(9.0,20.0,float(restart_command.power))
		var lift:=lerpf(0.15,5.7,float(restart_command.power)) if shot else (7.0 if aerial else 0.12)
		var target:=flat(spot)+heading.normalized()*lerpf(8.0,30.0,float(restart_command.power))
		if shot: target=Vector3(clampf(spot.x*0.08+heading.x*3.1,-3.3,3.3),0,-52.5 if side==0 else 52.5)
		var receiver:CharacterBody3D=null
		if not shot:
			for mate in active_roster:
				if mate.team!=side or mate==taker or mate.is_keeper: continue
				if flat(mate.position-target).length()<4.0: receiver=mate; break
		plan={"aim":target,"power":strength,"lift":lift,"kind":"shot" if shot else "pass","receiver":receiver,"ground":not shot and not aerial,"spin":0.0}
	ball.freeze=false; cooldown=0
	if kick(taker,plan.aim,plan.power,plan.lift,float(plan.get("spin",0.0)),plan.kind,plan.get("receiver"),false,bool(plan.get("ground",false)),true):
		restart=""; restart_anchors.clear(); reset_set_piece(); clear_goal_reaction(true)
		restart_command={}
	else:
		ball.freeze=true
	camera_step(dt)
func snapshot_state()->Dictionary:
	snapshot_seq+=1
	var rows:Array=[]
	for p in players:
		rows.append([p.position,p.velocity,p.facing,p.stamina,p.rig.rotation.y,p.slide_time,p.header_time,p.kick_time,p.jump_height,p.discipline_dismissed,p.is_keeper,p.tackle_time])
	return {"seq":snapshot_seq,"ack":remote_ack,"sent_us":Time.get_ticks_usec(),"clock":clock,"period_clock":{"first_half_added":first_half_added_seconds,"side":period_attack_side},"score":score.duplicate(),"half":half,"finished":finished,"restart":restart,"spot":spot,"taker":players.find(taker),"carrier":players.find(carrier),"receiver":players.find(intended_receiver),"selected":[players.find(selected[0]),players.find(selected[1])],"ball":ball.position,"ball_velocity":ball.linear_velocity,"referee":referee.position,"players":rows,"cards_y":discipline_yellow_totals.duplicate(),"cards_r":discipline_red_totals.duplicate()}
func valid_net_vector(v:Variant,limit:float=150.0)->bool:
	return v is Vector3 and v.is_finite() and v.length()<=limit
func accept_snapshot(data:Dictionary)->bool:
	if not data.get("seq",-1) is int or int(data.seq)<=received_seq or not data.get("players",[]) is Array or data.players.size()!=22: return false
	if not data.get("sent_us") is int or int(data.sent_us)<0 or (not last_snapshot.is_empty() and int(data.sent_us)<int(last_snapshot.sent_us)): return false
	if not data.get("ack") is int or not data.get("clock") is float or not is_finite(float(data.clock)): return false
	if not data.get("finished") is bool or not data.get("half") is bool or not data.get("restart") is String: return false
	if str(data.restart) not in ["","Santra","Taç","Aut","Korner","Faul","Ofsayt","Penaltı","Serbest vuruş"]: return false
	for key in ["carrier","receiver","taker"]:
		if not data.get(key) is int or int(data[key])< -1 or int(data[key])>21: return false
	for key in ["ball","ball_velocity","spot","referee"]:
		if not valid_net_vector(data.get(key)): return false
	for row in data.players:
		if not row is Array or row.size()!=12 or not valid_net_vector(row[0]) or not valid_net_vector(row[1]) or not valid_net_vector(row[2],2.0): return false
		for idx in [3,4,5,6,7,8,11]:
			if not (row[idx] is int or row[idx] is float) or not is_finite(float(row[idx])): return false
		if not row[9] is bool or not row[10] is bool: return false
	if not data.get("selected",[]) is Array or data.selected.size()!=2 or not data.get("score",[]) is Array or data.score.size()!=2: return false
	for side in [0,1]:
		if not data.selected[side] is int or int(data.selected[side])< -1 or int(data.selected[side])>21 or not data.score[side] is int: return false
	for key in ["cards_y","cards_r"]:
		if not data.get(key) is Array or data[key].size()!=2 or not data[key][0] is int or not data[key][1] is int: return false
	var restart_changed:bool=str(data.get("restart",""))!=restart
	received_seq=int(data.seq)
	previous_snapshot=last_snapshot if not restart_changed else {}
	last_snapshot=data
	replica_elapsed=0.0
	if restart_changed:
		ball.position=data.ball
		for i in range(22): players[i].position=data.players[i][0]
	clock=clampf(float(data.get("clock",0)),0,600)
	score=[clampi(int(data.score[0]),0,999),clampi(int(data.score[1]),0,999)]
	half=bool(data.get("half",false)); finished=bool(data.get("finished",false))
	var timing:Variant=data.get("period_clock",{})
	first_half_added_seconds=0.0
	period_attack_side=-1
	if timing is Dictionary:
		var added:Variant=timing.get("first_half_added",0.0)
		var attacking:Variant=timing.get("side",-1)
		if (added is float or added is int) and is_finite(float(added)):
			first_half_added_seconds=clampf(float(added),0.0,period_attack_cap()+period_penalty_flight_cap()+0.05)
		if attacking is int and attacking in [0,1] and not finished and clock+0.001>=period_limit():
			period_attack_side=attacking
	restart=str(data.get("restart","")); spot=data.get("spot",Vector3.ZERO)
	var rows:Array=data.players
	for i in range(22):
		var p:CharacterBody3D=players[i]; var row:Array=rows[i]
		if p.discipline_dismissed!=row[9]: p.set_match_dismissed(row[9])
		if p.is_keeper!=row[10]: p.set_match_keeper(row[10])
		p.collision_layer=0; p.collision_mask=0
	rebuild_active_roster()
	for side in [0,1]:
		var i:=int(data.selected[side])
		if i>=0 and i<22 and valid_selection(players[i],side): selected[side]=players[i]
	choose_local_marker()
	carrier=resume_player(int(data.get("carrier",-1)))
	intended_receiver=resume_player(int(data.get("receiver",-1)))
	taker=resume_player(int(data.get("taker",-1)))
	if data.get("cards_y",[]) is Array and data.cards_y.size()==2: discipline_yellow_totals=[int(data.cards_y[0]),int(data.cards_y[1])]
	if data.get("cards_r",[]) is Array and data.cards_r.size()==2: discipline_red_totals=[int(data.cards_r[0]),int(data.cards_r[1])]
	return true
func render_replica(dt:float)->void:
	if last_snapshot.is_empty(): return
	replica_elapsed+=dt
	# One bounded snapshot interval of interpolation; increase modestly
	# when local inter-arrival jitter rises, never extrapolate positions.
	var interval:=0.05
	var phase:=clampf(replica_elapsed/(interval+clampf(float(link.snapshot_jitter_ms)/1000.0,0.0,0.045)),0.0,1.0)
	var blend:=1.0-exp(-maxf(dt,0.0)*32.0)
	for i in range(22):
		var p:CharacterBody3D=players[i]; var row:Array=last_snapshot.players[i]
		var goal:Vector3=row[0]
		if not previous_snapshot.is_empty(): goal=previous_snapshot.players[i][0].lerp(row[0],phase)
		if p.position.distance_to(goal)>7.0: p.position=goal
		else: p.position=p.position.lerp(goal,blend)
		p.velocity=row[1]; p.facing=row[2]; p.stamina=row[3]; p.rig.rotation.y=lerp_angle(p.rig.rotation.y,float(row[4]),blend)
		p.slide_time=row[5]; p.header_time=row[6]; p.kick_time=row[7]; p.jump_height=row[8]; p.tackle_time=row[11]
		p.animate(dt,flat(p.velocity).length())
	var target_ball:Vector3=last_snapshot.ball
	if not previous_snapshot.is_empty(): target_ball=previous_snapshot.ball.lerp(target_ball,phase)
	ball.position=ball.position.lerp(target_ball,blend) if ball.position.distance_to(target_ball)<10.0 else target_ball
	referee.position=referee.position.lerp(last_snapshot.get("referee",referee.position),blend)
	camera_step(dt)
	controls.queue_redraw()
func camera_step(dt:float)->void:
	if local_team==0: super.camera_step(dt); return
	if not is_instance_valid(user): return
	var lead:=flat(ball.position-user.position)
	var center:=user.position+lead.limit_length(18)*0.38
	var offset:=Vector3(0,12, -16)
	var lens:=54.0
	if controls.mode==1: offset=Vector3(-23,19,0); lens=53.0
	elif controls.mode==2: offset=Vector3(-0.65,2.8,-5.1); lens=68.0; center=user.position+Vector3(0,1,4)
	elif controls.mode==3: offset=Vector3(0,27,-23); lens=66.0
	var changed:bool=previous_mode!=controls.mode
	var blend:=1.0 if changed else 1.0-exp(-dt*controls.camera_response_rate)
	previous_mode=controls.mode
	camera_base_eye=center+offset if changed or not camera_base_eye.is_finite() else camera_base_eye.lerp(center+offset,blend)
	camera.position=camera_base_eye
	camera.fov=lerpf(camera.fov,lens,blend)
	camera.look_at(center+Vector3.UP*0.5)
	if changed: camera_composition_offset=Vector3.ZERO
	var view:=camera.global_basis
	camera_composition_offset=(view.x*camera_composition_offset.dot(view.x)+view.y*camera_composition_offset.dot(view.y))*exp(-maxf(dt,0.0)*5.0)
	camera.position+=camera_composition_offset
	var extra:=FieldCameraComposition.correction(camera,user,ball,controls)
	camera.position+=extra
	camera_composition_offset+=extra
	StadiumCameraClearance.update_occlusion(camera)
func leave_match()->void:
	if leaving: return
	leaving=true
	if link!=null:
		link.send({"type":"bye"}); link.close()
	Link.current=null
	SceneLoading.open.call_deferred(get_tree(),"res://entry.tscn")
func suspend_match()->void: back_request()
func back_request()->void:
	if match_exit_pending: return
	if pause_menu_open():
		exit_dialog.back()
		return
	if finished or link==null or link.phase=="lost":
		leave_match()
		return
	open_pause_menu()


func _exit_tree()->void:
	if not rematch_transition and link!=null and link.phase not in ["idle","lost"]:
		link.send({"type":"bye"})
		link.close()
	super._exit_tree()

func network_metrics()->String:
	if link.rtt_ms<0.0: return ""
	var t:=" • RTT %d ms ±%d"%[roundi(link.rtt_ms),roundi(link.jitter_ms)]
	if not link.host and link.input_ack_ms>=0.0: t+=" • Girdi onayı %d ms"%roundi(link.input_ack_ms)
	return t
func update_rematch_ui()->void:
	rematch_button.visible=finished
	if not finished: return
	rematch_button.position=controls.size*0.5+Vector2(-90,-100)
	rematch_button.disabled=link.rematch_local
	rematch_button.text="RAKİP BEKLENİYOR" if link.rematch_local else ("RÖVANŞI KABUL ET" if link.rematch_remote else "RÖVANŞ")
