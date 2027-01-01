extends RefCounted
# A modeled positional depth chart, not claims about real club players.
# Each observation belongs to a completed fixture, including an unused bench.
const Profile=preload("res://scripts/profile.gd")
const LIMIT:=12
const DEPTH={"marmara":56,"bogaz":59,"liman":63,"kayisdagi":53,"atasehir":54,"giresun":59,"anadolu":65,"birlik":72,"zirve":77}
const NEED={"marmara":["CM","CB"],"bogaz":["LW","RB"],"liman":["ST","DM"],"kayisdagi":["ST","LB"],"atasehir":["RW","CB"],"giresun":["DM","GK"],"anadolu":["LW","DM"],"birlik":["ST","LB"],"zirve":["RW","CB"]}
static func clean(raw:Array)->Array:
	var out:Array=[]
	for item in raw.slice(-LIMIT):
		if not item is Dictionary: continue
		var role:=str(item.get("role",""))
		var kind:=str(item.get("kind",""))
		if role not in Profile.ROLES or kind not in ["starter","bench","reserve","club_cup"]: continue
		var seconds=item.get("seconds",null)
		var grade=item.get("grade",null)
		var points=item.get("points",null)
		if not (seconds is float or seconds is int) or not (grade is float or grade is int) or not (points is float or points is int): continue
		if not is_finite(float(seconds)) or not is_finite(float(grade)) or not is_finite(float(points)): continue
		out.append({"role":role,"kind":kind,"seconds":snappedf(clampf(float(seconds),0,2400),0.01),"grade":snappedf(clampf(float(grade),0,10),0.1),"points":clampi(int(points),0,100),"measured":bool(item.get("measured",false))})
	return out

static func record(state:Dictionary,kind:String,role:String,e:Dictionary,grade:float,role_result:Dictionary)->void:
	if kind not in ["starter","bench","reserve","club_cup"]: return
	var history:=clean(state.get("selection_history",[]))
	# Legacy data has no spatial sampling; never invent historical position scores.
	if history.is_empty() and float(e.get("position_seconds",0.0))<=0.0: return
	var seconds:=float(e.get("seconds",0))
	history.append({"role":role,"kind":kind,"seconds":seconds,"grade":grade,"points":int(role_result.get("points",0)),"measured":bool(role_result.get("measured",false))})
	state.selection_history=clean(history)

static func evidence(state:Dictionary,role:String,include_reserves:bool=true)->Dictionary:
	var observations:Array=clean(state.get("selection_history",[])).filter(func(item):return item.role==role and (include_reserves or item.kind!="reserve"))
	observations=observations.slice(-6)
	var grade_sum:=0.0
	var weighted_points:=0.0
	var minutes:=0.0
	var appearances:=0
	var starts:=0
	var measured:=0
	var weight:=0.0
	for event in observations:
		if event.seconds<25: continue
		appearances+=1
		starts+=1 if event.kind=="starter" else 0
		minutes+=float(event.seconds)/60.0
		var w:=clampf(float(event.seconds)/180.0,0.15,1.0)
		grade_sum+=float(event.grade)*w
		weight+=w
		if event.measured:
			weighted_points+=float(event.points)
			measured+=1
	return {"fixtures":observations.size(),"appearances":appearances,"starts":starts,"minutes":minutes,"grade":grade_sum/maxf(weight,0.001),"points":roundi(weighted_points/maxi(1,measured)),"measured":measured}

const EXTRA_NEED:={"marmara":["LCM","RCM"],"bogaz":["CAM","RM"],"liman":["SS","LWB"],"kayisdagi":["SS","LWB"],"atasehir":["CAM","RM"],"giresun":["RCM","RWB"],"anadolu":["LM","LCM"],"birlik":["CAM","SS"],"zirve":["RM","RWB"]}
static func needs_role(club:String,role:String)->bool:
	return role in NEED.get(club,[]) or role in EXTRA_NEED.get(club,[])
static func depth_target(club:String,role:String)->int:
	return int(DEPTH.get(club,63))+(3 if role in ["ST","GK"] else (2 if role in ["CAM","SS"] else 0))-(4 if needs_role(club,role) else 0)

static func lineup(state:Dictionary,role:String,legacy_starter:bool)->Dictionary:
	var form:=evidence(state,role,true)
	var trust:=int(state.get("trust",45))
	var required:=depth_target(str(state.get("club","")),role)
	var score:=roundi(float(trust)*0.45+form.grade*10.0*0.30+float(form.points)*0.25)
	var ready:bool=form.fixtures>=3 or (form.fixtures==0 and not clean(state.get("selection_history",[])).is_empty())
	var starter:bool=legacy_starter
	if ready:
		starter=trust>=58 and form.appearances>=2 and form.minutes>=4.0 and form.measured>=2 and form.grade>=6.1 and score>=required
	var rank:=1 if starter else (2 if trust>=30 else 3)
	return {"form":form,"score":score if ready else trust,"required":required if ready else 65,"ready":ready,"starter":starter,"rank":rank,"need":needs_role(str(state.get("club","")),role)}

static func scouting(state:Dictionary,base:Dictionary,club_id:String)->Dictionary:
	var role:=str(base.get("role","ST"))
	var form:=evidence(state,role,false)
	var need:bool=needs_role(club_id,role)
	var age:=int(base.get("age",16))+maxi(0,int(state.get("league",{}).get("season",1))-1)
	var target:=6.5 if club_id in ["birlik","zirve"] else 6.0
	if need: target-=0.15
	if age>=24: target+=0.15
	var eligible:bool=clean(state.get("selection_history",[])).is_empty() or (form.appearances>=3 and form.minutes>=6.0 and form.grade>=target and form.measured>=2 and form.points>=depth_target(club_id,role)-9)
	return {"eligible":eligible,"form":form,"need":need,"age":age,"target":target}

static func national(state:Dictionary,base:Dictionary,gen:int,average:float)->Dictionary:
	var role:=str(base.get("role","ST"))
	var form:=evidence(state,role,false)
	var legacy:bool=clean(state.get("selection_history",[])).is_empty()
	var score:=roundi(float(state.get("trust",0))*0.25+float(gen)*0.30+form.grade*10.0*0.30+float(form.points)*0.15)
	var rank_target:=72 if role in ["ST","GK","CAM","SS"] else 69
	var eligible:bool=gen>=64 and int(state.get("trust",0))>=65 and average>=6.7 and (legacy or (form.appearances>=3 and form.minutes>=6.0 and form.measured>=2 and form.grade>=6.7 and score>=rank_target))
	return {"eligible":eligible,"form":form,"score":score,"target":rank_target,"legacy":legacy,"rank":1 if eligible else (2 if score>=rank_target-7 else 3)}
