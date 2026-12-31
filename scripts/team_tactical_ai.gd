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

# Match context shapes the coach's instruction, not the player's ability.
# Urgency is gradual and fatigue reins in unsustainable pressing. Identity
# remains stable in the save; these values are runtime-only.
static func contextual_policy(base:Dictionary,identity:String,goal_margin:int,elapsed_fraction:float,fitness:float)->Dictionary:
	var result:=policy(base,goal_margin,elapsed_fraction).duplicate()
	var chasing:=smoothstep(0.40,0.88,elapsed_fraction) if goal_margin<0 else 0.0
	var protecting:=smoothstep(0.48,0.92,elapsed_fraction) if goal_margin>0 else 0.0
	var energy:=smoothstep(0.28,0.68,fitness)
	var fresh_press:=energy*(1.0 if identity=="PRESS" else (0.60 if identity=="COUNTER" else 0.45))
	var tired:=1.0-energy
	result["chase"]=chasing
	result["protect"]=protecting
	result["fitness"]=fitness
	result["press_drive"]=clampf(fresh_press+chasing*0.28*energy-protecting*0.22,0.0,1.0)
	result["press_min_stamina"]=clampf(0.20+tired*0.22+protecting*0.10,0.20,0.54)
	result["advance_run"]=chasing*2.2-protecting*1.5-(tired*1.0 if identity=="PRESS" else 0.0)
	result["connect"]=0.80 if identity=="SHORT_PASS" else 0.0
	result.connect=float(result.connect)+protecting*1.4
	result["progress_preference"]=chasing*0.24-protecting*0.16
	result["safe_preference"]=protecting*1.4
	# In a tired press leave a real safety screen rather than spending all
	# stamina chasing a covered ball. Compact leading teams retain depth.
	result.depth=float(result.depth)-tired*(2.4 if identity=="PRESS" else 0.75)-protecting*0.85
	result.screen=clampf(float(result.screen)+tired*(1.5 if identity=="PRESS" else 0.65)+protecting*0.40,2.8,7.5)
	result.mark=clampf(float(result.mark)-tired*0.06-protecting*0.06+chasing*0.05,0.18,0.55)
	result.tempo=float(result.tempo)*(1.0+tired*0.06-protecting*0.04)
	return result

static func pressure_trigger(backward_alignment:float,ball_gap:float,carrier_speed:float,depth:float)->bool:
	# Bad touch, slow reception or backward-facing build-up gives the press
	# something real to attack. Don't chase blindly into the carrier's back.
	return ball_gap>0.82 or carrier_speed<1.25 or (depth>0.0 and backward_alignment>0.25)

static func contextual_pass_preference(policy_values:Dictionary,distance:float,gain:float,risk:float,space:float)->float:
	if risk>0.55: return 0.0
	var progressive:float=float(policy_values.get("progress_preference",0.0))*clampf(gain,-5.0,16.0)
	var safe:float=float(policy_values.get("safe_preference",0.0)) if distance>=4.0 and distance<=15.0 and space>2.8 and risk<0.32 and gain>=-6.0 else 0.0
	return progressive+safe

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

# A club's tactical identity is data, not match RNG or the user's coach
# relationship. This gives the same club an identifiable style next season.
const CLUB_IDENTITY:Dictionary={
	"marmara":"BALANCED","bogaz":"SHORT_PASS","liman":"PRESS",
	"anadolu":"SHORT_PASS","birlik":"COUNTER","zirve":"PRESS",
	"yildirim":"PRESS","marti":"COUNTER","hisar":"LOW_BLOCK",
	"ova":"SHORT_PASS","sahil":"WIDE","tepe":"PRESS","demir":"COUNTER",
	"Türkiye":"BALANCED","Almanya":"PRESS","Fransa":"COUNTER",
	"İngiltere":"PRESS","İspanya":"SHORT_PASS","İtalya":"LOW_BLOCK",
	"Portekiz":"COUNTER","Hollanda":"WIDE","Brezilya":"SHORT_PASS","Arjantin":"COUNTER"
}

static func identity_for(club:String)->String:
	return str(CLUB_IDENTITY.get(club,"BALANCED"))

static func identity_label(identity:String)->String:
	match identity:
		"PRESS": return "Yüksek pres"
		"COUNTER": return "Kontra atak"
		"SHORT_PASS": return "Kısa pas"
		"LOW_BLOCK": return "Alçak blok"
		"WIDE": return "Geniş oyun"
		_: return "Dengeli"

# These are preference terms, never exemptions to legal/risk/arrival gates.
static func passing_preference(identity:String,distance:float,gain:float,risk:float,transition:bool)->float:
	match identity:
		"SHORT_PASS":
			return (3.8 if distance>=4.0 and distance<=14.0 and risk<0.45 else -maxf(0.0,distance-16.0)*0.22)+(0.65 if gain>1.0 else 0.0)
		"COUNTER":
			return clampf(gain,-5.0,17.0)*(0.50 if transition else 0.14) if risk<0.62 else 0.0
		"PRESS":
			return 1.25 if gain>=3.0 and risk<0.48 else 0.0
		_: return 0.0

# A give-and-go runner creates a new forward angle; he cannot be steered
# behind an illegal release line. Only a normal drive command uses this.
static func wall_run_target(runner:CharacterBody3D,partner:CharacterBody3D,players:Array[CharacterBody3D],line:float,side:float)->Vector3:
	var origin:=flat(runner.position)
	var legal:=maxf(0.0,line)-0.45
	var separation:=flat(runner.position-partner.position)
	var flank:=signf(separation.x) if absf(separation.x)>0.3 else signf(runner.home.x)
	if absf(flank)<0.1: flank=1.0
	var best:=origin
	var score:float=-INF
	for offset in [Vector3(flank*2.7,0,side*5.0),Vector3(-flank*1.7,0,side*4.0),Vector3(flank*4.0,0,side*2.5)]:
		var candidate:Vector3=origin+offset
		candidate.x=clampf(candidate.x,-32.5,32.5)
		candidate.z=side*minf(candidate.z*side,legal)
		var travel:=flat(candidate-origin)
		if travel.dot(Vector3(0,0,side))<=0.4: continue
		var value:=lane_score(candidate,runner,partner,players)+travel.z*side*0.25
		if value>score:
			best=candidate
			score=value
	return best
