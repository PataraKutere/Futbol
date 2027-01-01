extends RefCounted
## Two-player role exchange in an existing open lane. It never changes
## formation homes, ownership, ball trajectory or manual controls.
const TeamAI=preload("res://scripts/team_tactical_ai.gd")
static func eligible(p:CharacterBody3D,carrier:CharacterBody3D,excluded:Dictionary)->bool:
	return p!=carrier and p.team==carrier.team and not p.is_keeper and not p.discipline_dismissed and not excluded.has(p) and p.stamina>0.34 and p.slide_time<=0.0 and p.slide_recovery<=0.0 and absf(p.home.z)<27.0

static func plan(carrier:CharacterBody3D,roster:Array[CharacterBody3D],line:float,side:float,excluded:Dictionary)->Dictionary:
	var origin:=TeamAI.flat(carrier.position)
	var depth:=origin.z*side
	var flank:=signf(origin.x)
	if absf(origin.x)<10.0 or absf(origin.x)>27.0 or depth<0.0 or depth>28.0 or line-depth<5.0: return {}
	if carrier.facing.z*side<0.20 or flank==0.0: return {}
	var legal:=minf(43.5,line-0.85)
	var best:=-INF
	var result:Dictionary={}
	for wing in roster:
		if not eligible(wing,carrier,excluded) or absf(wing.home.x)<18.0 or wing.home.x*flank<0.0 or wing.position.x*flank<13.0: continue
		if TeamAI.flat(wing.position-origin).length()>20.0 or wing.position.z*side<depth-4.0 or wing.position.z*side>legal-1.0: continue
		var inward:=Vector3(flank*maxf(5.0,absf(wing.position.x)-7.0),0,side*minf(legal,wing.position.z*side+5.2))
		if (inward-wing.position).length()>12.0 or (inward.z-wing.position.z)*side<2.2: continue
		# The vacated wide channel is filled behind the diagonal runner by
		# a nearby interior teammate, not by a centre-back abandoning cover.
		for interior in roster:
			if interior==wing or not eligible(interior,carrier,excluded) or absf(interior.home.x)>=18.0 or interior.position.x*flank< -5.0 or absf(interior.position.x)>18.5: continue
			var overlap:=Vector3(flank*minf(30.0,maxf(absf(wing.position.x)+1.8,absf(origin.x)+3.8)),0,side*minf(legal-2.2,maxf(depth-2.0,interior.position.z*side+2.0)))
			var travel:=TeamAI.flat(interior.position-overlap).length()
			if travel>13.5 or TeamAI.flat(interior.position-origin).length()>19.0 or overlap.distance_to(inward)<8.0 or absf(overlap.x-interior.position.x)<4.0: continue
			# Both destinations must be genuine useful passing angles. A
			# defender standing in either channel invalidates that pair.
			var inward_gap:=8.0
			var overlap_gap:=8.0
			for rival in roster:
				if rival.team==carrier.team or rival.is_keeper or rival.discipline_dismissed: continue
				var predicted:=TeamAI.flat(rival.position+rival.velocity*0.25)
				inward_gap=minf(inward_gap,predicted.distance_to(inward))
				overlap_gap=minf(overlap_gap,predicted.distance_to(overlap))
			if minf(inward_gap,overlap_gap)<2.55: continue
			var value:=TeamAI.lane_score(inward,wing,carrier,roster)+TeamAI.lane_score(overlap,interior,carrier,roster)-travel*0.30-TeamAI.flat(inward-wing.position).length()*0.22
			if value>best:
				best=value
				result={wing:inward,interior:overlap}
	return result

## Defensive cover uses an attainable forward-lane screen and leaves the
## other defenders assigned to distinct opponents in the normal block.
static func screen(carrier:CharacterBody3D,roster:Array[CharacterBody3D],presser:CharacterBody3D,manuals:Dictionary,shape:Dictionary,previous:Dictionary={})->Dictionary:
	var origin:=TeamAI.flat(carrier.position)
	var defending:int=1-carrier.team
	var goal:=Vector3(0,0,-52.5 if carrier.team==0 else 52.5)
	var axis:=TeamAI.flat(goal-origin).normalized()
	if axis.length()<0.5: return {}
	var lateral:=axis.cross(Vector3.UP).normalized()
	var threat:CharacterBody3D
	var best_threat:=-INF
	for q in roster:
		if q==carrier or q.team!=carrier.team or q.is_keeper or q.discipline_dismissed: continue
		var offset:=TeamAI.flat(q.position+q.velocity*0.28)-origin
		if offset.length()<5.0 or offset.length()>20.0 or offset.dot(axis)<1.5: continue
		var value:=offset.dot(axis)*0.60-offset.length()*0.16-absf(offset.dot(lateral))*0.1
		if value>best_threat:
			best_threat=value
			threat=q
	var distance:=clampf(float(shape.get("screen",5.0)),3.5,7.0)
	var lane:=axis*distance
	if is_instance_valid(threat):
		var projected:=TeamAI.flat(threat.position+threat.velocity*0.25)-origin
		var angle:=axis.lerp(projected.normalized(),0.50).normalized()
		lane=angle*distance
	var point:=origin+lane
	point.x=clampf(point.x,-31.0,31.0)
	point.z=clampf(point.z,-50.0,50.0)
	if point.distance_to(origin)<2.8: return {}
	var defender:CharacterBody3D
	var best:=INF
	for p in roster:
		if p.team!=defending or p==presser or manuals.has(p) or p.is_keeper or p.discipline_dismissed or p.stamina<0.22 or p.slide_time>0.0 or p.slide_recovery>0.0: continue
		var offset:=TeamAI.flat(p.position)-origin
		var travel:=TeamAI.flat(p.position-point).length()
		if travel>12.5 or offset.dot(axis)< -0.5: continue
		var continuity:=0.75 if previous.get("actor")==p and Vector3(previous.get("point",Vector3.INF)).distance_to(point)<2.0 else 0.0
		var cost:=travel+maxf(0.0,0.42-p.stamina)*3.0+maxf(0.0,-offset.dot(axis))*1.2-continuity
		if cost<best:
			best=cost
			defender=p
	if not is_instance_valid(defender): return {}
	return {"actor":defender,"point":point,"threat":threat}
