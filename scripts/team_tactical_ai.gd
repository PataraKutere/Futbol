extends RefCounted
## Runtime-only tactical coordinator. Nothing here changes ball physics,
## player ownership, refereeing, saved career fields or human input.

static func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0,v.z)

static func policy(base:Dictionary, goal_margin:int, elapsed_fraction:float)->Dictionary:
	if elapsed_fraction<0.60 or goal_margin==0:
		return base
	var urgency:=smoothstep(0.60,0.92,elapsed_fraction)
	var chasing:=goal_margin<0
	var result:=base.duplicate()
	result.depth=float(base.depth)+(2.6 if chasing else -2.5)*urgency
	result.screen=clampf(float(base.screen)+(-0.85 if chasing else 0.85)*urgency,2.8,7.5)
	result.tempo=float(base.tempo)*(1.0+(-0.12 if chasing else 0.10)*urgency)
	result.risk=float(base.risk)*(1.0+(-0.10 if chasing else 0.10)*urgency)
	return result

static func defensive_anchor(p:CharacterBody3D, b:Vector3, side:float, shape:Dictionary)->Vector3:
	return Vector3(p.home.x*0.88+b.x*0.18,0,b.z*0.58-side*absf(p.home.z)*0.59+side*float(shape.depth))

static func pressing_score(p:CharacterBody3D, b:Vector3, side:float)->float:
	var delta:=flat(b-p.position)
	# Distance remains dominant. Prefer a fresh, goal-side player if two
	# candidates arrive almost together; keep the actual nearest if far ahead.
	var fatigue:=maxf(0.0,0.48-p.stamina)*3.5
	var wrong_side:=clampf((p.position.z-b.z)*side,0.0,4.0)*0.18
	return delta.length()+fatigue+wrong_side

static func mark_assignments(players:Array[CharacterBody3D], team:int, carrier:CharacterBody3D, user:CharacterBody3D, presser:CharacterBody3D, screen:CharacterBody3D, b:Vector3, shape:Dictionary)->Dictionary:
	var side:float=-1.0 if team==0 else 1.0
	var pairs:Array[Dictionary]=[]
	for p in players:
		if p.team!=team or p==user or p==presser or p==screen or p.is_keeper: continue
		var anchor:=defensive_anchor(p,b,side,shape)
		for q in players:
			if q.team==team or q==carrier or q.is_keeper: continue
			var gap:=flat(q.position-anchor).length()
			if gap>=9.0: continue
			var threat:=clampf(-q.position.z*side/45.0,0.0,1.0)
			pairs.append({"defender":p,"opponent":q,"cost":gap-threat*1.1})
	pairs.sort_custom(func(a,b_pair):return float(a.cost)<float(b_pair.cost))
	var assigned:Dictionary={}
	var used:Dictionary={}
	for pair in pairs:
		if assigned.has(pair.defender) or used.has(pair.opponent): continue
		assigned[pair.defender]=pair.opponent
		used[pair.opponent]=true
	return assigned

static func lane_score(target:Vector3,p:CharacterBody3D,carrier:CharacterBody3D,players:Array[CharacterBody3D])->float:
	var open:=8.0
	var spacing:=8.0
	var lane:=5.0
	var origin:=flat(carrier.position)
	var path:=target-origin
	var length_squared:=maxf(0.01,path.length_squared())
	for q in players:
		if q==p or q==carrier: continue
		var projected:=flat(q.position+q.velocity*0.24)
		if q.team==p.team:
			if not q.is_keeper: spacing=minf(spacing,projected.distance_to(target))
		else:
			open=minf(open,projected.distance_to(target))
			var t:=clampf((projected-origin).dot(path)/length_squared,0.0,1.0)
			if t>0.12 and t<0.92:
				lane=minf(lane,projected.distance_to(origin+path*t))
	return minf(open,5.0)*1.1+minf(spacing,4.0)*0.65+minf(lane,3.0)*0.9

static func support_target(base:Vector3,p:CharacterBody3D,carrier:CharacterBody3D,players:Array[CharacterBody3D], line:float, side:float)->Vector3:
	var depth:=absf(p.home.z)
	if depth>=27.0: return base # retain rest defence
	var legal:=maxf(0.0,line)-0.35
	var safe:=base
	# The runner can recover behind the legal release line, without moving
	# the athlete instantly or changing the referee's release snapshot.
	safe.z=side*minf(safe.z*side,legal)
	var best:=safe
	var best_score:=lane_score(safe,p,carrier,players)+0.85
	var wing:=signf(p.home.x)
	for offset in [Vector3(2.0,0,0),Vector3(-2.0,0,0),Vector3(0,0,side*1.8),Vector3(0,0,-side*1.8)]:
		var candidate:Vector3=safe+offset
		candidate.x=clampf(candidate.x,-32.7,32.7)
		if absf(p.home.x)>=20.0 and candidate.x*wing<20.0: continue
		candidate.z=side*minf(candidate.z*side,legal)
		var value:float=lane_score(candidate,p,carrier,players)-offset.length()*0.15
		if value>best_score:
			best_score=value
			best=candidate
	return best
