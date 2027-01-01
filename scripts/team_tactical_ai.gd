extends RefCounted
const GroundPass=preload("res://scripts/ground_pass_profile.gd")
const Evolution=preload("res://scripts/match_tactical_evolution.gd")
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

# Opponent style shapes the same team's instructions. A pressing rival
# requires earlier support, a low block requires width and a counter rival
# requires rest defence. Score and fitness still govern the urgency.
static func rival_policy(base:Dictionary,identity:String,rival:String,goal_margin:int,elapsed_fraction:float,fitness:float)->Dictionary:
	var result:=contextual_policy(base,identity,goal_margin,elapsed_fraction,fitness)
	var chase:float=result.chase
	var protect:float=result.protect
	result["support_radius"]=3.4
	result["outlet_forward"]=1.0+chase*3.4-protect*2.2
	result["rest_defence"]=0.0
	result["wing_spread"]=0.0
	result["defensive_width"]=1.0
	match rival:
		"PRESS":
			result.support_radius=5.2
			result.connect=float(result.connect)+1.25
			result.outlet_forward=float(result.outlet_forward)-0.75
		"LOW_BLOCK":
			result.wing_spread=1.15
			result.width=clampf(float(result.width)+0.07,0.90,1.28)
			result.outlet_forward=float(result.outlet_forward)+1.2
		"COUNTER":
			result.rest_defence=2.6-chase*0.8+protect*0.7
		"WIDE":
			result.defensive_width=1.09+protect*0.025
	return result

# Two genuine angles, selected together to avoid pointing both helpers
# toward the same grass. The first provides a recycle option; the second
# opens a forward or opposite lane. Travel and defensive role matter.
# No position snapping or ball/receiver assignment occurs here.
static func pressure_support_plan(carrier:CharacterBody3D,players:Array[CharacterBody3D],user:CharacterBody3D,line:float,side:float,shape:Dictionary,previous:Dictionary={})->Dictionary:
	var origin:=flat(carrier.position)
	var legal:=maxf(0.0,line)-0.55
	var forward:float=float(shape.get("outlet_forward",0.0))
	var selected:Dictionary={}
	var last_target:=Vector3.INF
	for phase in range(2):
		var best_score:float=-INF
		var best:CharacterBody3D
		var target:=Vector3.ZERO
		var offsets:Array[Vector3]=[Vector3(-6.0,0,-side*3.5),Vector3(6.0,0,-side*3.5),Vector3(-8.0,0,-side*1.8),Vector3(8.0,0,-side*1.8)]
		if phase==1:
			offsets.assign([Vector3(-8.0,0,side*(3.0+forward)),Vector3(8.0,0,side*(3.0+forward)),Vector3(-5.0,0,-side*6.0),Vector3(5.0,0,-side*6.0)])
		for offset in offsets:
			var candidate:=origin+offset
			candidate.x=clampf(candidate.x,-32.6,32.6)
			candidate.z=clampf(side*minf(candidate.z*side,legal),-49.5,49.5)
			var delta:=candidate-origin
			# At a boundary the clamp cannot collapse the two lanes into one.
			if delta.length()<4.0: continue
			if last_target.is_finite() and (candidate.distance_to(last_target)<5.0 or delta.normalized().dot((last_target-origin).normalized())>0.62): continue
			var geometry:Array=[]
			for p in players:
				if p==carrier or p==user or p.team!=carrier.team or p.is_keeper or selected.has(p): continue
				if p.stamina<0.20 or p.discipline_dismissed or p.slide_time>0.0 or p.slide_recovery>0.0: continue
				var deep:=absf(p.home.z)>=27.0
				# A centre-back/remote fullback is not an attacking triangle.
				if deep and (absf(p.home.x)<20.0 or signf(p.home.x)!=signf(origin.x) or phase==1): continue
				var travel:=flat(p.position-candidate).length()
				if travel>16.0 or flat(p.position-origin).length()>19.0: continue
				if geometry.is_empty(): geometry=shared_lane_geometry(candidate,carrier,players)
				var value:float=shared_lane_score(geometry,p)-travel*0.32+(p.stamina-0.5)*0.65
				if deep: value-=1.3
				if phase==1: value+=delta.z*side*(0.10+float(shape.get("chase",0.0))*0.18)
				# Keep a still-useful route instead of swapping runners every refresh.
				if previous.has(p) and Vector3(previous[p]).distance_to(candidate)<3.0: value+=0.80
				if value>best_score:
					best_score=value
					best=p
					target=candidate
		if not is_instance_valid(best): break
		selected[best]=target
		last_target=target
	return selected

static func pressure_trigger(backward_alignment:float,ball_gap:float,carrier_speed:float,depth:float)->bool:
	# Bad touch, slow reception or backward-facing build-up gives the press
	# something real to attack. Don't chase blindly into the carrier's back.
	return ball_gap>0.82 or carrier_speed<1.25 or (depth>0.0 and backward_alignment>0.25)

# Read-only prediction of a running AI teammate. The actual committed
# station is a stopping bound, not an order to turn the receiving player.
# Unaligned/stale plans never replace measured velocity.
static func committed_run_route(start:Vector3,velocity:Vector3,route:Vector3,space:Vector3)->bool:
	if not route.is_finite(): return false
	var remaining:=flat(route-start)
	var movement:=flat(velocity)
	if movement.length()<1.35 or remaining.length()<0.18 or remaining.length()>12.0: return false
	if movement.normalized().dot(remaining.normalized())<0.90: return false
	return space.length()<0.10 or flat(space).normalized().dot(remaining.normalized())>0.65

static func committed_run_offset(start:Vector3,velocity:Vector3,route:Vector3,desired:Vector3)->Vector3:
	# Limit the *existing* velocity ray to the waypoint's projection.
	# This prevents a large speculative lead past a player about to brake,
	# while still respecting his movement when the station is far away.
	var along:Vector3=flat(velocity).normalized()
	var limit:=maxf(0.0,flat(route-start).dot(along))
	if desired.dot(along)<=limit: return desired
	return desired-along*(desired.dot(along)-limit)

static func running_outlet_bonus(velocity:Vector3,lead:Vector3,side:float,risk:float,space:float,margin:float,urgency:float=0.0)->float:
	if risk>=0.38 or space<2.8 or margin<0.0 or lead.length()<0.45: return 0.0
	var moving:=flat(velocity)
	var run:=flat(lead)
	if moving.length()<1.5 or moving.normalized().dot(run.normalized())<0.85: return 0.0
	# Reward an open receiver moving into rather than away from the play.
	# The small addend cannot bypass the lane, offside or reach gates.
	var progress:=smoothstep(0.7,3.8,moving.z*side)
	return (0.65+progress*(0.65+clampf(urgency,0.0,1.0)*0.45))*smoothstep(1.5,4.5,moving.length())*(1.0-risk)

static func contextual_pass_preference(policy_values:Dictionary,distance:float,gain:float,risk:float,space:float)->float:
	if risk>0.55: return 0.0
	var progressive:float=float(policy_values.get("progress_preference",0.0))*clampf(gain,-5.0,16.0)
	var safe:float=float(policy_values.get("safe_preference",0.0)) if distance>=4.0 and distance<=15.0 and space>2.8 and risk<0.32 and gain>=-6.0 else 0.0
	return progressive+safe

static func defensive_anchor(p:CharacterBody3D, b:Vector3, side:float, shape:Dictionary)->Vector3:
	var anchor:=Vector3(p.home.x*0.88*float(shape.get("defensive_width",1.0))+b.x*0.18,0,b.z*0.58-side*absf(p.home.z)*0.59+side*float(shape.depth))
	if shape.has("formation_phase"):
		anchor+=Evolution.defence_delta(p.home,b,side,str(shape.formation_phase))
	return anchor

static func pressing_score(p:CharacterBody3D, b:Vector3, side:float)->float:
	var delta:=flat(b-p.position)
	# Distance remains dominant. Prefer a fresh, goal-side player if two
	# candidates arrive almost together; keep the actual nearest if far ahead.
	var fatigue:=maxf(0.0,0.48-p.stamina)*3.5
	var wrong_side:=clampf((p.position.z-b.z)*side,0.0,4.0)*0.18
	return delta.length()+fatigue+wrong_side

static func marking_projection(position:Vector3,velocity:Vector3,anchor:Vector3)->Vector3:
	# A nearby marker reacts to current movement; a remote marker needs
	# a slightly longer lead. Bound prediction to actual playable grass.
	var horizon:=clampf(flat(position-anchor).length()/12.0,0.12,0.55)
	var predicted:=flat(position)+flat(velocity).limit_length(8.0)*horizon
	return Vector3(clampf(predicted.x,-33.5,33.5),0.0,clampf(predicted.z,-51.5,51.5))

static func mark_assignments(players:Array[CharacterBody3D], team:int, carrier:CharacterBody3D, user:CharacterBody3D, presser:CharacterBody3D, screen:CharacterBody3D, b:Vector3, shape:Dictionary,previous:Dictionary={})->Dictionary:
	var side:float=-1.0 if team==0 else 1.0
	var pairs:Array[Dictionary]=[]
	for p in players:
		if p.team!=team or p==user or p==presser or p==screen or p.is_keeper or p.discipline_dismissed: continue
		var anchor:=defensive_anchor(p,b,side,shape)
		for q in players:
			if q.team==team or q==carrier or q.is_keeper or q.discipline_dismissed: continue
			if flat(q.position-anchor).length()>=11.0: continue
			var predicted:=marking_projection(q.position,q.velocity,anchor)
			var gap:=flat(predicted-anchor).length()
			if gap>=9.0: continue
			var threat:=clampf(-predicted.z*side/45.0,0.0,1.0)
			# A still-valid marker retains his opponent when the estimated
			# costs are virtually equal; a real new threat still wins.
			var continuity:=0.65 if previous.get(p)==q else 0.0
			pairs.append({"defender":p,"opponent":q,"cost":gap-threat*1.1-continuity})
	pairs.sort_custom(func(a,b_pair):return float(a.cost)<float(b_pair.cost))
	var assigned:Dictionary={}
	var used:Dictionary={}
	for pair in pairs:
		if assigned.has(pair.defender) or used.has(pair.opponent): continue
		assigned[pair.defender]=pair.opponent
		used[pair.opponent]=true
	return assigned

# Estimate the opponent's position when the ball reaches the closest
# point of the passing lane. Bounded extrapolation avoids long-range
# guesses and uses only live movement, not hidden future AI commands.
static func lane_projection(origin:Vector3,target:Vector3,position:Vector3,velocity:Vector3)->Vector3:
	var path:=flat(target-origin)
	var length:=path.length()
	if length<0.01: return flat(position)
	var along:=clampf(flat(position-origin).dot(path/length),0.0,length)
	var arrival:=lane_arrival(along,GroundPass.speed_for(length))
	return flat(position)+flat(velocity).limit_length(8.0)*arrival

# Forecast only the short decision horizon; the live rolling profile, not
# a universal 18 m/s assumption, determines when a defender can close.
static func lane_arrival(along:float,speed:float)->float:
	if along>=GroundPass.travel(speed,0.65): return 0.65
	return clampf(GroundPass.time_for(along,speed),0.0,0.65)

static func lane_score(target:Vector3,p:CharacterBody3D,carrier:CharacterBody3D,players:Array[CharacterBody3D])->float:
	var open:=8.0
	var spacing:=8.0
	var lane:=5.0
	var origin:=flat(carrier.position)
	var path:=target-origin
	var length_squared:=maxf(0.01,path.length_squared())
	var lane_length:=path.length()
	var lane_axis:=path/lane_length if lane_length>=0.01 else Vector3.ZERO
	var lane_speed:=GroundPass.speed_for(lane_length)
	var endpoint_time:=lane_arrival(lane_length,lane_speed)
	for q in players:
		if q==p or q==carrier or q.discipline_dismissed: continue
		var projected:=flat(q.position+q.velocity*0.24)
		if q.team==p.team:
			if not q.is_keeper: spacing=minf(spacing,projected.distance_to(target))
		else:
			# The destination is judged at ball arrival, not a fixed 0.24s
			# snapshot. Keep the present gap too: a defender standing on the
			# target cannot become safe merely by extrapolating his motion.
			var arrived:=flat(q.position)+flat(q.velocity).limit_length(8.0)*endpoint_time
			open=minf(open,minf(projected.distance_to(target),arrived.distance_to(target)))
			var lane_position:=flat(q.position)
			if lane_length>=0.01:
				var along:=clampf(flat(q.position-origin).dot(lane_axis),0.0,lane_length)
				var arrival:=lane_arrival(along,lane_speed)
				lane_position+=flat(q.velocity).limit_length(8.0)*arrival
			var t:=clampf((lane_position-origin).dot(path)/length_squared,0.0,1.0)
			if t>0.12 and t<0.92:
				lane=minf(lane,lane_position.distance_to(origin+path*t))
	return minf(open,5.0)*1.1+minf(spacing,4.0)*0.65+minf(lane,3.0)*0.9

# Every pressure-support candidate is evaluated for several receivers,
# all from the carrier's team. Opponent forecasts cannot change inside
# that pure candidate evaluation. Retain the two closest teammate
# distances so excluding the evaluated receiver is mathematically exact.
static func shared_lane_geometry(target:Vector3,carrier:CharacterBody3D,players:Array[CharacterBody3D])->Array:
	var open:=8.0
	var spacing:=8.0
	var second:=8.0
	var closest:CharacterBody3D
	var lane:=5.0
	var origin:=flat(carrier.position)
	var path:=target-origin
	var length_squared:=maxf(0.01,path.length_squared())
	var lane_length:=path.length()
	var lane_axis:=path/lane_length if lane_length>=0.01 else Vector3.ZERO
	var lane_speed:=GroundPass.speed_for(lane_length)
	var endpoint_time:=lane_arrival(lane_length,lane_speed)
	for q in players:
		if q==carrier or q.discipline_dismissed: continue
		var at:=q.position
		var velocity:=q.velocity
		var projected:=flat(at+velocity*0.24)
		if q.team==carrier.team:
			if q.is_keeper: continue
			var gap:=projected.distance_to(target)
			if gap<spacing:
				second=spacing
				spacing=gap
				closest=q
			elif gap<second:
				second=gap
		else:
			var drift:=flat(velocity).limit_length(8.0)
			var arrived:=flat(at)+drift*endpoint_time
			open=minf(open,minf(projected.distance_to(target),arrived.distance_to(target)))
			var lane_position:=flat(at)
			if lane_length>=0.01:
				var along:=clampf(flat(at-origin).dot(lane_axis),0.0,lane_length)
				var arrival:=lane_arrival(along,lane_speed)
				lane_position+=drift*arrival
			var t:=clampf((lane_position-origin).dot(path)/length_squared,0.0,1.0)
			if t>0.12 and t<0.92:
				lane=minf(lane,lane_position.distance_to(origin+path*t))
	return [open,spacing,second,closest,lane]

static func shared_lane_score(geometry:Array,receiver:CharacterBody3D)->float:
	var spacing:float=geometry[2] if geometry[3]==receiver else geometry[1]
	# Keep the original addition order and exact weights; no AI tuning.
	return minf(float(geometry[0]),5.0)*1.1+minf(spacing,4.0)*0.65+minf(float(geometry[4]),3.0)*0.9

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
