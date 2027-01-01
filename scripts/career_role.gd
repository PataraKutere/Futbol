extends RefCounted
## Genuine role evidence from the controlled player's position during active
## physics ticks. The incumbent is a transparent club-level coach benchmark,
## not a fabricated log of another footballer's matches.
const WINDOW:=5
const Profile=preload("res://scripts/profile.gd")
const ROLES:=Profile.ROLES
const BENCHMARKS:={"marmara":62,"bogaz":64,"liman":67,"anadolu":69,"birlik":73,"zirve":77}

static func assignment(role:String,kind:String="starter")->Dictionary:
	var task:Dictionary={
		"ST":{"title":"Ceza sahasında tehdit ol","metric":"İsabetli şut","short":"İsabet","key":"on_target","target":2,"zone":64},
		"LW":{"title":"Sol kanadı aç ve fırsat üret","metric":"Kilit pas","short":"Kilit pas","key":"key_passes","target":2,"zone":65},
		"RW":{"title":"Sağ kanadı aç ve fırsat üret","metric":"Kilit pas","short":"Kilit pas","key":"key_passes","target":2,"zone":65},
		"CM":{"title":"Pas bağlantısını koru","metric":"Tamamlanan pas","short":"Pas","key":"pass_completed","target":5,"zone":67},
		"DM":{"title":"Savunma önünü koru","metric":"Top kazanma","short":"Top kazanma","key":"recoveries","target":3,"zone":68},
		"LB":{"title":"Sol çizgide kademe ve destek","metric":"Tamamlanan pas","short":"Pas","key":"pass_completed","target":4,"zone":66},
		"RB":{"title":"Sağ çizgide kademe ve destek","metric":"Tamamlanan pas","short":"Pas","key":"pass_completed","target":4,"zone":66},
		"CB":{"title":"Savunma hattını ve alanı koru","metric":"Top kazanma","short":"Top kazanma","key":"recoveries","target":2,"zone":70},
		"GK":{"title":"Kaleni koru, güvenli oyun kur","metric":"Kurtarış veya tamamlanan pas","short":"Kurtarış/pas","key":"keeper_action","target":3,"zone":72},
		"CAM":{"title":"Hat arasına gir, son pası hazırla","metric":"Kilit pas","short":"Kilit pas","key":"key_passes","target":2,"zone":67},
		"SS":{"title":"Santrafora yakın oyna, gol tehdidi yarat","metric":"İsabetli şut + kilit pas","short":"Şut/kilit pas","key":"forward_action","target":3,"zone":65},
		"LCM":{"title":"Sol iç koridorda bağlantıyı kur","metric":"Tamamlanan pas","short":"Pas","key":"pass_completed","target":5,"zone":67},
		"RCM":{"title":"Sağ iç koridorda bağlantıyı kur","metric":"Tamamlanan pas","short":"Pas","key":"pass_completed","target":5,"zone":67},
		"LM":{"title":"Sol çizgide topu güvenle ileri taşı","metric":"Tamamlanan pas + top kazanma","short":"Pas/top","key":"wingback_action","target":5,"zone":66},
		"RM":{"title":"Sağ çizgide topu güvenle ileri taşı","metric":"Tamamlanan pas + top kazanma","short":"Pas/top","key":"wingback_action","target":5,"zone":66},
		"LWB":{"title":"Sol çizgide hücum ve savunmayı bağla","metric":"Top kazanma + tamamlanan pas","short":"Top/pas","key":"wingback_action","target":5,"zone":68},
		"RWB":{"title":"Sağ çizgide hücum ve savunmayı bağla","metric":"Top kazanma + tamamlanan pas","short":"Top/pas","key":"wingback_action","target":5,"zone":68}
	}.get(role,{"title":"Takım oyununa katıl","metric":"Tamamlanan pas","short":"Pas","key":"pass_completed","target":4,"zone":65}).duplicate()
	if kind=="bench":
		task.target=maxi(1,ceili(float(task.target)*0.5))
		task.zone=maxi(55,int(task.zone)-5)
	return task

static func count(task:Dictionary,e:Dictionary)->int:
	if task.key=="keeper_action":
		return maxi(0,int(e.get("saves",0)))+maxi(0,int(e.get("pass_completed",0)))
	if task.key=="forward_action":
		return maxi(0,int(e.get("on_target",0)))+maxi(0,int(e.get("key_passes",0)))
	if task.key=="wingback_action":
		return maxi(0,int(e.get("recoveries",0)))+maxi(0,int(e.get("pass_completed",0)))
	return maxi(0,int(e.get(task.key,0)))

# User side is normalized by attacking direction: attack toward negative Z.
# The target translates with possession and the ball, and widens on the
# flank. An actual nearby contest or carrying the ball is legitimate play.
static func spatial_score(role:String,position:Vector3,home:Vector3,ball:Vector3,phase:int,carrying:bool=false)->float:
	var flank:float=signf(home.x)
	var anchor:=Vector3(home.x*0.65+ball.x*0.27,0.0,ball.z+8.0)
	var width:=12.0
	var depth:=15.0
	match role:
		"ST":
			anchor=Vector3(ball.x*0.33,0,clampf(ball.z+(-11.0 if phase==1 else -4.0),-47.0,23.0))
			width=15; depth=19
		"LW","RW":
			flank=-1.0 if role=="LW" else 1.0
			anchor=Vector3(flank*clampf(24.0+flank*ball.x*0.13,17.0,29.0),0,clampf(ball.z+(-8.0 if phase==1 else 2.0),-46.0,30.0))
			width=10; depth=18
		"CAM":
			anchor=Vector3(ball.x*0.35,0,clampf(ball.z+(-3.0 if phase==1 else 5.0),-39.0,29.0))
			width=13; depth=14
		"SS":
			anchor=Vector3(home.x*0.45+ball.x*0.3,0,clampf(ball.z+(-7.0 if phase==1 else 1.0),-44.0,25.0))
			width=14; depth=16
		"LCM","RCM":
			flank=-1.0 if role=="LCM" else 1.0
			anchor=Vector3(flank*11.0+ball.x*0.22,0,clampf(ball.z+(5.0 if phase==1 else 11.0),-31.0,39.0))
			width=11; depth=16
		"LM","RM":
			flank=-1.0 if role=="LM" else 1.0
			anchor=Vector3(flank*clampf(23.0+flank*ball.x*0.1,18.0,28.0),0,clampf(ball.z+(0.0 if phase==1 else 8.0),-37.0,37.0))
			width=9; depth=16
		"LWB","RWB":
			flank=-1.0 if role=="LWB" else 1.0
			anchor=Vector3(flank*clampf(25.0+flank*ball.x*0.08,21.0,29.0),0,clampf(ball.z+(5.0 if phase==1 else 11.0),-31.0,43.0))
			width=10; depth=17
		"CM":
			anchor.z=clampf(ball.z+(4.0 if phase==1 else 10.0),-32.0,38.0)
			width=16; depth=17
		"DM":
			anchor.z=clampf(ball.z+(15.0 if phase==1 else 10.0),-14.0,43.0)
			width=14; depth=16
		"CB":
			anchor.x=clampf(home.x*0.8+ball.x*0.25,-19.0,19.0)
			anchor.z=clampf(ball.z+(25.0 if phase==1 else 12.0),-1.0,47.0)
			width=13; depth=15
		"LB","RB":
			flank=-1.0 if role=="LB" else 1.0
			anchor=Vector3(flank*clampf(23.0+flank*ball.x*0.1,17.0,29.0),0,clampf(ball.z+(16.0 if phase==1 else 10.0),-24.0,44.0))
			width=12; depth=16
		"GK":
			anchor=Vector3(clampf(ball.x*0.12,-3.2,3.2),0,48.0 if phase!=1 else 44.5)
			width=5; depth=7
	var gap:=Vector2((position.x-anchor.x)/width,(position.z-anchor.z)/depth).length()
	var shape:=1.0-smoothstep(0.52,1.85,gap)
	# Cover a genuinely nearby ball challenge, not just a chase far from play.
	var ball_gap:=Vector2(position.x-ball.x,position.z-ball.z).length()
	if role!="GK" and (carrying or ball_gap<2.5):
		shape=maxf(shape,0.72 if carrying else 0.62)
	if not is_finite(shape):
		return 0.0
	return clampf(shape,0.0,1.0)

static func sample(e:Dictionary,role:String,position:Vector3,home:Vector3,ball:Vector3,phase:int,reference_delta:float,carrying:bool=false)->void:
	if reference_delta<=0.0:
		return
	e.position_seconds=float(e.get("position_seconds",0.0))+reference_delta
	e.position_score_sum=float(e.get("position_score_sum",0.0))+spatial_score(role,position,home,ball,phase,carrying)*reference_delta

static func position_rating(e:Dictionary)->int:
	var seconds:=float(e.get("position_seconds",0.0))
	if seconds<10.0:
		return -1
	return roundi(clampf(float(e.get("position_score_sum",0.0))/seconds,0.0,1.0)*100.0)

static func evaluation(e:Dictionary,role:String,kind:String,grade:float)->Dictionary:
	var task:=assignment(role,kind)
	var position:=position_rating(e)
	var actual:=count(task,e)
	var fraction:=clampf(float(actual)/int(task.target),0.0,1.0)
	var measured:=position>=0 and float(e.get("seconds",0.0))>=25.0
	var passed:=measured and actual>=int(task.target) and position>=int(task.zone)
	var points:=roundi(clampf(grade*10.0*0.6+maxi(0,position)*0.25+fraction*15.0,0.0,100.0))
	return {"role":role,"title":task.title,"metric":task.metric,"target":task.target,"actual":actual,"zone_target":task.zone,"position":position,"measured":measured,"passed":passed,"points":points}

static func clean_form(raw:Array)->Array:
	var result:Array=[]
	for item in raw.slice(-WINDOW):
		if not item is Dictionary or not str(item.get("role","")) in ROLES: continue
		var pts=item.get("points",null)
		var pos=item.get("position",null)
		if not (pts is int or pts is float) or not (pos is int or pos is float): continue
		if not is_finite(float(pts)) or not is_finite(float(pos)): continue
		result.append({"role":str(item.role),"points":clampi(int(pts),0,100),"position":clampi(int(pos),0,100),"passed":bool(item.get("passed",false))})
	return result

static func clean_season(raw:Dictionary)->Dictionary:
	var matches=raw.get("matches",0)
	if not (matches is int or matches is float): return {}
	var n:=clampi(int(matches),0,100)
	if n==0: return {}
	var points=raw.get("points_sum",0)
	var positions=raw.get("position_sum",0)
	var tasks=raw.get("tasks_passed",0)
	if not (points is int or points is float) or not (positions is int or positions is float) or not (tasks is int or tasks is float): return {}
	return {"matches":n,"points_sum":clampi(int(points),0,n*100),"position_sum":clampi(int(positions),0,n*100),"tasks_passed":clampi(int(tasks),0,n)}

static func append_result(state:Dictionary,result:Dictionary,league_match:bool)->void:
	if not bool(result.get("measured",false)): return
	var form:=clean_form(state.get("role_form",[]))
	form.append({"role":result.role,"points":result.points,"position":result.position,"passed":result.passed})
	state.role_form=form.slice(-WINDOW)
	if league_match:
		var season:=clean_season(state.get("season_role_form",{}))
		season.matches=int(season.get("matches",0))+1
		season.points_sum=int(season.get("points_sum",0))+int(result.points)
		season.position_sum=int(season.get("position_sum",0))+int(result.position)
		season.tasks_passed=int(season.get("tasks_passed",0))+(1 if result.passed else 0)
		state.season_role_form=season

static func competition(state:Dictionary,role:String="")->Dictionary:
	var form:=clean_form(state.get("role_form",[]))
	if role in ROLES:
		form=form.filter(func(item):return str(item.role)==role)
	var baseline:int=BENCHMARKS.get(state.get("club",""),65)
	baseline+=2 if role in ["ST","GK","SS"] else (1 if role in ["LW","RW","CAM"] else 0)
	var points:=0
	for entry in form: points+=int(entry.points)
	var average:=roundi(float(points)/maxi(1,form.size()))
	var trust:=int(state.get("trust",45))
	var combined:=roundi(trust*0.65+average*0.35) if form.size()>=3 else trust
	return {"samples":form.size(),"form":average,"required":baseline,"score":combined,"uses_form":form.size()>=3}

static func starter(state:Dictionary,role:String="")->bool:
	var comp:=competition(state,role)
	var trust:=int(state.get("trust",45))
	# Legacy saves retain familiar trust selection until sufficient real form.
	if not comp.uses_form: return trust>=65
	return trust>=58 and int(comp.score)>=int(comp.required) and int(comp.form)>=int(comp.required)-8

static func scouting(state:Dictionary)->Dictionary:
	var season:=clean_season(state.get("season_role_form",{}))
	var n:=int(season.get("matches",0))
	if n==0: return {"samples":0,"points":0,"position":0,"tasks":0}
	return {"samples":n,"points":roundi(float(season.points_sum)/n),"position":roundi(float(season.position_sum)/n),"tasks":int(season.tasks_passed)}

static func market_fit(state:Dictionary,club_id:String)->bool:
	var evidence:=scouting(state)
	if int(evidence.samples)<3: return true # preserve market eligibility of pre-measurement saves
	var threshold:int={"anadolu":57,"birlik":62,"zirve":67}.get(club_id,45)
	return int(evidence.points)>=threshold
