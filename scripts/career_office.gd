extends RefCounted
## Optional offline career conversations. Decisions are bounded and tied to
## real advancing league fixtures, not button counters or fabricated stats.
const Interview=preload("res://scripts/career_interview.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Management=preload("res://scripts/career_management.gd")
const GOALS:={"role":"Mevki görevini tamamla","position":"Pozisyon kalitesi en az 68/100","passing":"En az 3 pas, %75 isabet ve en fazla 2 top kaybı","creation":"En az 2 kilit pas veya 1 asist","finishing":"En az 2 isabetli şut veya 1 gol","recovery":"En az 2 top kazanma ve en fazla 1 faul"}
static func goals_for(role:String)->Array:
	var options:Array=["role","position","passing"]
	if role in ["CAM","LCM","RCM","LM","RM"]: options.append("creation")
	elif role=="SS": options.append("finishing")
	elif role in ["LWB","RWB"]: options.append("recovery")
	return options
const PRESS:={
	"team":{"title":"Takımı öne çıkar","text":"Önemli olan takımın doğru tepkiyi vermesi.","fans":1,"media":-3,"composure":1},
	"ambitious":{"title":"İddialı konuş","text":"Sahada daha büyük sorumluluk alabilirim.","fans":3,"media":3,"composure":-1},
	"focus":{"title":"Sahaya odaklan","text":"Yorumları değil, bir sonraki çalışmayı düşünüyorum.","fans":-1,"media":-1,"composure":2}
}
const HISTORY_LIMIT:=18
static func fresh()->Dictionary:
	return {"agent_stamp":"","press_stamp":"","coach":{},"coach_next":0,"coach_scope":"","history":[]}
static func scope(state:Dictionary)->String:
	return "%s:%d"%[state.get("club",""),int(state.get("league",{}).get("season",0))]
static func stamp(state:Dictionary)->String:
	return "%s:%d"%[scope(state),int(state.get("league",{}).get("round",0))]
static func clean(raw:Variant,state:Dictionary)->Dictionary:
	var o:=fresh()
	if not raw is Dictionary: return o
	var key:=stamp(state)
	for field in ["agent_stamp","press_stamp"]:
		if raw.get(field,"")==key: o[field]=key
	var history:Variant=raw.get("history",[])
	if history is Array:
		for entry in history.slice(-HISTORY_LIMIT):
			if entry is Dictionary and entry.get("kind","") in ["agent","press","coach","result"] and entry.get("stamp","") is String and str(entry.stamp).length()<=90 and entry.get("text","") is String and str(entry.text).length()<=260:
				o.history.append({"kind":entry.kind,"stamp":entry.stamp,"text":entry.text})
	if raw.get("coach_scope","")==scope(state):
		o.coach_scope=scope(state)
		if raw.get("coach_next",0) is int or raw.get("coach_next",0) is float: o.coach_next=clampi(int(raw.get("coach_next",0)),0,League.WEEKS)
	var plan:Variant=raw.get("coach",{})
	if plan is Dictionary and plan.get("scope","")==scope(state) and plan.get("goal","") in goals_for(str(plan.get("role",""))) and plan.get("role","") in Profile.ROLES:
		var valid:=true
		for field in ["start","end","played","hits"]:
			valid=valid and (plan.get(field,null) is int or plan.get(field,null) is float)
		if valid:
			var start:=int(plan.start)
			var end:=int(plan.end)
			var played:=int(plan.played)
			var hits:=int(plan.hits)
			if start>=0 and end==start+3 and end<=League.WEEKS and start<=int(state.get("league",{}).get("round",0)) and int(state.get("league",{}).get("round",0))<end and played>=0 and played<=int(state.get("league",{}).get("round",0))-start and played<=3 and hits>=0 and hits<=played and hits<2:
				o.coach={"scope":scope(state),"goal":plan.goal,"role":plan.role,"start":start,"end":end,"played":played,"hits":hits}
	return o
static func for_state(state:Dictionary)->Dictionary:
	return clean(state.get("career_office",{}),state)
static func append_entry(o:Dictionary,kind:String,state:Dictionary,text:String)->void:
	o.history.append({"kind":kind,"stamp":stamp(state),"text":text.left(260)})
	o.history=o.history.slice(-HISTORY_LIMIT)
static func can_agent(state:Dictionary)->bool:
	return state.get("stage","")=="professional" and for_state(state).agent_stamp!=stamp(state)
static func agent(state:Dictionary,expected:String,priority:String)->Dictionary:
	if expected!=stamp(state) or not can_agent(state) or priority not in Management.PRIORITIES: return {}
	var next:=state.duplicate(true)
	var o:=for_state(state)
	next.agent_priority=priority
	o.agent_stamp=expected
	append_entry(o,"agent",state,"Menajer toplantısı • Öncelik: "+Management.PRIORITY_NAMES[Management.PRIORITIES.find(priority)]+"; sözleşme veya puan değişmedi.")
	next.career_office=o
	return next
static func can_press(state:Dictionary)->bool:
	var o:=for_state(state)
	var last:Dictionary=state.get("last",{})
	var tracker:Dictionary=state.get("season_journey",{})
	var entries:Array=tracker.get("entries",[])
	var valid_entry:=not entries.is_empty() and int(entries[-1].get("week",0))==int(state.get("league",{}).get("round",0)) and float(entries[-1].get("seconds",0))>=25.0
	return state.get("stage","")=="professional" and o.press_stamp==stamp(state) and Interview.for_state(state).mode=="all" and Interview.pending(state).is_empty() and last.get("kind","") in ["starter","bench"] and float(last.get("stats",{}).get("seconds",0))>=25.0 and valid_entry
static func press_prompt(state:Dictionary)->String:
	if not can_press(state): return ""
	var last:Dictionary=state.last
	var score:Array=last.get("score",[])
	if score.size()!=2: return ""
	var form:="Galibiyetten sonra" if int(score[0])>int(score[1]) else ("Mağlubiyetin ardından" if int(score[0])<int(score[1]) else "Beraberlikten sonra")
	return "%s basın toplantısı • Skor %d-%d, maç puanın %.1f. Taraftara nasıl bir mesaj vermek istersin?"%[form,int(score[0]),int(score[1]),float(last.get("rating",0))]
static func press(state:Dictionary,expected:String,answer:String)->Dictionary:
	if expected!=stamp(state) or not can_press(state) or not PRESS.has(answer): return {}
	var next:=state.duplicate(true)
	var o:=for_state(state)
	var story:=Interview.for_state(state)
	var choice:Dictionary=PRESS[answer]
	story.fans=clampi(int(story.fans)+int(choice.fans),0,100)
	story.media=clampi(int(story.media)+int(choice.media),0,100)
	next.composure=clampi(int(next.composure)+int(choice.composure),0,100)
	next.journey_story=story
	o.press_stamp=""
	append_entry(o,"press",state,"Basın toplantısı • "+str(choice.title)+" • "+str(choice.text))
	next.career_office=o
	return next
static func can_coach(state:Dictionary)->bool:
	var o:=for_state(state)
	var week:=int(state.get("league",{}).get("round",0))
	return state.get("stage","")=="professional" and not bool(state.get("league",{}).get("finished",false)) and week<=League.WEEKS-3 and week>=int(o.coach_next) and o.coach.is_empty()
static func coach(state:Dictionary,expected:String,role:String,goal:String)->Dictionary:
	if expected!=stamp(state) or not can_coach(state) or role not in Profile.ROLES or goal not in goals_for(role): return {}
	var next:=state.duplicate(true)
	var o:=for_state(state)
	var week:=int(state.league.round)
	o.coach_scope=scope(state)
	o.coach_next=week+3
	o.coach={"scope":scope(state),"goal":goal,"role":role,"start":week,"end":week+3,"played":0,"hits":0}
	append_entry(o,"coach",state,"Forma görüşmesi • 3 lig haftasında iki başarı: "+str(GOALS[goal])+".")
	next.career_office=o
	return next
static func advance(before:Dictionary,after:Dictionary,kind:String,stats:Dictionary,role:String,role_result:Dictionary)->void:
	if before.get("stage","")!="professional" or scope(before)!=scope(after) or int(after.get("league",{}).get("round",0))!=int(before.get("league",{}).get("round",0))+1: return
	var o:=for_state(before)
	o.agent_stamp=""
	o.press_stamp=""
	var measured:=kind in ["starter","bench"] and float(stats.get("seconds",0))>=25.0
	if measured and Interview.for_state(after).mode=="all" and Interview.pending(after).is_empty(): o.press_stamp=stamp(after)
	var plan:Dictionary=o.coach
	if not plan.is_empty():
		var eligible:=measured and role==str(plan.role)
		if str(plan.goal) in ["role","position"]: eligible=eligible and bool(role_result.get("measured",false))
		if eligible:
			plan.played=int(plan.played)+1
			var success:=false
			match plan.goal:
				"role": success=bool(role_result.get("passed",false))
				"position": success=int(role_result.get("position",-1))>=68
				"passing":
					var attempts:=int(stats.get("pass_attempts",0))
					success=attempts>=3 and int(stats.get("pass_completed",0))*4>=attempts*3 and int(stats.get("losses",0))<=2
				"creation": success=int(stats.get("key_passes",0))>=2 or int(stats.get("assists",0))>=1
				"finishing": success=int(stats.get("on_target",0))>=2 or int(stats.get("goals",0))>=1
				"recovery": success=int(stats.get("recoveries",0))>=2 and int(stats.get("fouls",0))<=1
			if success: plan.hits=int(plan.hits)+1
		if int(plan.hits)>=2 or int(after.league.round)>=int(plan.end):
			var delta:=3 if int(plan.hits)>=2 else (-2 if int(plan.played)>=2 else 0)
			var actual:=clampi(int(after.trust)+delta,0,100)-int(after.trust)
			after.trust=int(after.trust)+actual
			var status:="Hedef tamamlandı" if int(plan.hits)>=2 else ("Hedef kaçırıldı" if int(plan.played)>=2 else "Yeterli ölçümlü süre yok; ceza yok")
			append_entry(o,"result",after,"Forma görüşmesi • %s • %d/2 başarı • güven %+d."%[status,plan.hits,actual])
			o.coach={}
		else: o.coach=plan
	after.career_office=o
