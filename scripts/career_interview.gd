extends RefCounted
## Optional offline narrative layer. Events come from data, not match RNG.
## No choice is required to play; results are driven only by real career events.
const SOURCE:="res://data/story_events.json"
const MODES:=["all","important","off"]
const HISTORY_LIMIT:=24
static var catalog:Dictionary={}
static func events()->Dictionary:
	if catalog.is_empty():
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
		if parsed is Array:
			for item in parsed:
				if item is Dictionary and item.get("event_id","") is String and item.get("choices",[]) is Array and item.choices.size()==3:
					catalog[item.event_id]=item
	return catalog
static func fresh()->Dictionary:
	return {"mode":"all","fans":50,"media":50,"pending":{},"history":[],"seen":{},"promise":{}}
static func bounded(raw:Variant,default_value:int=50)->int:
	return clampi(int(raw),0,100) if raw is int or raw is float else default_value
static func clean(raw:Variant)->Dictionary:
	var out:=fresh()
	if not raw is Dictionary: return out
	var mode:Variant=raw.get("mode","all")
	if mode in MODES: out.mode=mode
	out.fans=bounded(raw.get("fans",50)); out.media=bounded(raw.get("media",50))
	var seen:Variant=raw.get("seen",{})
	if seen is Dictionary:
		for event_id in events():
			var value:Variant=seen.get(event_id,0)
			if value is int or value is float: out.seen[event_id]=clampi(int(value),0,9999)
	var pending:Variant=raw.get("pending",{})
	if pending is Dictionary and events().has(pending.get("event_id","")) and pending.get("stamp","") is String and not pending.stamp.is_empty() and pending.stamp.length()<=120:
		if out.mode=="all" or (out.mode=="important" and events()[pending.event_id].important):
			out.pending={"event_id":pending.event_id,"stamp":pending.stamp}
	var history:Variant=raw.get("history",[])
	if history is Array:
		for entry in history.slice(-HISTORY_LIMIT):
			if entry is Dictionary and events().has(entry.get("event_id","")) and entry.get("text","") is String and entry.get("text","").length()<=300 and entry.get("kind","") in ["choice","skip","result"]:
				out.history.append({"event_id":entry.event_id,"kind":entry.kind,"text":entry.text})
	var promise:Variant=raw.get("promise",{})
	if promise is Dictionary and promise.get("goal","") in ["role","discipline"] and events().has(promise.get("event_id","")) and promise.get("club","") is String and (promise.get("season",0) is int or promise.get("season",0) is float):
		out.promise={"goal":promise.goal,"event_id":promise.event_id,"club":promise.club,"season":clampi(int(promise.get("season",1)),1,9999)}
	if out.mode=="off":
		out.pending={}
		out.promise={}
	return out
static func season(state:Dictionary)->int:
	return maxi(1,int(state.get("league",{}).get("season",1)))
static func for_state(state:Dictionary)->Dictionary:
	var story:=clean(state.get("journey_story",{}))
	var prefix:="%s:%d:"%[state.get("club",""),season(state)]
	if not story.pending.is_empty() and not str(story.pending.stamp).begins_with(prefix):
		story.pending={}
	if not story.promise.is_empty() and (story.promise.club!=state.get("club","") or int(story.promise.season)!=season(state)):
		story.promise={}
	return story
static func append_history(story:Dictionary,id:String,kind:String,line:String)->void:
	story.history.append({"event_id":id,"kind":kind,"text":line.left(300)})
	story.history=story.history.slice(-HISTORY_LIMIT)
static func queue(state:Dictionary,id:String)->bool:
	var story:=for_state(state)
	state.journey_story=story
	if not events().has(id): return false
	var event:Dictionary=events()[id]
	if story.mode=="off" or (story.mode=="important" and not event.important): return false
	if int(story.seen.get(id,0))==season(state): return false
	# An unanswered scene never blocks football or grants a reward. A new
	# relevant event supersedes it at the next sporting checkpoint.
	story.pending={"event_id":id,"stamp":"%s:%d:%d:%d:%s"%[state.get("club",""),season(state),int(state.get("league",{}).get("round",0)),int(state.get("matches",0)),id]}
	story.seen[id]=season(state)
	return true
static func pending(state:Dictionary)->Dictionary:
	return for_state(state).pending
static func scene_prompt(event:Dictionary,story:Dictionary)->String:
	var prompt:=str(event.prompt)
	if event.event_id not in ["pressure","poor","midseason","final","prematch","renewal","first_start","comeback"]: return prompt
	var pages:Array=story.get("history",[])
	for i in range(pages.size()-1,-1,-1):
		var page:Dictionary=pages[i]
		if page.kind!="result" or not str(page.text).begins_with("Saha hedefi "): continue
		var kept:=str(page.text).contains("tamamlandı")
		return ("Kaptan son sözünü tuttuğunu hatırlatıyor. " if kept else "Kaptan yarım kalan sözünü hatırlatıyor. ")+prompt
	return prompt

static func goal_text(goal:String)->String:
	match goal:
		"role": return "Sonraki oynadığın lig maçında mevki görevini tamamla veya 7,0 puana ulaş."
		"discipline": return "Sonraki oynadığın lig maçında en az 25 sn süre, 3 pas ve en az %75 isabet; en fazla 1 kayıp."
	return ""
static func apply_choice(state:Dictionary,stamp:String,choice_id:String)->Dictionary:
	var story:=for_state(state)
	if story.pending.is_empty() or str(story.pending.stamp)!=stamp: return {}
	var id:String=story.pending.event_id
	var event:Dictionary=events()[id]
	var choice:Dictionary={}
	for row in event.choices:
		if row.id==choice_id: choice=row
	if choice_id!="skip" and choice.is_empty(): return {}
	var next:=state.duplicate(true)
	next.journey_story=story
	story.pending={}
	if choice_id=="skip":
		append_history(story,id,"skip",event.title+" • Atlandı; hiçbir değer değişmedi.")
		return next
	var e:Dictionary=choice.effects
	next.trust=clampi(int(next.get("trust",45))+int(e.trust),0,100)
	next.composure=clampi(int(next.get("composure",50))+int(e.composure),0,100)
	story.fans=clampi(int(story.fans)+int(e.fans),0,100)
	story.media=clampi(int(story.media)+int(e.media),0,100)
	var goal:String=choice.goal
	# An active promise is not overwritten by another answer.
	if not goal.is_empty() and story.promise.is_empty():
		story.promise={"goal":goal,"event_id":id,"club":str(state.club),"season":season(state)}
	append_history(story,id,"choice",event.title+" • "+choice.text)
	return next
static func set_mode(state:Dictionary,mode:String)->Dictionary:
	if mode not in MODES: return {}
	var next:=state.duplicate(true)
	var story:=for_state(state)
	story.mode=mode
	next.journey_story=clean(story)
	return next
static func after_match(before:Dictionary,after:Dictionary,kind:String,stats:Dictionary,grade:float,role_result:Dictionary,score:Array)->int:
	# Only advancing league fixtures produce dialogue, not repeated drills,
	# simulated reserve matches, replay or discarded match results.
	if kind not in ["starter","bench"] or before.get("stage","")!="professional" or int(after.get("league",{}).get("round",0))<=int(before.get("league",{}).get("round",0)): return 0
	var story:=for_state(after)
	after.journey_story=story
	if story.mode=="off": return 0
	if not story.pending.is_empty():
		var old_id:String=story.pending.event_id
		append_history(story,old_id,"skip",events()[old_id].title+" • Yanıt verilmeden geçildi.")
		story.pending={}
	var xp:=0
	# Resolve promises only on an actual appearance in the correct club/year.
	var promise:Dictionary=story.promise
	if not promise.is_empty():
		if promise.club!=after.club or int(promise.season)!=season(after):
			story.promise={}
		elif float(stats.get("seconds",0.0))>=25.0:
			var attempts:=int(stats.get("pass_attempts",0))
			var success:bool=false
			if promise.goal=="role":
				success=(bool(role_result.get("measured",false)) and bool(role_result.get("passed",false))) or grade>=7.0
			else:
				success=attempts>=3 and int(stats.get("pass_completed",0))*4>=attempts*3 and int(stats.get("losses",0))<=1
			after.trust=clampi(int(after.trust)+(3 if success else -2),0,100)
			story.fans=clampi(int(story.fans)+(2 if success else -1),0,100)
			append_history(story,promise.event_id,"result","Saha hedefi "+("tamamlandı: +10 XP." if success else "gerçekleşmedi."))
			story.promise={}
			xp=10 if success else 0
	var candidates:Array[String]=[]
	if bool(after.league.get("finished",false)): candidates.append("final")
	if float(stats.get("seconds",0.0))>=25 and int(before.get("matches",0))==0: candidates.append("debut")
	# Distinct earned career turning points, using actual prior league
	# evidence rather than calendar age or manufactured dialogue progress.
	var played:=float(stats.get("seconds",0.0))>=25.0
	if played and kind=="starter" and int(before.get("sub_apps",0))>0 and int(before.get("starts",0))==0:
		candidates.append("first_start")
	var previous:Dictionary=before.get("last",{})
	var previous_score:Array=previous.get("score",[])
	if played and grade>=7.0 and previous.get("kind","") in ["starter","bench"] and previous_score.size()>=2 and int(previous_score[0])<int(previous_score[1]) and score.size()>=2 and int(score[0])>int(score[1]):
		candidates.append("comeback")
	if kind=="bench" and float(stats.get("seconds",0.0))<1.0: candidates.append("competition")
	if grade<5.8 and float(stats.get("seconds",0.0))>=25: candidates.append("poor")
	if int(stats.get("goals",0))+int(stats.get("assists",0))>0: candidates.append("goal")
	if score.size()>=2 and int(score[0])<int(score[1]): candidates.append("pressure")
	if int(after.league.round)>=7: candidates.append("midseason")
	for id in candidates:
		if queue(after,id): break
	return xp

# Optional match-day briefing. One scene per club/season, never replaces an
# unresolved scene, and opening the card is the only action that queues it.
static func briefing_id(state:Dictionary,lineup:String)->String:
	var story:=for_state(state)
	if state.get("stage","")!="professional" or bool(state.get("league",{}).get("finished",false)) or not story.pending.is_empty(): return ""
	var candidate:="lineup" if lineup in ["bench","reserve"] else "prematch"
	if story.mode=="off" or (story.mode=="important" and not events()[candidate].important): return ""
	return candidate if int(story.seen.get(candidate,0))!=season(state) else ""

# Snapshot only live counters; no fake match statistics or XP.
const HALF_FIELDS:=["seconds","pass_attempts","pass_completed","losses","recoveries","shots","saves","goals","assists","fouls"]
static func half_baseline(stats:Dictionary)->Dictionary:
	var base:Dictionary={}
	for field in HALF_FIELDS:
		base[field]=maxf(0.0,float(stats.get(field,0)))
	return base

static func half_outcome(state:Dictionary,session:Dictionary,stats:Dictionary)->void:
	var row:Variant=session.get("halftime_story",{})
	if not row is Dictionary or row.get("choice","") not in ["team","star","honest","skip"] or row.get("club","")!=state.club or int(row.get("serial",-1))!=int(session.get("serial",-2)): return
	var base:Variant=row.get("baseline",{})
	if not base is Dictionary: return
	for key in HALF_FIELDS:
		if not base.has(key) or not (base[key] is float or base[key] is int) or float(base[key])<0.0 or float(base[key])>float(stats.get(key,0)): return
	var story:=for_state(state)
	if story.mode=="off": return
	state.journey_story=story
	if row.choice=="skip":
		append_history(story,"halftime","skip","Devre arası talimatı • Atlandı; hiçbir değer değişmedi.")
		return
	for choice in events()["halftime"].choices:
		if choice.id==row.choice:
			append_history(story,"halftime","choice","Devre arası talimatı • "+str(choice.text))
			break
	var delta:=half_baseline(stats)
	for key in HALF_FIELDS: delta[key]-=float(base[key])
	if float(delta.seconds)<25.0:
		append_history(story,"halftime","result","Devre arası hedefi • Yeterli saha süresi yok; nötr.")
		return
	var attempts:=int(delta.pass_attempts)
	var contribution:=int(delta.pass_completed+delta.recoveries+delta.shots+delta.saves)
	var success:bool
	match row.choice:
		"team": success=attempts>=3 and delta.pass_completed*4>=attempts*3 and delta.losses<=1
		"star": success=contribution>=2
		_: success=contribution>=2 and delta.fouls==0
	var change:=2 if success else -1
	state.trust=clampi(int(state.trust)+change,0,100)
	state.composure=clampi(int(state.composure)+(2 if success else -1),0,100)
	append_history(story,"halftime","result","Devre arası talimatı • "+("Tamamlandı." if success else "Gerçekleşmedi."))
