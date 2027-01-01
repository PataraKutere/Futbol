extends SceneTree
## Real scene and exact reference-loop audit. Wall benchmark is host CPU only.
const Player=preload("res://scripts/player.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const Balance=preload("res://scripts/match_balance.gd")
const Tuning=preload("res://scripts/match_tuning.gd")
const GroundPass=preload("res://scripts/ground_pass_profile.gd")
const Governor=preload("res://scripts/bench_load_governor.gd")
const Probe=preload("res://scripts/device_match_probe.gd")
const DT:=1.0/60.0
var checks:=0
var errors:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,desc:String)->void:
	checks+=1
	if ok: print("PASS PERFORMANCE_220 ",desc)
	else:
		errors+=1
		push_error("FAIL PERFORMANCE_220 "+desc)
func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0,v.z)

func legacy_offside(m,team:int) -> float:
	var side:float=-1.0 if team==0 else 1.0
	var depths:Array[float]=[]
	for q in m.active_roster:
		if q.team!=team:
			depths.append(q.position.z*side)
	depths.sort()
	return depths[-2] if depths.size()>=2 else 50.0

func legacy_dribble(m,p:CharacterBody3D,side:float) -> Vector3:
	# Select a reachable local lane through open grass. A fixed distant goal
	# cannot steer around the first defender and makes carriers collide.
	var goal:=Vector3(p.position.x*0.82,0,side*50.0)
	# A wide carrier has a real touchline route instead of being funnelled
	# inside by every dribble decision. Cut inward after the byline approach.
	if absf(p.position.x)>22.0 or (absf(p.home.x)>=Balance.WIDE_ROLE_X and absf(p.position.x)>18.0):
		var flank:=signf(p.position.x) if absf(p.position.x)>2.0 else signf(p.home.x)
		var depth:float=p.position.z*side
		var width:=lerpf(Balance.WING_MIN_X,Balance.WING_MAX_X,smoothstep(4.0,36.0,depth))
		goal.x=flank*width if depth<42.0 else p.position.x*0.78
		# Once committed to the flank, attack free space outside the fullback.
		if depth>4.0 and depth<46.0 and absf(p.position.x)>26.0 and absf(p.position.x)<32.4:
			var outside:=Vector3(flank*32.1,0,side*minf(49.0,depth+5.5))
			if m.clearance(outside,p.team)>3.0 and m.clearance(p.position.lerp(outside,0.5),p.team)>2.2:
				goal=outside
	var forward:=flat(goal-p.position).normalized()
	var best:=goal
	var best_score:float=-INF
	for turn in [0.0,-0.48,0.48,-0.92,0.92,-1.35,1.35]:
		var direction:=forward.rotated(Vector3.UP,float(turn))
		var endpoint:=flat(p.position)+direction*4.4
		endpoint.x=clampf(endpoint.x,-32.5,32.5)
		endpoint.z=clampf(endpoint.z,-50.5,50.5)
		var value:=direction.dot(forward)*2.65+direction.dot(flat(p.velocity).normalized())*0.65
		for q in m.active_roster:
			if q==p:
				continue
			var relative:=flat(q.position-p.position)
			if relative.length_squared()>38.0:
				continue
			var along:=relative.dot(direction)
			if along<0.0 or along>4.5:
				continue
			var clearance:float=(relative-direction*along).length()
			var ideal:float=1.65 if q.team!=p.team else 1.05
			value-=maxf(0.0,ideal-clearance)*(2.6 if q.team!=p.team else 1.3)*(1.0-along/6.0)
		value+=minf(3.0,m.clearance(endpoint,p.team))*0.40
		if value>best_score:
			best_score=value
			best=endpoint
	return best

func legacy_risk(m,p:CharacterBody3D,aim:Vector3,through:bool=false,shot_lane:bool=false,driven:bool=false,actor_launch:float=-1.0)->float:
	var start:=flat(m.ball.position)
	var end:=flat(aim)
	var length:=start.distance_to(end)
	if length<1.4 or length>35.0:
		return 1.0
	var direction:Vector3=(end-start).normalized()
	var speed:float=Tuning.SHOT_AI_POWER if shot_lane else (actor_launch if actor_launch>0.0 else m.ground_speed_to(aim,p.skill("pass"),through,driven))
	var risk:=0.0
	for q in m.active_roster:
		if q.team==p.team:
			continue
		var relative:=flat(q.position-start)
		var along:=relative.dot(direction)
		# A defender behind the release point cannot intercept unless already
		# moving into the passing path ahead of the ball.
		if along<0.65 or along>length+2.0:
			continue
		var lateral:=relative.distance_to(direction*along)
		if lateral>6.0:
			continue
		# Sample the closest point and two downfield points; a moving defender
		# can cut across a lane even if their current feet are outside it.
		for shift in [0.0,1.8,3.6]:
			var travel:=clampf(along+float(shift),0.65,length)
			var intercept:=start+direction*travel
			var ball_time:float=m.estimated_pass_time(travel,speed) if shot_lane else GroundPass.time_for(travel,speed)
			var defender_time:float=m.lane_intercept_time(q,intercept)
			var time_margin:float=ball_time-defender_time
			var candidate_risk:=smoothstep(-0.24,0.28,time_margin)
			# Only physical near-line defenders create a hard block; farther
			# reachable players rank the lane down without freezing all passing AI.
			var proximity:=lerpf(0.55,1.0,1.0-smoothstep(1.0,4.5,flat(q.position-intercept).length()))
			risk=maxf(risk,candidate_risk*proximity)
		if lateral<0.88 and along<length+0.25:
			risk=maxf(risk,0.97)
	var endpoint_space:float=m.clearance(end,p.team)
	risk=maxf(risk,(1.0-smoothstep(0.75,2.5,endpoint_space))*0.94)
	return clampf(risk,0.0,1.0)

func governor_window(g,now:int,fps:int,tps:int,cost_us:int)->int:
	var initial:=now
	for f in fps:
		var count:=int(floorf(float(f+1)*tps/fps)-floorf(float(f)*tps/fps))
		for i in count: g.record_tick(DT,cost_us)
		now=initial+roundi(float(f+1)*1000000.0/fps)
		g.frame(now,g.effective*60)
	return now

func governor_audit()->void:
	var g:=Governor.new()
	var now:=10000
	g.reset(4,now)
	now=governor_window(g,now,15,120,4300)
	check(g.effective==4 and is_equal_approx(g.last_throughput,2.0),"short 4x overload retains request and measures actual 2x")
	now=governor_window(g,now,15,120,4300)
	check(g.requested==4 and g.effective==2 and g.switches==1,"sustained overload chooses achievable 2x without lowering fixed timestep")
	for i in 10: now=governor_window(g,now,42,120,4300)
	check(g.effective==2 and g.switches==1,"loaded 2x does not oscillate to unaffordable 3x")
	for i in 16: now=governor_window(g,now,60,g.effective*60,800)
	check(g.effective==4 and g.requested==4,"sustained real headroom restores requested 4x")
	g.frame(now+3000000,240)
	check(g.effective==4 and g.ticks==0 and g.frames==0,"resume gap resets window, never counts suspended time")
	g.reset(1,now+3000000)
	check(g.effective==1 and g.frame(now+4000000,60)==1,"normal on-field pace unaffected")

func loop_audit(m)->void:
	var p:CharacterBody3D=m.players[0]
	var rng:=RandomNumberGenerator.new()
	rng.seed=220001
	var equal:=true
	var examples:=160
	for i in examples:
		for q in m.players:
			q.position=Vector3(rng.randf_range(-33,33),0.02,rng.randf_range(-50,50))
			q.velocity=Vector3(rng.randf_range(-5,5),0,rng.randf_range(-5,5))
			if i%3==0 and q!=p: q.position=p.position+Vector3(rng.randf_range(-6,6),0,rng.randf_range(-6,6))
		m.ball.position=p.position+Vector3(0,0.2,-0.5)
		var goal:=p.position+Vector3(rng.randf_range(-18,18),0,rng.randf_range(-18,18))
		for side in [0,1]:
			equal=equal and m.offside_line(side)==legacy_offside(m,side)
		equal=equal and m.dribble_lane(p,-1.0)==legacy_dribble(m,p,-1.0)
		equal=equal and m.passing_risk(p,goal)==legacy_risk(m,p,goal)
	check(equal,"160 real changing athlete geometries: old second defender, selected dribble endpoint and pass risk exactly equal")
	# All opponents at the same depth; count tie as a real second defender.
	for q in m.players: q.position=Vector3(3,0.02,-12)
	check(m.offside_line(0)==12.0 and m.offside_line(1)==-12.0,"live equal-depth defender ties")
	# Crowded but real scene geometry. Alternate unchanged and optimized
	# loops in one process to reduce shared-host timing variation.
	for i in m.players.size():
		m.players[i].position=Vector3(sin(float(i)*0.43)*14,0.02,cos(float(i)*0.37)*16)
	p.position=Vector3(0,0.02,0)
	var old_times:Array[int]=[]
	var new_times:Array[int]=[]
	var exact:=true
	for round_no in 5:
		var old_sum:=Vector3.ZERO
		var new_sum:=Vector3.ZERO
		for order in 2:
			var optimized:bool=(order==0)==(round_no%2==0)
			var started:=Time.get_ticks_usec()
			var sum:=Vector3.ZERO
			for i in 1400:
				p.velocity=Vector3(sin(float(i)*0.024)*3.5,0,-2.4)
				sum+=(m.dribble_lane(p,-1.0) if optimized else legacy_dribble(m,p,-1.0))
			var elapsed:=Time.get_ticks_usec()-started
			if optimized:
				new_times.append(elapsed)
				new_sum=sum
			else:
				old_times.append(elapsed)
				old_sum=sum
		exact=exact and old_sum==new_sum
	check(exact,"five paired 1400-direction workloads preserve exact endpoints/checksum")
	old_times.sort()
	new_times.sort()
	print("PERFORMANCE_220_QUERY_BENCH ",JSON.stringify({"host_only":true,"old_us":old_times,"new_us":new_times,"old_median_us":old_times[2],"new_median_us":new_times[2],"calls_per_round":1400,"old_native_roster_read_upper_bound":7*22+7*22,"new_native_roster_read_upper_bound":22}))
func skin_equal(a,b)->bool:
	if a.phase!=b.phase or a.locomotion.phase!=b.locomotion.phase or a.rig.transform!=b.rig.transform: return false
	for j in a.athlete_skeleton.get_bone_count():
		if a.athlete_skeleton.get_bone_pose_rotation(j)!=b.athlete_skeleton.get_bone_pose_rotation(j): return false
	return true

func animation_audit(m)->void:
	var a:=Player.new()
	var b:=Player.new()
	a.setup(0,Vector3(0,0.02,0),false,9)
	b.setup(0,Vector3(0,0.02,0),false,9)
	root.add_child(a)
	root.add_child(b)
	b.set_skin_coalescing(true)
	var exact:=true
	for i in 180:
		var v:=Vector3(sin(float(i)*0.02)*0.8,0,-3.4)
		for p in [a,b]:
			p.position+=v*DT
			p.velocity=v
			p.animate(DT,v.length(),v)
		# A 4-physics-tick render batch uses the real last pose, not an
		# altered animation clock or sampled/dropped contact.
		if i%4==3:
			b.flush_skin_pose()
			exact=exact and skin_equal(a,b)
	check(exact and a.phase==b.phase and a.locomotion.phase==b.locomotion.phase,"180 actual procedural gait ticks: every submitted weighted pose exactly identical")
	check(b.skin_coalesced>=130 and b.skin_uploads<a.skin_uploads/2,"native skeleton uploads actually coalesced (not animation ticks)")
	print("PERFORMANCE_220_SKIN_WORK ",JSON.stringify({"original_uploads":a.skin_uploads,"coalesced_uploads":b.skin_uploads,"avoided":b.skin_coalesced,"physics_ticks_each":180}))
	a.animate(DT,2.5,Vector3(0,0,-2.5))
	b.animate(DT,2.5,Vector3(0,0,-2.5))
	check(b.skin_pose_pending,"ordinary pose held until presentation/capture")
	m.match_replay.clear_history(true)
	m.match_replay.capture(0.0,[b],null,m.ball,true)
	check(not b.skin_pose_pending and skin_equal(a,b),"real replay capture flushes latest exact bone rotations")
	for p in [a,b]:
		p.animate(DT,2.5,Vector3(0,0,-2.5))
		p.begin_kick(0.6,0.7,"pass","NORMAL",false,p.position+Vector3(0,0,-0.65))
	check(skin_equal(a,b) and not b.skin_pose_pending and a.anim_bridge.contacts==b.anim_bridge.contacts,"actual contact immediately uploads identical posed strike")
	b.set_skin_coalescing(false)
	check(not b.coalesce_skin_uploads and not b.skin_pose_pending,"normal speed restoration has no stale visual pose")
	a.free()
	b.free()

func run()->void:
	governor_audit()
	Profile.current=Profile.defaults()
	Career.current=Career.fresh()
	Career.session={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	await process_frame
	loop_audit(m)
	animation_audit(m)
	for i in 12: m.update_normal_skin_budget(0.1,40.0)
	check(m.normal_skin_coalescing and m.players[0].coalesce_skin_uploads and Engine.physics_ticks_per_second==60 and Engine.time_scale==1.0,"actual live roster coalesces only native skin uploads during persistent low presentation rate")
	for i in 12: m.update_normal_skin_budget(0.1,55.0)
	check(m.normal_skin_coalescing,"mid-band presentation does not oscillate")
	for i in 12: m.update_normal_skin_budget(0.1,70.0)
	check(not m.normal_skin_coalescing and not m.players[0].coalesce_skin_uploads,"real-rate recovery restores ordinary presentation budget")
	m.queue_free()
	await process_frame
	Career.current=Career.fresh()
	Career.current.stage="professional"
	Career.current.club="liman"
	Career.current.league=League.fresh("liman")
	Career.current.trust=50
	check(Career.begin(),"actual professional fixture")
	Career.session.kind="bench"
	Probe.session_opt_in=true
	var bench=load("res://main.tscn").instantiate()
	root.add_child(bench)
	await physics_frame
	var base:=Engine.physics_ticks_per_second
	check(not bench.on_field and bench.active_roster.size()==22,"actual bench fixture preserves 22 active athletes")
	bench.speed_button.pressed.emit()
	bench.speed_button.pressed.emit()
	check(bench.rate==4 and bench.bench_effective_rate==4 and Engine.physics_ticks_per_second==base*4 and Engine.time_scale==4,"actual speed button requests 4x at invariant physical step")
	for i in 16: await physics_frame
	check(absf(bench.get_physics_process_delta_time()-DT)<0.00001 and bench.controls.device_probe.script_ticks.samples>0,"actual accelerated callback dt and profiler samples")
	bench.apply_bench_rate(2)
	check(bench.rate==4 and bench.bench_effective_rate==2 and Engine.physics_ticks_per_second==base*2 and Engine.time_scale==2 and bench.speed_button.text.contains("4× → 2×"),"effective rate explicitly identified without changing request or physical dt")
	bench.enter_from_bench()
	check(bench.on_field and bench.rate==1 and bench.bench_effective_rate==1 and Engine.physics_ticks_per_second==base and Engine.time_scale==1 and not bench.speed_button.visible,"actual substitution restores engine and presentation settings")
	var report=bench.controls.device_probe.finalize(bench.clock,bench.score)
	check(report.script_ticks.samples>0 and report.animation_calls>=0 and report.simulated_seconds.has(4),"actual probe reports fixed-loop CPU and measured simulated seconds")
	bench.queue_free()
	await process_frame
	Probe.session_opt_in=false
	Career.session={}
	print("PERFORMANCE_220 %d/%d"%[checks-errors,checks])
	quit(errors)
