extends RefCounted
## One compact ledger of completed league fixtures per tracked season.
## Never retrospectively invent personal results for a pre-ledger save.
const League=preload("res://scripts/league.gd")
const Role=preload("res://scripts/career_role.gd")
const ARCHIVE_LIMIT:=32 # enough for every season from age 16 through retirement
const GRADE_TARGETS:={"ST":6.7,"LW":6.6,"RW":6.6,"CM":6.6,"DM":6.5,"LB":6.5,"RB":6.5,"CB":6.5,"GK":6.4,"CAM":6.7,"SS":6.7,"LCM":6.6,"RCM":6.6,"LM":6.6,"RM":6.6,"LWB":6.5,"RWB":6.5}

static func number(value:Variant)->bool:
	return (value is int or value is float) and is_finite(float(value))

static func new_tracker(club:String,season:int,role:String,start_week:int=1)->Dictionary:
	if club.is_empty() or season<1 or role not in Role.ROLES or start_week<1 or start_week>League.WEEKS: return {}
	return {"club":club,"season":season,"role":role,"start_week":start_week,"entries":[]}

static func clean_entry(raw:Variant)->Dictionary:
	if not raw is Dictionary: return {}
	for key in ["week","seconds","grade","position"]:
		if not number(raw.get(key,null)): return {}
	var week:=int(raw.week)
	var role:=str(raw.get("role",""))
	var kind:=str(raw.get("kind",""))
	var seconds:=float(raw.seconds)
	var grade:=float(raw.grade)
	var position:=int(raw.position)
	if week<1 or week>League.WEEKS or role not in Role.ROLES or kind not in ["starter","bench","rest","reserve_skip","forfeit"]: return {}
	if seconds<0 or seconds>2400.0 or grade<0 or grade>10 or position< -1 or position>100: return {}
	if kind in ["rest","reserve_skip","forfeit"] and seconds>0.0: return {}
	# A short cameo/unused bench has no meaningful comparative form sample.
	var rated:=seconds>=25.0 and grade>=3.0
	var measured:bool=rated and position>=0 and raw.get("measured",false)==true
	return {"week":week,"role":role,"kind":kind,"seconds":snappedf(seconds,0.01),"grade":snappedf(grade,0.1) if rated else 0.0,"position":position if measured else -1,"measured":measured,"passed":measured and raw.get("passed",false)==true}

static func clean_tracker(raw:Dictionary,club:String,season:int,round_played:int)->Dictionary:
	if raw.is_empty() or raw.get("club","")!=club or not number(raw.get("season",null)) or int(raw.season)!=season or not number(raw.get("start_week",null)) or not (raw.get("entries",null) is Array): return {}
	var tracker:=new_tracker(club,season,str(raw.get("role","")),int(raw.start_week))
	if tracker.is_empty() or int(tracker.start_week)>round_played+1: return {}
	var seen:Dictionary={}
	for item in raw.entries.slice(0,League.WEEKS*2):
		var entry:=clean_entry(item)
		if entry.is_empty() or int(entry.week)<int(tracker.start_week) or int(entry.week)>round_played or seen.has(entry.week): continue
		seen[entry.week]=true
		tracker.entries.append(entry)
	tracker.entries.sort_custom(func(a,b):return int(a.week)<int(b.week))
	return tracker

static func tracker_for(state:Dictionary,role:String)->Dictionary:
	var league:Dictionary=state.get("league",{})
	var tracker:=clean_tracker(state.get("season_journey",{}),str(state.get("club","")),int(league.get("season",0)),int(league.get("round",0)))
	if not tracker.is_empty(): return tracker
	return {} if league.get("finished",false) else new_tracker(str(state.get("club","")),int(league.get("season",0)),role,int(league.get("round",0))+1)

static func targets(tracker:Dictionary)->Dictionary:
	if tracker.is_empty(): return {}
	var remaining:=League.WEEKS-int(tracker.start_week)+1
	var assignment:=Role.assignment(str(tracker.role))
	return {"appearances":maxi(1,ceili(float(remaining)*0.50)),"tasks":maxi(1,ceili(float(remaining)*0.33)),"grade":float(GRADE_TARGETS.get(tracker.role,6.5)),"metric":str(assignment.metric),"role_title":str(assignment.title)}

static func evaluate(tracker:Dictionary,finished:bool=false)->Dictionary:
	if tracker.is_empty(): return {}
	var goals:=targets(tracker)
	var appearances:=0
	var rated_count:=0
	var role_rated:=0
	var measured:=0
	var passed:=0
	var rested:=0
	var unselected:=0
	var seconds:=0.0
	var grade_sum:=0.0
	var grades:Array=[]
	for entry in tracker.entries:
		seconds+=float(entry.seconds)
		appearances+=1 if float(entry.seconds)>=1.0 else 0
		rested+=1 if entry.kind=="rest" else 0
		unselected+=1 if entry.kind=="reserve_skip" else 0
		if float(entry.grade)<3.0: continue
		rated_count+=1
		grades.append(float(entry.grade))
		if entry.role!=tracker.role: continue
		role_rated+=1
		grade_sum+=float(entry.grade)
		if entry.measured:
			measured+=1
			passed+=1 if entry.passed else 0
	var average:=snappedf(grade_sum/maxi(1,role_rated),0.1)
	var recent:=grades.slice(-3)
	var prior:=grades.slice(maxi(0,grades.size()-6),maxi(0,grades.size()-3))
	var trend:Variant=null
	if recent.size()==3 and prior.size()==3:
		var a:=0.0
		var b:=0.0
		for grade in recent: a+=float(grade)
		for grade in prior: b+=float(grade)
		trend=snappedf((a-b)/3.0,0.1)
	var qualified:=role_rated>=int(goals.appearances) and measured>=int(goals.tasks)
	var achieved:=qualified and passed>=int(goals.tasks) and average>=float(goals.grade)
	var status:="active"
	if finished:
		status="insufficient" if not qualified else ("passed" if achieved else "missed")
	return {"status":status,"goals":goals,"fixtures":tracker.entries.size(),"appearances":appearances,"rated":rated_count,"role_rated":role_rated,"position_measured":measured,"tasks_passed":passed,"average":average,"trend":trend,"rested":rested,"unselected":unselected,"minutes":seconds/60.0,"achieved":achieved}

static func record(state:Dictionary,prior_round:int,kind:String,e:Dictionary,role:String,grade:float,result:Dictionary)->void:
	if kind not in ["starter","bench","rest","reserve_skip","forfeit"] or str(state.get("stage",""))!="professional": return
	var league:Dictionary=state.get("league",{})
	var week:=int(league.get("round",0))
	if week!=prior_round+1 or week<1 or week>League.WEEKS: return
	var tracker:=clean_tracker(state.get("season_journey",{}),str(state.club),int(league.get("season",0)),week)
	if tracker.is_empty():
		tracker=new_tracker(str(state.club),int(league.get("season",0)),role,week)
	if tracker.is_empty(): return
	for entry in tracker.entries:
		if int(entry.week)==week: return
	# Recovery may not have a profile loaded; an established tracker keeps its role.
	if role not in Role.ROLES and kind in ["rest","reserve_skip","forfeit"]: role=str(tracker.role)
	var entry:=clean_entry({"week":week,"role":role,"kind":kind,"seconds":float(e.get("seconds",0.0)),"grade":grade,"position":int(result.get("position",-1)),"measured":bool(result.get("measured",false)),"passed":bool(result.get("passed",false))})
	if entry.is_empty(): return
	tracker.entries.append(entry)
	state.season_journey=tracker

static func clean_archive(raw:Array)->Array:
	var out:Array=[]
	var seen:Dictionary={}
	for item in raw.slice(-ARCHIVE_LIMIT*2):
		if not item is Dictionary or not number(item.get("season",null)): continue
		var tracker:=clean_tracker(item,str(item.get("club","")),int(item.season),League.WEEKS)
		if tracker.is_empty() or tracker.entries.is_empty(): continue
		var key:="%d:%s"%[tracker.season,tracker.club]
		if seen.has(key): continue
		seen[key]=true
		out.append(tracker)
	return out.slice(-ARCHIVE_LIMIT)

static func archive_finished(state:Dictionary)->void:
	var league:Dictionary=state.get("league",{})
	if not league.get("finished",false): return
	var tracker:=clean_tracker(state.get("season_journey",{}),str(state.get("club","")),int(league.get("season",0)),League.WEEKS)
	if tracker.is_empty() or tracker.entries.is_empty(): return
	var archive:=clean_archive(state.get("season_journey_archive",[]))
	archive.append(tracker)
	state.season_journey_archive=clean_archive(archive)
