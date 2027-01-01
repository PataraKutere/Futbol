extends SceneTree
## Exact paired live-query audit. The timing is host script CPU, not GPU or
## physical POCO FPS. Production physics and AI schedule remain unchanged.
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Flight=preload("res://scripts/set_piece_target.gd")
var checks:=0
var errors:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,desc:String)->void:
	checks+=1
	if ok: print("PASS MOBILE_PERFORMANCE_250 ",desc)
	else:
		errors+=1
		push_error("FAIL MOBILE_PERFORMANCE_250 "+desc)
func flat(v:Vector3)->Vector3: return Vector3(v.x,0,v.z)

func legacy_nearest(m,side:int)->CharacterBody3D:
	var best:CharacterBody3D
	var distance:=INF
	for p in m.active_roster:
		if p.team!=side or p.is_keeper: continue
		var d:=flat(p.position-m.ball.position).length_squared()
		if d<distance:
			best=p
			distance=d
	return best

func legacy_clearance(m,point:Vector3,team:int)->float:
	var best_squared:=400.0
	var nearest:=Vector3.ZERO
	var found:=false
	for q in m.active_roster:
		if q.team!=team:
			var offset:=flat(q.position-point)
			var squared:=offset.length_squared()
			if squared<best_squared:
				best_squared=squared
				nearest=offset
				found=true
	return minf(20.0,nearest.length()) if found else 20.0

func legacy_offside(m,team:int)->float:
	# Exact 2.4.0 running second maximum, not the older sorted-array path.
	var side:float=-1.0 if team==0 else 1.0
	var first:float=-INF
	var second:float=-INF
	var count:=0
	for q in m.active_roster:
		if q.team==team: continue
		var depth:float=q.position.z*side
		count+=1
		if depth>=first:
			second=first
			first=depth
		elif depth>second:
			second=depth
	return second if count>=2 else 50.0

func legacy_aerial(m,p:CharacterBody3D,flight:Dictionary)->float:
	var points:PackedVector3Array=flight.points
	var times:PackedFloat32Array=flight.sample_times
	var risk:=0.0
	for i in range(1,mini(points.size(),times.size())):
		var point:=points[i]
		if times[i]<0.12 or point.y>2.25: continue
		for q in m.active_roster:
			if q.team==p.team or not m.receive_eligible(q): continue
			var gap:=flat(q.position-point).length()
			if gap>1.0+float(m.receiving_run_speed(q))*times[i]: continue
			var margin:=float(times[i])-float(m.lane_intercept_time(q,flat(point)))
			var proximity:=lerpf(0.55,1.0,1.0-smoothstep(1.0,4.5,gap))
			risk=maxf(risk,smoothstep(-0.24,0.28,margin)*proximity)
	return risk

func roster_exact(m)->bool:
	for team in [0,1]:
		var expected:Array[CharacterBody3D]=[]
		for p in m.active_roster:
			if p.team==team: expected.append(p)
		if m.side_roster(team)!=expected or m.active_team_count(team)!=expected.size(): return false
	return true

func run()->void:
	Profile.current=Profile.defaults()
	Career.session={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	m.ball.freeze=true
	await process_frame
	check(roster_exact(m),"stable side references follow the actual active roster and order")
	var rng:=RandomNumberGenerator.new()
	rng.seed=250180
	var equivalent:=true
	var actual_risks:Array[float]=[]
	var calls:=0
	for i in range(180):
		for q in m.players:
			q.position=Vector3(rng.randf_range(-33,33),0.02,rng.randf_range(-51,51))
			q.velocity=Vector3(rng.randf_range(-7,7),0,rng.randf_range(-7,7))
			q.stamina=rng.randf_range(0.0,1.0)
			q.slide_recovery=0.15 if rng.randf()<0.15 else 0.0
			q.slide_time=0.2 if rng.randf()<0.10 else 0.0
		m.ball.position=Vector3(rng.randf_range(-27,27),0.15,rng.randf_range(-44,44))
		var route:=Flight.forecast(m.ball.position,Vector3(rng.randf_range(-12,12),rng.randf_range(0.6,8.0),rng.randf_range(-19,19)),rng.randf_range(-3,3))
		for team in [0,1]:
			var p:CharacterBody3D=m.players[4+team*11]
			var risk:float=m.aerial_delivery_risk(p,route)
			equivalent=equivalent and risk==legacy_aerial(m,p,route)
			equivalent=equivalent and float(m.clearance(m.ball.position,team))==legacy_clearance(m,m.ball.position,team)
			equivalent=equivalent and float(m.offside_line(team))==legacy_offside(m,team) and m.nearest(team)==legacy_nearest(m,team)
			calls+=1
			actual_risks.append(risk)
	check(equivalent and calls==360,"360 exact live clearance/line/nearest and flight-risk results after movement, stamina and tackle changes")
	check(actual_risks.min()<0.2 and actual_risks.max()>0.8,"real flight samples cover open and intercepted lanes")
	# Team order/ties and dismissal after changing a keeper role.
	for q in m.players:
		q.position=Vector3(2,0.02,-12)
		q.slide_time=0.0
		q.slide_recovery=0.0
	check(m.nearest(0)==legacy_nearest(m,0) and m.nearest(1)==legacy_nearest(m,1) and m.offside_line(0)==12.0,"strict ties retain stable first athlete and second defender")
	var removed:CharacterBody3D=m.players[12]
	m.apply_match_card(removed,"red")
	check(roster_exact(m) and not m.side_roster(1).has(removed) and m.active_team_count(1)==10 and m.nearest(1)==legacy_nearest(m,1),"real dismissal updates both lists immediately")
	var restored:Dictionary=m.discipline_snapshot()
	m.reset_match_discipline()
	check(roster_exact(m) and m.active_team_count(1)==11,"real match reset restores all players")
	m.restore_discipline(restored)
	check(roster_exact(m) and m.active_team_count(1)==10 and m.nearest(1)==legacy_nearest(m,1),"actual resume restores dismissed roster without reactivation")
	m.reset_match_discipline()
	# Repeated actual trajectory in a crowded area. Keep the same exact
	# sample arrays, players, velocities, scores and alternating order.
	m.ball.position=Vector3(2.2,0.15,-4.5)
	var p:CharacterBody3D=m.players[4]
	for i in m.players.size():
		var q:CharacterBody3D=m.players[i]
		q.position=Vector3(sin(i*0.7)*10.0,0.02,cos(i*1.2)*11.0)
		q.velocity=Vector3(sin(i*1.4)*3.0,0,cos(i*0.7)*3.5)
		q.stamina=0.45+0.02*i
	var routes:Array[Dictionary]=[]
	for j in 40:
		routes.append(Flight.forecast(m.ball.position,Vector3(-3.8+float(j)*0.2,4.0+sin(j),-7.0-cos(j)*6.0),0.5))
	var old_us:Array[int]=[]
	var new_us:Array[int]=[]
	var sums_equal:=true
	for round_no in 5:
		var sums:Array[float]=[]
		for order in 2:
			var optimized:bool=(order==0)==(round_no%2==0)
			var sum:=0.0
			var start:=Time.get_ticks_usec()
			for i in 400:
				var route:Dictionary=routes[i%40]
				sum+=float(m.aerial_delivery_risk(p,route)) if optimized else legacy_aerial(m,p,route)
			var elapsed:=Time.get_ticks_usec()-start
			if optimized:new_us.append(elapsed)
			else:old_us.append(elapsed)
			sums.append(sum)
		sums_equal=sums_equal and sums[0]==sums[1]
	old_us.sort()
	new_us.sort()
	check(sums_equal,"five paired 400-flight risk rounds preserve exact accumulated values")
	print("MOBILE_PERFORMANCE_250_AERIAL ",JSON.stringify({"host_cpu":true,"phone":false,"forecasts_per_round":400,"old_us":old_us,"new_us":new_us,"old_median_us":old_us[2],"new_median_us":new_us[2]}))
	old_us.clear()
	new_us.clear()
	sums_equal=true
	for round_no in 5:
		var sums:Array[float]=[]
		for order in 2:
			var optimized:bool=(order==0)==(round_no%2==0)
			var sum:=0.0
			var start:=Time.get_ticks_usec()
			for i in 10000:
				var point:=Vector3(sin(i*0.013)*32.0,0,cos(i*0.032)*50.0)
				var team:=i%2
				if optimized: sum+=float(m.clearance(point,team))+float(m.offside_line(team))+float(m.nearest(team).jersey_number)
				else: sum+=legacy_clearance(m,point,team)+legacy_offside(m,team)+float(legacy_nearest(m,team).jersey_number)
			var elapsed:=Time.get_ticks_usec()-start
			if optimized:new_us.append(elapsed)
			else:old_us.append(elapsed)
			sums.append(sum)
		sums_equal=sums_equal and sums[0]==sums[1]
	old_us.sort()
	new_us.sort()
	check(sums_equal,"five paired 10000 live side-query rounds exactly match")
	print("MOBILE_PERFORMANCE_250_SIDE ",JSON.stringify({"host_cpu":true,"phone":false,"query_triplets":10000,"old_us":old_us,"new_us":new_us,"old_median_us":old_us[2],"new_median_us":new_us[2]}))
	m.queue_free()
	await process_frame
	print("MOBILE_PERFORMANCE_250 %d/%d"%[checks-errors,checks])
	quit(errors)
