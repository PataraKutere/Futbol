extends SceneTree
## Host workload + deterministic render cadence audit, never a phone FPS or
## thermal result. The normal match telemetry remains independently opt-in.
const SFX=preload("res://scripts/sfx.gd")
const Pref=preload("res://scripts/control_preferences.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Probe=preload("res://scripts/device_match_probe.gd")
const DT:=1.0/60.0
const TICKS:=480
var checks:=0
var failures:=0
var expected_cadence:=60

func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MOBILE_FRAME_WORK_020 ",label)
	else:
		failures+=1
		push_error("MOBILE_FRAME_WORK_020 "+label)

# The exact previous sorted candidate list, used solely for comparison.
func legacy_nearby_select(players:Array,controlled:Node3D)->Array:
	var nearest:Array=[]
	for p in players:
		if not is_instance_valid(p) or p==controlled: continue
		var offset:Vector3=p.global_position-controlled.global_position
		offset.y=0.0
		var distance:=offset.length()
		if distance>SFX.REMOTE_RANGE: continue
		var candidate:Dictionary={"player":p,"distance":distance}
		var index:=nearest.size()
		for j in nearest.size():
			if distance<float(nearest[j].distance):
				index=j
				break
		if index<SFX.REMOTE_COUNT:
			nearest.insert(index,candidate)
			if nearest.size()>SFX.REMOTE_COUNT: nearest.pop_back()
	return nearest

func legacy_nearby_update(s,players:Array,controlled:Node3D,dt:float)->void:
	if s.stoppage or not is_instance_valid(controlled) or dt<=0.0 or s.remote_voices.is_empty(): return
	s.remote_stale=0.0
	var nearest:=legacy_nearby_select(players,controlled)
	for i in SFX.REMOTE_COUNT:
		var keep:=false
		for entry in nearest:
			if int(s.remote_states[i].get("id",0))==entry.player.get_instance_id(): keep=true
		if not keep:
			s.remote_voices[i].stop()
			s.remote_states[i]={}
	for entry in nearest:
		var p:Node3D=entry.player
		var instance_id:=p.get_instance_id()
		var index:=-1
		for i in SFX.REMOTE_COUNT:
			if int(s.remote_states[i].get("id",0))==instance_id:
				index=i
				break
		if index<0:
			for i in SFX.REMOTE_COUNT:
				if s.remote_states[i].is_empty():
					index=i
					break
			if index<0: continue
			s.remote_states[index]={"id":instance_id,"previous":p.global_position,"distance":0.0,"gap":0.0,"last":-1,"gain":-60.0,"variation":0.0,"phase":float(p.locomotion.phase)}
			s.remote_voices[index].global_position=p.global_position
			continue
		s.update_remote(index,p,float(entry.distance),dt)

func exact_selection(s,players:Array,controlled:Node3D)->bool:
	var old:=legacy_nearby_select(players,controlled)
	s.select_nearby(players,controlled)
	return (old.size()==0 and s.remote_pick_a==null and s.remote_pick_b==null) or (old.size()==1 and s.remote_pick_a==old[0].player and s.remote_distance_a==old[0].distance and s.remote_pick_b==null) or (old.size()==2 and s.remote_pick_a==old[0].player and s.remote_pick_b==old[1].player and s.remote_distance_a==old[0].distance and s.remote_distance_b==old[1].distance)

func selection_bench(s,players:Array,controlled:Node3D,optimized:bool)->Dictionary:
	var checksum:=Vector2.ZERO
	var start:=Time.get_ticks_usec()
	for tick in 3200:
		# Same actual player transforms and listener path in each paired round.
		controlled.position=Vector3(sin(float(tick)*0.02)*2.5,0.02,cos(float(tick)*0.03)*2.5)
		if optimized:
			s.select_nearby(players,controlled)
			checksum+=Vector2(s.remote_distance_a,s.remote_distance_b)
		else:
			var old:=legacy_nearby_select(players,controlled)
			checksum+=Vector2(old[0].distance,old[1].distance)
	return {"us":Time.get_ticks_usec()-start,"checksum":checksum}

func audio_signature(s)->Dictionary:
	var voices:Array=[]
	for voice in s.remote_voices:
		voices.append([voice.global_position,voice.pitch_scale,voice.volume_db,voice.stream,voice.playing])
	return {"states":s.remote_states.duplicate(true),"voices":voices,"steps":s.remote_step_count,"rng":s.step_rng.state}

func audio_audit()->void:
	Career.session={}
	Profile.current=Profile.defaults()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	m.ball.freeze=true
	var s=m.sounds
	s.set_process(false)
	s.set_stoppage(false)
	var other=SFX.new()
	m.add_child(other)
	other.set_process(false)
	other.set_stoppage(false)
	s.step_rng.seed=20421
	other.step_rng.seed=20421
	var controlled:CharacterBody3D=m.user
	var players:Array=m.active_roster.duplicate()
	controlled.position=Vector3(0,0.02,0)
	var athletes:Array=[]
	for p in players:
		if p!=controlled: athletes.append(p)
	for i in athletes.size():
		athletes[i].position=Vector3(20,0.02,-42+i*3.0)
	athletes[0].position=Vector3(4,0.02,0)
	athletes[1].position=Vector3(-4,0.02,0)
	athletes[2].position=Vector3(0,0.02,12)
	check(exact_selection(s,players,controlled) and s.remote_pick_a==athletes[0] and s.remote_pick_b==athletes[1],"strict equal-distance tie retains original roster order")
	# Include invalid entries, exact range boundary, and small input sets.
	check(exact_selection(s,[null,controlled,athletes[2]],controlled) and s.remote_pick_a==athletes[2] and s.remote_distance_a==12.0,"exact range boundary and invalid/controlled entries")
	check(exact_selection(s,[controlled,null],controlled) and s.remote_pick_a==null and s.remote_pick_b==null,"empty selection")
	var exact:=true
	var order_rng:=RandomNumberGenerator.new()
	order_rng.seed=20318
	for i in 160:
		controlled.position=Vector3(order_rng.randf_range(-8,8),0.02,order_rng.randf_range(-8,8))
		for p in athletes: p.position=Vector3(order_rng.randf_range(-15,15),order_rng.randf_range(0.02,0.30),order_rng.randf_range(-15,15))
		var order:=players.duplicate()
		if i%2: order.reverse()
		if not exact_selection(s,order,controlled): exact=false
	check(exact,"all 160 real roster/position changes equal old sorted selection and distances")
	# Crowded-penalty-area workload: 21 other athletes inside range.
	controlled.position=Vector3(0,0.02,0)
	for i in athletes.size():
		var angle:=TAU*float(i)/athletes.size()
		athletes[i].position=Vector3(cos(angle)*8.5,0.02,sin(angle)*8.5)
	var old_times:Array[int]=[]
	var new_times:Array[int]=[]
	var exact_bench:=true
	for round_number in 5:
		var old:Dictionary
		var fresh:Dictionary
		if round_number%2==0:
			old=selection_bench(s,players,controlled,false)
			fresh=selection_bench(s,players,controlled,true)
		else:
			fresh=selection_bench(s,players,controlled,true)
			old=selection_bench(s,players,controlled,false)
		exact_bench=exact_bench and old.checksum==fresh.checksum
		old_times.append(old.us)
		new_times.append(fresh.us)
	check(exact_bench,"five paired 3200-selection benchmark rounds produce exact checksums")
	old_times.sort()
	new_times.sort()
	# Count the actual in-range candidates in one identical untimed workload;
	# the old implementation allocated one dictionary per such candidate.
	var candidate_total:=0
	var candidate_min:=21
	var candidate_max:=0
	for tick in 3200:
		controlled.position=Vector3(sin(float(tick)*0.02)*2.5,0.02,cos(float(tick)*0.03)*2.5)
		var candidates:=0
		for p in athletes:
			var offset:Vector3=p.global_position-controlled.global_position
			offset.y=0
			if offset.length()<=SFX.REMOTE_RANGE: candidates+=1
		candidate_total+=candidates
		candidate_min=mini(candidate_min,candidates)
		candidate_max=maxi(candidate_max,candidates)
	print("MOBILE_AUDIO_WORK_BENCH ",JSON.stringify({"host_cpu_only":true,"physical_phone":false,"selections_per_round":3200,"old_us":old_times,"new_us":new_times,"old_median_us":old_times[2],"new_median_us":new_times[2],"old_candidate_dictionaries_total_per_round":candidate_total,"old_candidate_dictionaries_min_per_selection":candidate_min,"old_candidate_dictionaries_max_per_selection":candidate_max,"new_candidate_dictionaries":0,"new_fixed_candidate_slots":2}))
	# Real grounded CharacterBody3D movement and retained/replaced voice IDs.
	controlled.position=Vector3(0,0.02,0)
	for i in athletes.size(): athletes[i].position=Vector3(25,0.02,-40+3.0*i)
	athletes[0].position=Vector3(3,0.02,0)
	athletes[1].position=Vector3(-4,0.02,0)
	athletes[2].position=Vector3(9,0.02,0)
	s.stop_nearby_footsteps()
	other.stop_nearby_footsteps()
	var voice_exact:=true
	for tick in 145:
		await physics_frame
		if tick==70:
			athletes[0].position=Vector3(22,0.02,0)
			athletes[2].position=Vector3(1.7,0.02,0)
		if tick==110:
			athletes[1].position=Vector3(-22,0.02,0)
			athletes[2].position=Vector3(22,0.02,0)
		for a in athletes.slice(0,3):
			a.drive(Vector3.FORWARD,false,DT)
		legacy_nearby_update(other,players,controlled,DT)
		s.nearby_footsteps(players,controlled,DT)
		if audio_signature(s)!=audio_signature(other): voice_exact=false
	check(voice_exact and s.remote_step_count>0 and s.remote_step_count==other.remote_step_count,"actual grounded movement and nearest swaps preserve slots, gain, pitch, contact count, phase and RNG exactly")
	check(s.remote_states[0].is_empty() and s.remote_states[1].is_empty(),"departed remote slots released after moving outside range")
	s.set_stoppage(true)
	check(s.remote_pick_a==null and s.remote_pick_b==null and not s.remote_voices[0].playing and not s.remote_voices[1].playing,"stoppage clears fixed selection and silences both voices")
	m.queue_free()
	await process_frame

func percentile_ms(values:Array[float],fraction:float)->float:
	values.sort()
	return values[clampi(ceili(float(values.size())*fraction)-1,0,values.size()-1)]

func position_array(v:Vector3)->Array:
	return [v.x,v.y,v.z]

func signature(m)->Dictionary:
	var players:Array=[]
	for p in m.players: players.append([p.team,p.jersey_number,position_array(p.position),position_array(p.velocity),p.stamina,p.discipline_dismissed])
	return {"clock":m.clock,"score":m.score.duplicate(),"restart":m.restart,"carrier":m.players.find(m.carrier),"ball":position_array(m.ball.position),"ball_velocity":position_array(m.ball.linear_velocity),"rng_state":str(m.match_rng.state),"players":players,"shots":m.match_shots.duplicate(),"passes":m.match_pass_completed.duplicate()}

func run_match(cap:int)->Dictionary:
	# Set the actual user-facing render limit, never the physics rate.
	Pref.apply_render_fps(cap)
	Career.session={}
	Profile.current=Profile.defaults()
	Probe.session_opt_in=false
	OS.set_environment("FUTBOL_MATCH_SEED","20020")
	var before_ticks:=Engine.physics_ticks_per_second
	var before_scale:=Engine.time_scale
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	check(Engine.max_fps==cap and before_ticks==60 and before_scale==1.0 and m.players.size()==22,"actual 22-player match uses configured %d FPS cap, unchanged physics clock"%cap)
	var phy_ms:Array[float]=[]
	var cpu_ms:Array[float]=[]
	var wall_intervals_ms:Array[float]=[]
	var memory_samples:Array[int]=[]
	var node_count:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var start:=Time.get_ticks_usec()
	var last_tick_us:=start
	var observed_start_tick:=Engine.get_physics_frames()
	var observed_start_process:=Engine.get_process_frames()
	var warmed_nodes:=0
	# The existing action path is used at kickoff; subsequent physics ticks
	# use ordinary neutral team AI, with no synthetic ball teleport.
	for frame in TICKS:
		await physics_frame
		if m.restart=="Santra" and m.taker==m.user and "PAS" not in m.controls.actions:
			m.controls.axis=Vector2(0,1)
			m.controls.pass_power=0.5
			m.controls.actions.append("PAS")
		if frame%8==0:
			var offset:Vector3=m.ball.position-m.user.position
			var d:=Vector2(offset.x,offset.z)
			if m.carrier==m.user:
				m.controls.axis=Vector2(-signf(m.user.position.x)*0.25,-1)
			else:
				m.controls.axis=d.normalized() if d.length()>0.75 else Vector2.ZERO
		var now_us:=Time.get_ticks_usec()
		if frame>=60:
			phy_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
			cpu_ms.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.0)
			wall_intervals_ms.append(float(now_us-last_tick_us)/1000.0)
		last_tick_us=now_us
		if frame==60: warmed_nodes=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		if frame%60==0: memory_samples.append(OS.get_static_memory_usage())
	var elapsed:=Time.get_ticks_usec()-start
	var end_state:=signature(m)
	var nodes_end:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var actual_ticks:=Engine.get_physics_frames()-observed_start_tick
	var process_frames:=Engine.get_process_frames()-observed_start_process
	check(Engine.max_fps==cap and Engine.physics_ticks_per_second==before_ticks and Engine.time_scale==before_scale and actual_ticks==TICKS and m.clock>3.0,"actual %d-cap match advances live physics with no timestep/time-scale change"%cap)
	check(m.sounds.remote_voices.size()==2 and m.sounds.step_voice.max_polyphony==1 and m.match_replay.ring.size()<=m.match_replay.CAPACITY and m.controls.device_probe==null and nodes_end<=warmed_nodes+2,"bounded post-warmup nodes, audio/replay allocation and diagnostics opt-out")
	check(absi(process_frames-TICKS*expected_cadence/60)<=2,"engine actually executes %d simulated render/process cadence against 480 physics ticks"%expected_cadence)
	check(phy_ms.size()==420 and cpu_ms.size()==420 and wall_intervals_ms.size()==420 and phy_ms.max()>0 and cpu_ms.max()>0 and wall_intervals_ms.max()>0 and memory_samples.size()==8 and memory_samples.min()>0,"actual host timing and debug static-memory counters are populated")
	print("MOBILE_FRAME_HOST ",JSON.stringify({"cap":cap,"active_sim_clock_s":m.clock,"physics_ticks":actual_ticks,"fixed_sim_process_cadence":expected_cadence,"process_frames":process_frames,"sample_count":phy_ms.size(),"host_wall_us":elapsed,"engine_monitor_sample_physics_p50_ms":percentile_ms(phy_ms,0.50),"engine_monitor_sample_physics_p95_ms":percentile_ms(phy_ms,0.95),"engine_monitor_sample_process_p50_ms":percentile_ms(cpu_ms,0.50),"engine_monitor_sample_process_p95_ms":percentile_ms(cpu_ms,0.95),"host_wall_physics_interval_p50_ms":percentile_ms(wall_intervals_ms,0.50),"host_wall_physics_interval_p95_ms":percentile_ms(wall_intervals_ms,0.95),"host_debug_static_memory_samples":memory_samples,"nodes_start":node_count,"nodes_after_warmup":warmed_nodes,"nodes_end":nodes_end,"physical_phone":false,"temperature_measured":false,"renderer":DisplayServer.get_name()}))
	m.queue_free()
	await process_frame
	await process_frame
	return end_state

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--cadence=120": expected_cadence=120
	var original_cap:=Engine.max_fps
	await audio_audit()
	var at_60:=await run_match(60)
	var at_120:=await run_match(120)
	check(at_60==at_120,"60 and 120 configured caps produce exactly identical live match signature under fixed physics")
	var digest:=JSON.stringify(at_60).sha256_text()
	print("MOBILE_FRAME_SIGNATURE ",digest," clock=",at_60.clock)
	Engine.max_fps=original_cap
	print("MOBILE_FRAME_WORK_020 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
