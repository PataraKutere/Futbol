extends RefCounted

const FILE:="user://career_v1.json"
const SAVE_VERSION:=3 # optional lifecycle fields; legacy wrapper and version remain intact
const GROWTH_MATCHES:=3
const MICROCARD_HISTORY:=12
const League=preload("res://scripts/league.gd")
const Profile=preload("res://scripts/profile.gd")
const Competitions=preload("res://scripts/competitions.gd")
const RoleForm=preload("res://scripts/career_role.gd")
const Selection=preload("res://scripts/career_selection.gd")
const PlayerMatchAnalysis=preload("res://scripts/player_match_analysis.gd")
const Depth=preload("res://scripts/career_depth.gd")
const SeasonJourney=preload("res://scripts/career_season_journey.gd")
const Management=preload("res://scripts/career_management.gd")
const Lifecycle=preload("res://scripts/career_lifecycle.gd")
const Office=preload("res://scripts/career_office.gd")
const Interview=preload("res://scripts/career_interview.gd")
const SKILL_KEYS:=["speed","shot","pass","dribble","defense","stamina","physical"]
const CLUBS:=[
	{"id":"marmara","name":"Altınordu","short":"ALT","level":"Yerel akademi","threshold":6.25,"salary":12500,"color":"#bd303b"},
	{"id":"bogaz","name":"Gençlerbirliği","short":"GEN","level":"Bölgesel akademi","threshold":6.65,"salary":21500,"color":"#be2634"},
	{"id":"liman","name":"İstanbulspor","short":"İST","level":"Seçkin akademi","threshold":7.15,"salary":32000,"color":"#d9b32c"}
]
const PRO_CLUBS:=[
	{"id":"anadolu","name":"Kasımpaşa","short":"KAS","level":"Profesyonel","salary":45000,"color":"#3869a6","min_gen":58,"min_trust":50},
	{"id":"birlik","name":"Beşiktaş","short":"BJK","level":"Üst lig","salary":68000,"color":"#25282f","min_gen":65,"min_trust":65},
	{"id":"zirve","name":"Galatasaray","short":"GS","level":"Şampiyon adayı","salary":96000,"color":"#bf3036","min_gen":72,"min_trust":78}
]
# Additional selectable clubs keep the original 3+3 progression arrays,
# IDs and 7 fixed league opponents unchanged. New clubs form their own
# eight-team career league when chosen.
const ADDITIONAL_CLUBS:=[
	{"id":"kayisdagi","name":"Kayışdağıspor","short":"KAY","level":"Yerel altyapı","threshold":6.18,"salary":9500,"color":"#24583c","min_gen":46,"min_trust":34},
	{"id":"atasehir","name":"Ataşehir 1905 Spor","short":"ATA","level":"Yerel altyapı","threshold":6.20,"salary":10000,"color":"#b73537","min_gen":48,"min_trust":35},
	{"id":"giresun","name":"Giresunspor","short":"GİR","level":"Kulüp akademisi","threshold":6.45,"salary":27000,"color":"#237a49","min_gen":54,"min_trust":44}
]
static func academy_clubs()->Array:
	return CLUBS+ADDITIONAL_CLUBS

static func all_clubs()->Array:
	return CLUBS+PRO_CLUBS+ADDITIONAL_CLUBS

static var current:Dictionary={}
static var session:Dictionary={}
static var save_path:=FILE
static var weekly_drill_ticket:Dictionary={}
const WEEKLY_DRILL_ATTEMPTS:=6
const WEEKLY_DRILL_MODES:=["pass","shot","sprint","dribble"]
const WEEKLY_DRILL_MAX_SECONDS:=60.0
const WEEKLY_DRILL_XP_PER_HIT:=5

static func fresh() -> Dictionary:
	return {"save_version":SAVE_VERSION,"start_age":0,"retirement":{},"journey_story":Interview.fresh(),"career_office":Office.fresh(),"press_history":[],"story_pending":{},"story_history":[],"story_tactic":"","composure":50,"injury_risk":0.0,"injury_weeks":0,"rested_matches":0,"growth_window":[],"role_form":[],"selection_history":[],"season_role_form":{},"season_objective":{},"contract_promise":{},"season_archive":[],"season_journey":{},"season_journey_archive":[],"agent_priority":"minutes","loan":{},"national_callup":{},"milestones":[],"coach_feedback":"","stage":"academy","club":"","trial_count":0,"trial_sum":0.0,"trial_engaged":0,"academy_matches":0,
		"trust":45,"matches":0,"starts":0,"sub_apps":0,"goals":0,"assists":0,"rating_sum":0.0,
		"contract":{},"last":{},"level":1,"xp":0,"skill_points":0,"training":{},"weekly_training_last":{},"league":{},"previous_season":{},"wallet":0,"earnings":0,"season_form":{},"negotiations":{},"transfers":[],"club_cup":{},"national":{},"national_caps":0,"national_goals":0,"national_assists":0,"trophies":[],"message":"Bir akademi seç ve sahada kendini göster."}

static func club(id:String) -> Dictionary:
	for c in all_clubs():
		if c.id==id:
			return c
	return {}

static func academy(id:String) -> bool:
	for c in academy_clubs():
		if c.id==id:
			return true
	return false

static func save(state:Dictionary,path:String=FILE) -> bool:
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:
		return false
	var snapshot:=state.duplicate(true)
	snapshot.save_version=SAVE_VERSION
	f.store_string(JSON.stringify({"schema":1,"career":snapshot}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK

static func load_saved(path:String=FILE) -> Dictionary:
	if not FileAccess.file_exists(path):
		return fresh()
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f:
		return fresh()
	var parser:=JSON.new()
	if parser.parse(f.get_as_text())!=OK:
		return fresh()
	var wrapper=parser.data
	if not wrapper is Dictionary or wrapper.get("schema")!=1 or not wrapper.get("career") is Dictionary:
		return fresh()
	var d:=fresh()
	var src:Dictionary=wrapper.career
	for key in d:
		var value=src.get(key,d[key])
		if typeof(value)==typeof(d[key]) or (d[key] is int and value is float) or (d[key] is float and value is int):
			d[key]=int(value) if d[key] is int else value
	if not d.stage in ["academy","offer","professional","retired"] or (d.club!="" and club(d.club).is_empty()):
		return fresh()
	if d.stage!="academy" and d.club=="":
		return fresh()
	d.save_version=SAVE_VERSION
	d.start_age=Lifecycle.clean_start_age(d.start_age)
	d.composure=clampi(d.composure,0,100)
	d.injury_risk=clampf(d.injury_risk,0.0,1.0)
	d.injury_weeks=clampi(d.injury_weeks,0,2)
	d.rested_matches=maxi(0,d.rested_matches)
	if not d.story_tactic in ["","risk","safe"]:
		d.story_tactic=""
	if not d.story_pending.get("kind","") in ["injury","tactics"] or d.stage not in ["professional","academy"]:
		d.story_pending={}
	var story_entries:Array=[]
	for entry in d.story_history:
		if entry is Dictionary and entry.get("text",null) is String:
			story_entries.append(entry)
	d.story_history=story_entries.slice(-24)
	d.press_history=clean_microcards(d.press_history)
	d.journey_story=Interview.for_state(d)
	d.career_office=Office.for_state(d)
	if d.last.has("microcard"):
		var card:Dictionary=clean_microcard(d.last.microcard)
		if card.is_empty():
			d.last.erase("microcard")
		else:
			d.last.microcard=card
	if d.last.get("stats",null) is Dictionary and d.last.stats.has("match_analysis"):
		var recorded:=PlayerMatchAnalysis.clean(d.last.stats.match_analysis)
		if recorded.is_empty(): d.last.stats.erase("match_analysis")
		else: d.last.stats.match_analysis=recorded
	d.growth_window=clean_growth(d.growth_window)
	d.role_form=RoleForm.clean_form(d.role_form)
	d.selection_history=Selection.clean(d.selection_history)
	d.season_role_form=RoleForm.clean_season(d.season_role_form)
	if d.last.has("role_objective"):
		var old_role_result=d.last.role_objective
		if not old_role_result is Dictionary or not str(old_role_result.get("role","")) in Profile.ROLES or not d.last.get("stats",{}) is Dictionary:
			d.last.erase("role_objective")
		else:
			var objective:=RoleForm.evaluation(d.last.stats,str(old_role_result.role),str(d.last.get("kind","starter")),float(d.last.get("rating",0)))
			if objective.measured: d.last.role_objective=objective
			else: d.last.erase("role_objective")
	var valid_milestones:Array=[]
	for entry in d.milestones:
		if entry is Dictionary and entry.get("id","") is String and entry.get("title","") is String:
			valid_milestones.append(entry)
	d.milestones=valid_milestones
	d.trust=clampi(d.trust,0,100)
	d.trial_count=clampi(d.trial_count,0,2)
	d.trial_engaged=clampi(d.trial_engaged,0,d.trial_count)
	d.level=clampi(d.level,1,99)
	d.xp=clampi(d.xp,0,xp_goal(d.level)-1) if d.level<99 else 0
	d.skill_points=clampi(d.skill_points,0,999)
	var cleaned_training: Dictionary={}
	for key in SKILL_KEYS:
		var raw=d.training.get(key,0)
		if raw is int or raw is float:
			cleaned_training[key]=clampi(int(raw),0,64)
	d.training=cleaned_training
	d.weekly_training_last=clean_weekly_training(d.weekly_training_last)
	d.wallet=clampi(d.wallet,0,2000000000)
	d.earnings=clampi(d.earnings,0,2000000000)
	if d.stage in ["professional","retired"]:
		d.league=League.restore(d.league,d.club)
		d.season_objective=Depth.clean_objective(d.season_objective,d.club,int(d.league.season))
		d.season_journey=SeasonJourney.clean_tracker(d.season_journey,d.club,int(d.league.season),int(d.league.round))
		d.contract_promise=Depth.clean_promise(d.contract_promise,d.club,int(d.league.season))
		var c:=club(d.club)
		d.contract={"salary":clampi(int(d.contract.get("salary",c.salary)),1000,1000000),"seasons":clampi(int(d.contract.get("seasons",1)),1,4),"club":d.club}
		d.loan=Management.clean_loan(d.loan,d.club,int(d.league.season),all_clubs().map(func(c):return c.id))
		d.national_callup=Management.clean_callup(d.national_callup,int(d.league.season))
		normalize_competitions(d)
		if (d.national_callup.get("status","")=="accepted" and d.national.get("country","")!=d.national_callup.country) or (d.national_callup.get("status","")=="declined" and not str(d.national.get("country","")).is_empty()):
			d.national_callup={}
	else:
		d.loan={}
		d.national_callup={}
	d.agent_priority=Management.clean_priority(d.agent_priority)
	d.season_archive=Depth.clean_archive(d.season_archive)
	d.season_journey_archive=SeasonJourney.clean_archive(d.season_journey_archive)
	if d.stage=="retired":
		d.retirement=Lifecycle.clean_retirement(d.retirement,d)
		if d.retirement.is_empty(): d.stage="professional"
	else: d.retirement={}
	update_milestones(d)
	return d

static func save_resume() -> bool:
	if current.get("stage","")=="retired" or not session.has("resume"):
		return false
	var path:=save_path+".match"
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:
		return false
	f.store_var(session)
	f.close()
	return DirAccess.rename_absolute(path+".tmp",path)==OK

static func load_resume() -> void:
	if current.get("stage","")=="retired": return
	var f:=FileAccess.open(save_path+".match",FileAccess.READ)
	if not f:
		return
	var data=f.get_var(false)
	f.close()
	if data is Dictionary and data.get("resume",null) is Dictionary and data.get("club")==current.get("club") and int(data.get("serial",-1))==int(current.matches)+int(current.academy_matches)+1:
		# New checkpoints pin the real calendar/competition slot. Old
		# sidecars without this optional metadata remain compatible.
		if data.has("fixture_lock") and data.fixture_lock!=fixture_lock(current,str(data.get("kind",""))): return
		session=data
		if session.get("kind","")=="club_cup":
			var opponent:=League.opponent(str(session.get("opponent","")))
			if not opponent.is_empty():
				session.opponent_name=opponent.name
				session.enemy_color=opponent.color
				session.short=opponent.short

static func fixture_lock(state:Dictionary,kind:String)->Dictionary:
	var league:Dictionary=state.get("league",{})
	var comp:Dictionary=state.get(kind,{}) if kind in ["club_cup","national"] else {}
	return {"kind":kind,"club":str(state.get("club","")),"season":int(league.get("season",0)),"week":int(league.get("round",0)),"cup_round":int(comp.get("round",-1)),"cup_status":str(comp.get("status","")),"academy":int(state.get("academy_matches",0))}

# Native career mutation methods must not rely only on the visible screen
# or on an in-memory session that could have been lost on re-entry.
static func active_fixture_locked()->bool:
	if not session.is_empty(): return true
	if not FileAccess.file_exists(save_path+".match"): return false
	if current.is_empty(): ensure()
	else: load_resume()
	return not session.is_empty()

static func clear_resume() -> void:
	if FileAccess.file_exists(save_path+".match"):
		DirAccess.remove_absolute(save_path+".match")

static func ensure() -> void:
	if current.is_empty():
		current=load_saved(save_path)
		load_resume()
	if not Profile.current.is_empty() and Lifecycle.clean_start_age(current.get("start_age",0))==0:
		current.start_age=Lifecycle.start_age(Profile.current,current)
	if current.stage=="professional":
		if current.league.is_empty():
			current.league=League.fresh(current.club)
		normalize_competitions(current)

static func normalize_competitions(state:Dictionary) -> void:
	for key in ["club_cup","national"]:
		var comp:Dictionary=state.get(key,{})
		if int(comp.get("season",0))!=int(state.league.season) or not comp.get("status","") in ["active","eliminated","champion"] or not comp.get("history",[]) is Array:
			state[key]=Competitions.fresh(int(state.league.season))
		else:
			comp.round=clampi(int(comp.get("round",0)),0,3)
			state[key]=comp

static func persist(next:Dictionary) -> bool:
	# Only active-slot writes pin the start age; raw save/load of another
	# slot never consults global Profile.current.
	if not Profile.current.is_empty():
		next.start_age=Lifecycle.start_age(Profile.current,next)
	if not save(next,save_path):
		return false
	current=next
	return true

# Weekly physical drill: optional save field; legacy slots retain every old field.
static func clean_weekly_training(raw:Dictionary) -> Dictionary:
	var key=raw.get("week_key","")
	var hits=raw.get("hits",-1)
	var attempts=raw.get("attempts",-1)
	var xp=raw.get("xp",0)
	if not (xp is float or xp is int):
		return {}
	if not key is String or key.length()>64 or not (hits is float or hits is int) or not (attempts is float or attempts is int):
		return {}
	if not (key.begins_with("academy:") or key.begins_with("season:")) or int(attempts)!=WEEKLY_DRILL_ATTEMPTS or int(hits)<0 or int(hits)>WEEKLY_DRILL_ATTEMPTS:
		return {}
	var mode=raw.get("mode","pass")
	if mode not in WEEKLY_DRILL_MODES:
		mode="pass"
	return {"week_key":key,"hits":int(hits),"attempts":WEEKLY_DRILL_ATTEMPTS,"xp":clampi(int(xp),0,int(hits)*WEEKLY_DRILL_XP_PER_HIT),"mode":mode}

static func weekly_drill_week_key(state:Dictionary) -> String:
	if state.get("stage","")=="academy":
		return "academy:%d" % int(state.get("academy_matches",0))
	if state.get("stage","")=="professional" and not state.get("league",{}).get("finished",true):
		return "season:%d:week:%d" % [int(state.league.season),int(state.league.round)]
	return ""

static func weekly_drill_access(state:Dictionary) -> bool:
	var week:=weekly_drill_week_key(state)
	return not week.is_empty() and not str(state.get("club","")).is_empty() and not active_fixture_locked() and int(state.get("injury_weeks",0))==0 and state.get("story_pending",{}).is_empty()

static func weekly_drill_available(state:Dictionary) -> bool:
	return weekly_drill_access(state) and state.get("weekly_training_last",{}).get("week_key","")!=weekly_drill_week_key(state)

static func begin_weekly_drill(mode:String="pass",practice:bool=false) -> Dictionary:
	ensure()
	if mode not in WEEKLY_DRILL_MODES or not weekly_drill_ticket.is_empty() or not weekly_drill_access(current) or Profile.current.is_empty():
		return {}
	if not practice and not weekly_drill_available(current):
		return {}
	weekly_drill_ticket={"id":Time.get_ticks_usec(),"career_path":save_path,"profile_path":Profile.save_path,"week_key":weekly_drill_week_key(current),"mode":mode,"practice":practice}
	return weekly_drill_ticket.duplicate(true)

static func cancel_weekly_drill(ticket:Dictionary) -> void:
	if ticket==weekly_drill_ticket:
		weekly_drill_ticket={}

static func complete_weekly_drill(ticket:Dictionary,hits:int,attempts:int) -> bool:
	if ticket.is_empty() or ticket!=weekly_drill_ticket or ticket.career_path!=save_path or ticket.profile_path!=Profile.save_path:
		return false
	if attempts!=WEEKLY_DRILL_ATTEMPTS or hits<0 or hits>attempts or not weekly_drill_access(current) or ticket.week_key!=weekly_drill_week_key(current):
		return false
	if ticket.get("practice",false):
		weekly_drill_ticket={}
		return true
	if not weekly_drill_available(current):
		return false
	var next:=current.duplicate(true)
	var xp:=hits*WEEKLY_DRILL_XP_PER_HIT if int(next.level)<99 else 0
	apply_xp(next,xp)
	next.weekly_training_last={"week_key":ticket.week_key,"hits":hits,"attempts":attempts,"xp":xp,"mode":ticket.mode}
	if not persist(next):
		return false
	weekly_drill_ticket={}
	return true

static func choose(id:String) -> bool:
	ensure()
	if current.stage!="academy" or active_fixture_locked() or not academy(id):
		return false
	var next:=current.duplicate(true)
	if next.club!=id:
		next.club=id
		next.trial_count=0
		next.trial_sum=0.0
		next.trial_engaged=0
		next.message="Seçmeler: iki maçta kendini göster."
	return persist(next)

static func selection(state:Dictionary) -> String:
	if state.stage=="retired": return "retired"
	if state.stage=="academy":
		return "trial"
	if state.stage=="offer":
		return "offer"
	var role:=str(Profile.current.get("role",""))
	if Selection.lineup(state,role,RoleForm.starter(state,role)).starter:
		return "starter"
	if state.trust>=30:
		return "bench"
	return "reserve"

static func begin() -> bool:
	ensure()
	if active_fixture_locked() or club(current.club).is_empty() or current.stage in ["offer","retired"] or not current.get("story_pending",{}).is_empty():
		return false
	var kind:=selection(current)
	if current.stage=="professional" and current.league.get("finished",false):
		return false
	session={"kind":kind,"club":current.club,"serial":current.matches+current.academy_matches+1}
	if kind in ["starter","bench"]:
		var fixture:=League.next_fixture(current.league,current.club)
		if fixture.is_empty():
			session={}
			return false
		session.merge(fixture,true)
	session["fixture_lock"]=fixture_lock(current,kind)
	return true

# A reserve appearance improves selection evidence but is not a league
# fixture. The user may explicitly let the first team play a calendar week
# without pretending the reserve player appeared or earned performance XP.
static func advance_reserve_week() -> bool:
	ensure()
	if current.stage!="professional" or selection(current)!="reserve" or active_fixture_locked() or not weekly_drill_ticket.is_empty() or not current.get("story_pending",{}).is_empty():
		return false
	var fixture:=League.next_fixture(current.league,current.club)
	if fixture.is_empty(): return false
	var next:=current.duplicate(true)
	var home:String=next.club if fixture.home else fixture.opponent
	var away:String=fixture.opponent if fixture.home else next.club
	var power:int=Depth.CLUB_BASE_POWER.get(next.club,60)
	var score:=League.simulated_fixture_score(next.league,home,away,power if fixture.home else 60,60 if fixture.home else power)
	if not fixture.home: score.reverse()
	var prior_round:=int(next.league.round)
	next.league=League.advance(next.league,next.club,score)
	if int(next.league.round)!=prior_round+1: return false
	var salary:=int(next.contract.get("salary",0))
	var wages:=salary if int(next.league.round)%4==0 else (roundi(salary*0.5) if next.league.round==League.WEEKS else 0)
	next.wallet=clampi(int(next.wallet)+wages,0,2000000000)
	next.earnings=clampi(int(next.earnings)+wages,0,2000000000)
	next.message="A takımın sensiz %d-%d biten lig maçını oynadı. Kişisel maç veya XP yazılmadı."%score
	if wages>0: next.message+=" • Maaş ₺%d"%wages
	if next.league.finished:
		var rows:=League.standings(next.league)
		if not rows.is_empty() and rows[0].id==next.club:
			trophy(next,"league","Lig şampiyonu",next.club)
		if int(next.season_form.get("matches",0))>=10 and season_average(next)>=7.8:
			trophy(next,"performance","Sezon performans ödülü",next.club)
	advance_depth(next,false,false,0.0)
	SeasonJourney.record(next,prior_round,"reserve_skip",{},str(Profile.current.get("role","")),0.0,{})
	Office.advance(current,next,"reserve_skip",{},str(Profile.current.get("role","")),{})
	season_personal_awards(next)
	story_log(next,next.message)
	update_milestones(next)
	return persist(next)

static func competition_fixture(kind:String,base:Dictionary,state:Dictionary) -> Dictionary:
	if state.stage!="professional" or not kind in ["club_cup","national"]:
		return {}
	var comp:Dictionary=state.get(kind,{})
	if comp.is_empty():
		comp=Competitions.fresh(int(state.league.season))
	var nation:String=comp.get("country","")
	if kind=="national" and nation.is_empty():
		var callup:=Management.clean_callup(state.get("national_callup",{}),int(state.league.season))
		if callup.get("status","")=="declined": return {}
		nation=str(base.get("country",""))
		if not Competitions.eligible(state,nation,Profile.rating(effective_profile(base,state)),season_average(state)) or not national_selection(base,state).eligible:
			return {}
	return Competitions.cup_fixture(comp,int(state.league.round),kind,state.club,nation)

static func national_selection(base:Dictionary,state:Dictionary)->Dictionary:
	return Selection.national(state,base,Profile.rating(effective_profile(base,state)),season_average(state))

static func national_callup(base:Dictionary,state:Dictionary)->Dictionary:
	if state.stage!="professional": return {}
	var decision:=Management.clean_callup(state.get("national_callup",{}),int(state.league.season))
	if not decision.is_empty(): return decision
	var comp:Dictionary=state.get("national",{})
	if not str(comp.get("country","")).is_empty():
		return {"country":str(comp.country),"status":"joined"}
	var fixture:=competition_fixture("national",base,state)
	return {"country":str(fixture.country),"status":"invited"} if not fixture.is_empty() else {}

static func decide_callup(base:Dictionary,accept:bool)->bool:
	ensure()
	if active_fixture_locked() or national_callup(base,current).get("status","")!="invited": return false
	var fixture:=competition_fixture("national",base,current)
	if fixture.is_empty(): return false
	var next:=current.duplicate(true)
	next.national_callup={"season":int(next.league.season),"week":int(next.league.round),"country":str(fixture.country),"status":"accepted" if accept else "declined"}
	if accept: next.national.country=fixture.country
	next.message="Milli takım davetini kabul ettin." if accept else "Bu sezonun milli takım davetini reddettin."
	story_log(next,next.message)
	return persist(next)

static func begin_competition(kind:String,base:Dictionary) -> bool:
	ensure()
	if active_fixture_locked() or not current.get("story_pending",{}).is_empty():
		return false
	var fixture:=competition_fixture(kind,base,current)
	if fixture.is_empty():
		return false
	var next:=current.duplicate(true)
	if kind=="national" and next.national.country.is_empty():
		next.national.country=fixture.country
		next.national_callup={"season":int(next.league.season),"week":int(next.league.round),"country":str(fixture.country),"status":"accepted"}
		if not persist(next):
			return false
	session={"kind":kind,"club":current.club,"serial":current.matches+current.academy_matches+1}
	session.merge(fixture,true)
	session["fixture_lock"]=fixture_lock(current,kind)
	return true

static func trophy(state:Dictionary,kind:String,title:String,subject:String) -> void:
	var season:int=int(state.league.season)
	for won in state.trophies:
		if won.get("kind")==kind and int(won.get("season"))==season:
			return
	state.trophies.append({"kind":kind,"title":title,"subject":subject,"season":season})

static func season_personal_awards(state:Dictionary)->void:
	for kind in Management.personal_awards(state):
		trophy(state,kind,str(Management.AWARDS[kind]),state.club)

static func events() -> Dictionary:
	return {"seconds":0.0,"goals":0,"assists":0,"shots":0,"pass_attempts":0,"pass_completed":0,"recoveries":0,
		"key_passes":0,"xg":0.0,"pressured_passes":0,"pressured_completed":0,"stamina_sum":0.0,"stamina_samples":0,"on_target":0,"offsides":0,"losses":0,"saves":0,"fouls":0,"distance":0.0,"position_seconds":0.0,"position_score_sum":0.0}

static func involved(e:Dictionary) -> int:
	return maxi(0,int(e.get("pass_completed",0)))+maxi(0,int(e.get("recoveries",0)))+maxi(0,int(e.get("shots",0)))+maxi(0,int(e.get("saves",0)))

static func rating(e:Dictionary,role:String,result:int) -> float:
	var duration:=float(e.get("seconds",0))
	if duration<1.0:
		return 0.0
	var attempts:=maxi(0,int(e.get("pass_attempts",0)))
	var complete:=clampi(int(e.get("pass_completed",0)),0,attempts)
	var defensive:=role in Profile.DEFENSIVE_ROLES
	var grade:=5.8
	grade+=minf(0.8,complete*0.10)
	if attempts>0:
		grade+=0.65*(float(complete)/attempts-0.55)
	grade+=minf(0.9,int(e.get("recoveries",0))*(0.24 if defensive else 0.14))
	grade+=minf(2.5,int(e.get("goals",0))*1.05+int(e.get("assists",0))*0.7+int(e.get("saves",0))*0.55)
	grade+=minf(0.6,int(e.get("key_passes",0))*0.18+int(e.get("on_target",0))*0.12)
	grade-=minf(0.5,int(e.get("offsides",0))*0.10)
	grade+=minf(0.35,int(e.get("shots",0))*0.08)
	grade-=minf(1.6,int(e.get("losses",0))*0.12+int(e.get("fouls",0))*0.3)
	grade+=0.12*result if involved(e)>0 else -0.25
	var positional:=RoleForm.position_rating(e)
	if positional>=0 and duration>=25.0 and involved(e)>=2:
		grade+=clampf((positional-65.0)/100.0,-0.35,0.35)
	return snappedf(clampf(grade,3.0,10.0),0.1)

static func xp_goal(level:int) -> int:
	return 120+maxi(0,level-1)*30

static func awarded_xp(e:Dictionary,grade:float) -> int:
	# Only played, meaningfully involved matches earn progression. Idle and abandoned matches earn nothing.
	if float(e.get("seconds",0))<25.0 or involved(e)<2:
		return 0
	var minutes:=clampf(float(e.get("seconds",0))/240.0,0,1)
	var contribution:=mini(35,involved(e)*3+int(e.get("goals",0))*7+int(e.get("assists",0))*5)
	return clampi(roundi(15+minutes*35+maxf(0,grade-5.0)*12+contribution-int(e.get("fouls",0))*3),10,140)

static func apply_xp(state:Dictionary,amount:int) -> int:
	if amount<=0:
		return 0
	var level:int=clampi(int(state.get("level",1)),1,99)
	if level>=99:
		return 0
	var xp:int=clampi(int(state.get("xp",0)),0,xp_goal(level)-1)+amount
	var gained:=0
	while level<99 and xp>=xp_goal(level):
		xp-=xp_goal(level)
		level+=1
		gained+=2
	state.level=level
	state.xp=xp if level<99 else 0
	state.skill_points=clampi(int(state.get("skill_points",0))+gained,0,999)
	return gained

static func effective_profile(base:Dictionary,state:Dictionary={}) -> Dictionary:
	if base.is_empty():
		return {}
	var source:=current if state.is_empty() else state
	var output:=base.duplicate(true)
	output.age=Lifecycle.age(base,source)
	var age_losses:=Lifecycle.decline(int(output.age))
	var bonus:Dictionary=source.get("training",{})
	for key in SKILL_KEYS:
		output[key]=maxi(35,clampi(int(base.get(key,60))+clampi(int(bonus.get(key,0)),0,64),35,99)-int(age_losses.get(key,0)))
	# Story choices affect actual match ratings without changing permanent training.
	if int(source.get("injury_weeks",0))>0:
		for key in ["speed","stamina","physical"]:
			output[key]=maxi(35,int(output[key])-5)
	var calm:=clampi(int(source.get("composure",50)),0,100)
	output["pass"]=clampi(int(output["pass"])+roundi((calm-50.0)/15.0),35,99)
	return output

static func training_cost(base:Dictionary,key:String,state:Dictionary={}) -> int:
	if not key in SKILL_KEYS or base.is_empty():
		return 0
	var source:=current if state.is_empty() else state
	if source.get("stage","")=="retired": return 0
	var value:int=clampi(int(base.get(key,60))+int(source.get("training",{}).get(key,0)),35,99)
	if value>=99:
		return 0
	return 1 if value<75 else (2 if value<85 else 3)

static func train(base:Dictionary,key:String) -> bool:
	ensure()
	if active_fixture_locked():
		return false
	var cost:=training_cost(base,key,current)
	if cost<=0 or int(current.get("skill_points",0))<cost:
		return false
	var next:=current.duplicate(true)
	var bonus:int=int(next.training.get(key,0))
	if bonus>=64:
		return false
	next.training[key]=bonus+1
	next.skill_points-=cost
	next.message="Antrenman tamamlandı. Özelliğin sahada +1 arttı."
	return persist(next)

static func reward_form(state:Dictionary,e:Dictionary) -> void:
	var key:="pass"
	var label:="Pas"
	if int(e.get("saves",0))>=2 or int(e.get("recoveries",0))>=4:
		key="defense"
		label="Savunma"
	elif int(e.get("goals",0))>0 or int(e.get("on_target",0))>=2:
		key="shot"
		label="Şut"
	elif int(e.get("pass_completed",0))<5:
		return
	var old:int=state.training.get(key,0)
	if old>=64 or int(Profile.current.get(key,35))+old>=99: return
	state.training[key]=old+1
	state.message+=" • "+label+" +1"

static func clean_growth(raw:Array) -> Array:
	var cleaned:Array=[]
	for sample in raw:
		if not sample is Dictionary:
			continue
		var scores:Dictionary={}
		for key in ["shot","pass","defense","stamina"]:
			var value=sample.get(key,0.0)
			scores[key]=clampf(float(value),0.0,1.0) if value is int or value is float else 0.0
		cleaned.append(scores)
	return cleaned.slice(-GROWTH_MATCHES)

static func stamina_ratio(e:Dictionary) -> float:
	var samples:=int(e.get("stamina_samples",0))
	if samples>0:
		return clampf(float(e.get("stamina_sum",0.0))/samples,0.0,1.0)
	if e.has("fatigue"):
		return 1.0-clampf(float(e.fatigue),0.0,1.0)
	return -1.0

static func development_sample(e:Dictionary,role:String) -> Dictionary:
	var attempts:=maxi(0,int(e.get("pass_attempts",0)))
	var passes:=clampi(int(e.get("pass_completed",0)),0,attempts)
	var pressure:=clampi(int(e.get("pressured_passes",0)),0,attempts)
	var pressure_ok:=clampi(int(e.get("pressured_completed",0)),0,mini(pressure,passes))
	var accuracy:=float(passes)/maxi(1,attempts)
	var key_passes:=clampi(int(e.get("key_passes",0)),0,passes)
	var shots:=maxi(0,int(e.get("shots",0)))
	# Legacy or incomplete reports cannot grant development for events
	# that never occurred. Existing save fields and weights stay intact.
	var xg:=clampf(float(e.get("xg",0.0)),0.0,float(shots))
	var on_target:=clampi(int(e.get("on_target",0)),0,shots)
	var stamina:=stamina_ratio(e)
	var pass_score:=clampf((accuracy*0.45+minf(1.0,passes/6.0)*0.25+minf(1.0,key_passes/2.0)*0.15+float(pressure_ok)/maxi(1,pressure)*0.15)*minf(1.0,attempts/4.0),0.0,1.0)
	var shot_score:=clampf(minf(1.0,xg/0.75)*0.5+float(on_target)/maxi(1,shots)*0.3+minf(1.0,shots/3.0)*0.2,0.0,1.0)
	var defense_score:=clampf((maxi(0,int(e.get("recoveries",0)))*0.18+maxi(0,int(e.get("saves",0)))*0.25)-maxi(0,int(e.get("fouls",0)))*0.12,0.0,1.0)
	var stamina_score:=clampf(stamina,0.0,1.0)*minf(1.0,float(e.get("seconds",0.0))/120.0)*minf(1.0,involved(e)/4.0)
	# Position-aware defensive development; physical workload matters but standing idle cannot train stamina.
	if role in Profile.DEFENSIVE_ROLES:
		defense_score=clampf(defense_score*1.2,0.0,1.0)
	return {"shot":shot_score,"pass":pass_score,"defense":defense_score,"stamina":stamina_score}

static func evaluate_growth(state:Dictionary,e:Dictionary,role:String) -> void:
	var window:=clean_growth(state.get("growth_window",[]))
	window.append(development_sample(e,role))
	window=window.slice(-GROWTH_MATCHES)
	state.growth_window=window
	if window.size()<GROWTH_MATCHES:
		return
	state.growth_window=[]
	var best:=""
	var best_score:=0.65
	for key in ["shot","pass","defense","stamina"]:
		# A capped skill cannot consume the entire development window.
		var bonus:=int(state.training.get(key,0))
		if bonus>=64 or int(Profile.current.get(key,35))+bonus>=99: continue
		var total:=0.0
		var consistent:=0
		for sample in window:
			total+=float(sample[key])
			if float(sample[key])>=0.55:
				consistent+=1
		var score:=total/float(GROWTH_MATCHES)
		if consistent>=2 and score>=best_score:
			best=key
			best_score=score
	if best.is_empty():
		return
	var old:=int(state.training.get(best,0))
	if old>=64 or int(Profile.current.get(best,35))+old>=99:
		return
	state.training[best]=old+1
	var labels:Dictionary={"shot":"Şut","pass":"Pas","defense":"Savunma","stamina":"Dayanıklılık"}
	state.message+=" • İstikrarlı performans: "+labels[best]+" +1"

static func coach_note(e:Dictionary,role:String,grade:float,meaningful:bool) -> String:
	if not meaningful:
		return "Oyuna daha çok katıl: doğru konum al, pas iste ve mücadeleye gir."
	var pressure:=int(e.get("pressured_passes",0))
	if pressure>=3 and int(e.get("pressured_completed",0))*2<pressure:
		return "Baskı altında acele etme; pas öncesi boş alanı kontrol et."
	var stamina:=stamina_ratio(e)
	if stamina>=0.0 and stamina<0.35:
		return "Enerjini koru: sürekli sprint yerine doğru zamanda hızlan."
	if float(e.get("xg",0.0))>=0.8 and int(e.get("goals",0))==0:
		return "Kaliteli şanslar buldun. Şut yönü ve zamanlamaya odaklan."
	if int(e.get("key_passes",0))>=2:
		return "Tehlikeli pozisyonlar hazırladın; oyunu yönlendirmeye devam et."
	if role in Profile.DEFENSIVE_ROLES and int(e.get("recoveries",0))+int(e.get("saves",0))>=3:
		return "Savunmada güven verdin. Zamanlamanı koru."
	if role in Profile.EXTENDED_ROLES and RoleForm.position_rating(e)>=0:
		var task:=RoleForm.assignment(role)
		if RoleForm.position_rating(e)<int(task.zone):
			return Profile.role_label(role)+" için konumlanmanı iyileştir. "+str(task.title)+"."
		if RoleForm.count(task,e)<int(task.target):
			return Profile.role_label(role)+" görevinde "+str(task.metric).to_lower()+" hedefini geliştir."
	if grade>=7.2:
		return "Güçlü performans. Bu seviyeyi arka arkaya maçlarda sürdür."
	return "Top kayıplarını azalt ve takım arkadaşlarınla bağlantını koru."

static func career_milestone(state:Dictionary,id:String,title:String) -> void:
	var entries:Array=state.get("milestones",[])
	for entry in entries:
		if entry is Dictionary and entry.get("id","")==id:
			return
	entries.append({"id":id,"title":title})
	state.milestones=entries

static func update_milestones(state:Dictionary) -> void:
	if state.stage in ["offer","professional","retired"]:
		career_milestone(state,"academy_selection","Akademi seçmelerini geçtin")
	if state.stage in ["professional","retired"]:
		career_milestone(state,"contract","İlk profesyonel sözleşme")
	if state.stage=="retired":
		career_milestone(state,"retirement","Profesyonel futbol kariyerini tamamladın")
	if int(state.matches)>=1:
		career_milestone(state,"debut","Profesyonel ligde ilk maç")
	if int(state.goals)>=1:
		career_milestone(state,"first_goal","Profesyonel kariyerde ilk gol")
	if int(state.assists)>=1:
		career_milestone(state,"first_assist","Profesyonel kariyerde ilk asist")
	if int(state.matches)>=10:
		career_milestone(state,"regular","On lig maçı")
	if int(state.starts)>=10:
		career_milestone(state,"starter","İlk on birde on maç")
	if int(state.national_caps)>=1:
		career_milestone(state,"national","İlk milli maç")
	if int(state.level)>=5:
		career_milestone(state,"level_5","Gelişimde 5. seviye")
	if not state.trophies.is_empty():
		career_milestone(state,"first_trophy","İlk kariyer kupası")

static func story_log(state:Dictionary,message:String) -> void:
	var history:Array=state.get("story_history",[])
	history.append({"season":int(state.get("league",{}).get("season",1)),"week":int(state.get("league",{}).get("round",0)),"text":message})
	state.story_history=history.slice(-24)

static func story_choice(state:Dictionary,choice:String) -> Dictionary:
	var pending:Dictionary=state.get("story_pending",{})
	if state.stage not in ["professional","academy"] or pending.is_empty():
		return {}
	var next:=state.duplicate(true)
	if pending.kind=="injury":
		if choice not in ["rest","play"]:
			return {}
		if choice=="rest" and state.stage=="academy":
			next.rested_matches=int(next.get("rested_matches",0))+1
			next.injury_weeks=0
			next.injury_risk=maxf(0.0,float(next.injury_risk)-0.45)
			next.message="Seçme randevun dinlenme için ertelendi; maç veya XP eklenmedi."
		elif choice=="rest":
			var fixture:=League.next_fixture(next.league,next.club)
			if fixture.is_empty():
				return {}
			var home:String=next.club if fixture.home else fixture.opponent
			var away:String=fixture.opponent if fixture.home else next.club
			var club_power:int=Depth.CLUB_BASE_POWER.get(next.club,60)
			var score:=League.simulated_fixture_score(next.league,home,away,club_power if fixture.home else 60,60 if fixture.home else club_power)
			if not fixture.home:
				score.reverse()
			next.league=League.advance(next.league,next.club,score)
			next.rested_matches=int(next.get("rested_matches",0))+1
			next.injury_weeks=0
			next.injury_risk=maxf(0.0,float(next.injury_risk)-0.45)
			var salary:int=int(next.contract.get("salary",0))
			var wages:int=salary if int(next.league.round)%4==0 else (roundi(salary*0.5) if next.league.round==League.WEEKS else 0)
			next.wallet=clampi(int(next.wallet)+wages,0,2000000000)
			next.earnings=clampi(int(next.earnings)+wages,0,2000000000)
			if next.league.finished:
				var rows:=League.standings(next.league)
				if not rows.is_empty() and rows[0].id==next.club:
					trophy(next,"league","Lig şampiyonu",next.club)
				if int(next.season_form.get("matches",0))>=10 and season_average(next)>=7.8:
					trophy(next,"performance","Sezon performans ödülü",next.club)
			next.message="Dinlendin. Takım sensiz %d-%d biten maçını simülasyonla oynadı; kişisel maç ve XP yazılmadı." % score
			advance_depth(next,false,false,0.0,true)
			SeasonJourney.record(next,int(state.league.round),"rest",{},str(Profile.current.get("role","")),0.0,{})
			Office.advance(state,next,"rest",{},str(Profile.current.get("role","")),{})
			season_personal_awards(next)
		else:
			next.injury_weeks=maxi(1,int(next.injury_weeks))
			next.injury_risk=clampf(float(next.injury_risk)+0.20,0.0,1.0)
			next.message="Hafif sakatlığa rağmen sahaya çıkmayı seçtin. Hız, dayanıklılık ve fizik geçici olarak 5 puan düşük."
	elif pending.kind=="tactics":
		if choice not in ["risk","safe"]:
			return {}
		next.story_tactic=choice
		next.message="Bir sonraki maçında baskı altında başarılı kilit pas ara." if choice=="risk" else "Bir sonraki maçında güvenli pasla topu koru."
	else:
		return {}
	next.story_pending={}
	story_log(next,next.message)
	update_milestones(next)
	return next

static func choose_story(choice:String) -> bool:
	ensure()
	if active_fixture_locked():
		return false
	var next:=story_choice(current,choice)
	return not next.is_empty() and persist(next)

static func choose_interview(stamp:String,choice:String)->bool:
	ensure()
	if active_fixture_locked() or current.stage=="retired": return false
	var next:=Interview.apply_choice(current,stamp,choice)
	return not next.is_empty() and persist(next)

static func prepare_briefing()->bool:
	ensure()
	if active_fixture_locked() or current.stage=="retired": return false
	var next:=current.duplicate(true)
	var id:=Interview.briefing_id(next,selection(next))
	return not id.is_empty() and Interview.queue(next,id) and persist(next)

static func can_half_briefing(score:Array)->bool:
	if session.is_empty() or session.kind not in ["starter","bench"] or session.has("halftime_story"): return false
	var story:=Interview.for_state(current)
	return story.mode=="all" or (story.mode=="important" and score.size()==2 and score[0]<score[1])

static func choose_half_briefing(choice:String,stats:Dictionary,score:Array)->bool:
	if choice not in ["team","star","honest","skip"] or not can_half_briefing(score): return false
	session["halftime_story"]={"choice":choice,"club":session.club,"serial":session.serial,"baseline":Interview.half_baseline(stats)}
	return true

static func set_interview_mode(mode:String)->bool:
	ensure()
	if active_fixture_locked() or current.stage=="retired": return false
	var next:=Interview.set_mode(current,mode)
	return not next.is_empty() and persist(next)

static func update_story(state:Dictionary,e:Dictionary,grade:float,meaningful:bool,score:Array) -> void:
	if state.stage not in ["professional","academy","offer"]:
		return
	# Actual next match events resolve the tactical promise. Resting never grants XP or a fabricated pass.
	var tactic:String=state.get("story_tactic","")
	if not tactic.is_empty():
		var pressure_ok:=int(e.get("pressured_completed",0))
		var attempts:=int(e.get("pass_attempts",0))
		var losses:=int(e.get("losses",0))
		var success:=meaningful and ((pressure_ok>=1 and int(e.get("key_passes",0))>=1 and losses<=2) if tactic=="risk" else (attempts>=3 and int(e.get("pass_completed",0))*4>=attempts*3 and losses<=1))
		var trust_delta:= (5 if tactic=="risk" else 3) if success else (-4 if tactic=="risk" else -2)
		state.trust=clampi(int(state.trust)+trust_delta,0,100)
		state.composure=clampi(int(state.composure)+(4 if success else -2),0,100)
		state.last.trust_change=int(state.last.trust_change)+trust_delta
		state.story_tactic=""
		story_log(state,("Riskli pas" if tactic=="risk" else "Güvenli oyun")+(" hedefi başarıldı." if success else " hedefi gerçekleşmedi."))
	# Injury risk builds from measured fatigue and reduces through lighter workloads.
	var stamina:=stamina_ratio(e)
	var risk:=float(state.get("injury_risk",0.0))
	if meaningful and stamina>=0.0:
		var exertion:=clampf(float(e.get("seconds",0.0))/180.0,0.0,1.0)
		risk+= maxf(0.0,0.60-stamina)*0.95*exertion - maxf(0.0,stamina-0.50)*0.35
		if int(state.get("injury_weeks",0))>0:
			risk+=0.15*exertion
	state.injury_risk=clampf(risk,0.0,1.0)
	if int(state.get("injury_weeks",0))>0:
		state.injury_weeks=1 if state.injury_risk>=0.8 else maxi(0,int(state.injury_weeks)-1)
	if state.stage=="offer" or state.league.get("finished",false) or not state.get("story_pending",{}).is_empty() or not meaningful:
		return
	if state.injury_risk>=0.48:
		state.injury_weeks=1
		state.story_pending={"kind":"injury"}
		return
	# Tactical choice follows a competitive game with some documented creative pressure.
	if absi(int(score[0])-int(score[1]))<=1 and int(e.get("pressured_passes",0))>=2 and ((state.stage=="academy" and int(state.trial_count)==1) or (state.stage=="professional" and int(state.matches)>=2 and int(state.league.round)%3==2)):
		state.story_pending={"kind":"tactics"}

# Presentation only: fictional in-game press and dressing-room reactions grounded
# in the completed match, not a second progression system or an invented event log.
static func clean_microcard(raw:Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	for key in ["source","context","text","role","kind","club","opponent"]:
		if not raw.get(key,null) is String:
			return {}
	return {"source":str(raw.source).left(80),"context":str(raw.context).left(180),"text":str(raw.text).left(260),"role":str(raw.role).left(8),"kind":str(raw.kind).left(16),"club":str(raw.club).left(80),"opponent":str(raw.opponent).left(80)}

static func clean_microcards(raw:Array) -> Array:
	var cards:Array=[]
	for entry in raw:
		var card:=clean_microcard(entry)
		if not card.is_empty():
			cards.append(card)
	return cards.slice(-MICROCARD_HISTORY)

static func match_microcard(before:Dictionary,after:Dictionary,kind:String,e:Dictionary,role:String,score:Array) -> Dictionary:
	if score.size()!=2:
		return {}
	var own:String=club(str(before.get("club",""))).get("name","")
	if own.is_empty():
		return {}
	var opponent:=""
	var competition:="Seçme maçı" if kind=="trial" else ("Rezerv maçı" if kind=="reserve" else "Lig maçı")
	if kind in ["national","club_cup"]:
		var comp:Dictionary=before.get(kind,{})
		var fixture:=Competitions.cup_fixture(comp,int(before.league.round),kind,before.club,str(comp.get("country","")))
		if fixture.is_empty():
			return {}
		opponent=str(fixture.get("opponent_name",""))
		competition=str(fixture.get("label","Kupa"))
		if kind=="national":
			own=str(fixture.get("country","Milli takım"))
		competition=("Milli kupa" if kind=="national" else "Kulüp kupası")+" • "+competition
	elif kind in ["starter","bench"]:
		var fixture:=League.next_fixture(before.get("league",{}),before.club)
		if fixture.is_empty() or int(after.get("league",{}).get("round",0))<=int(before.get("league",{}).get("round",0)):
			return {}
		opponent=str(League.opponent(str(fixture.opponent)).get("name",""))
		competition="Lig • %d. hafta" % int(fixture.week)
	var seconds:=maxf(0.0,float(e.get("seconds",0.0)))
	var minutes:=clampi(roundi(seconds*90.0/240.0),0,90)
	var duration:="Süre almadın" if seconds<1.0 else ("1 dk'dan az oynadın" if minutes==0 else "%d dk sahada" % minutes)
	var context:=competition+" • "+own
	if not opponent.is_empty():
		context+=" - "+opponent
	context+="  %d-%d • %s" % [int(score[0]),int(score[1]),duration]
	var penalties:Array=after.get("last",{}).get("penalties",[])
	var result:=signi(int(score[0])-int(score[1]))
	if penalties.size()==2:
		result=signi(int(penalties[0])-int(penalties[1]))
		context+=" • Penaltılar (sim.): %d-%d" % [int(penalties[0]),int(penalties[1])]
	var source:="Soyunma odası"
	var message:=""
	var goals:=maxi(0,int(e.get("goals",0)))
	var assists:=maxi(0,int(e.get("assists",0)))
	var saves:=maxi(0,int(e.get("saves",0)))
	var rec:=maxi(0,int(e.get("recoveries",0)))
	var losses:=maxi(0,int(e.get("losses",0)))
	var fouls:=maxi(0,int(e.get("fouls",0)))
	var key_passes:=maxi(0,int(e.get("key_passes",0)))
	if seconds<1.0:
		source="Yedek kulübesi"
		message="Bu maçta süre alamadın. Bir sonraki fırsata hazırlan."
	elif fouls>=2 or losses>=4:
		source="Soyunma odası • Kaptan"
		message="Kaptandan uyarı: %d top kaybı ve %d faul; topu daha kontrollü kullan." % [losses,fouls]
	elif goals>0 or assists>0:
		source="Tribünler" if result>0 else "Maç sonu basın"
		message="%d gol, %d asistle skora katkı verdin. " % [goals,assists]
		message+=("Bugün galibiyette payın var." if result>0 else ("Beraberlikte katkın dikkat çekti." if result==0 else "Bu katkı mağlubiyeti önlemeye yetmedi."))
	elif role=="GK" and saves>=2:
		source="Maç sonu basın"
		message="Kalede %d kurtarış yaptın. " % saves
		message+=("Galibiyette savunmanın payı var." if result>0 else "Kaleyi koruma çaban maç notlarına yansıdı.")
	elif role in ["CB","LB","RB","DM","LWB","RWB"] and rec>=3:
		source="Soyunma odası • Kaptan"
		message="Savunmada %d top kazandın; doğru zamanda müdahaleye devam et." % rec
	elif key_passes>=2:
		source="Maç sonu basın"
		message="%d kilit pasla hücuma seçenek hazırladın. Son paslarda aynı sakinliği koru." % key_passes
	elif kind=="bench":
		source="Yedek kulübesi"
		message="Sonradan oyuna girip %d pas tamamladın. Her dakika ilk on bir için bir fırsat." % int(e.get("pass_completed",0))
	elif result<0:
		source="Soyunma odası • Kaptan"
		message="Bu mağlubiyetin ardından birlikte toparlanmalıyız. Bir sonraki maçta daha etkili bağlantı kur."
	elif result>0:
		source="Tribünler"
		message="Takım galibiyetini kutluyor. %d isabetli pasla oyunun içinde kaldın." % int(e.get("pass_completed",0))
	else:
		message="Beraberlikle kapanan maçtan sonra takım yeni fırsatlara odaklanıyor. Bir sonraki karşılaşmada daha fazla katkı hedefle."
	return {"source":source,"context":context,"text":message,"role":role,"kind":kind,"club":own,"opponent":opponent}

static func add_match_microcard(before:Dictionary,after:Dictionary,kind:String,e:Dictionary,role:String,score:Array) -> void:
	var card:=match_microcard(before,after,kind,e,role,score)
	if card.is_empty():
		return
	after.last.microcard=card
	var history:=clean_microcards(after.get("press_history",[]))
	history.append(card)
	after.press_history=history.slice(-MICROCARD_HISTORY)

static func advance_depth(state:Dictionary,played:bool,started:bool,grade:float,injury_rest:bool=false)->void:
	for line in [Depth.promise_result(state,played,started,grade,injury_rest),Depth.objective_result(state,played)]:
		if not line.is_empty():
			story_log(state,line)
			state.message+=" • "+line

static func apply_result(state:Dictionary,kind:String,e:Dictionary,role:String,score:Array) -> Dictionary:
	var next:=state.duplicate(true)
	if state.stage=="retired": return next
	if kind in ["starter","bench"] and state.stage=="professional" and state.get("league",{}).get("finished",false):
		return next
	if kind in ["club_cup","national"]:
		var comp:Dictionary=state.get(kind,{})
		var country:String=comp.get("country","")
		if comp.is_empty() or Competitions.cup_fixture(comp,int(state.league.round),kind,state.club,country).is_empty():
			return next
	var result:=signi(int(score[0])-int(score[1]))
	var grade:=rating(e,role,result)
	var engagement:=involved(e)
	var meaningful:=float(e.get("seconds",0))>=25 and engagement>=2
	var role_result:=RoleForm.evaluation(e,role,kind,grade)
	var delta:=clampi(roundi((grade-6.3)*9)+(2 if meaningful and role_result.passed else 0),-12,14) if meaningful else -6
	var xp:=awarded_xp(e,grade) if int(next.get("level",1))<99 else 0
	var points:=apply_xp(next,xp)
	next.last={"rating":grade,"score":score.duplicate(),"stats":e.duplicate(true),"kind":kind,"trust_change":delta,"xp":xp,"earned_points":points}
	if next.last.stats.has("match_analysis"):
		var recorded:=PlayerMatchAnalysis.clean(next.last.stats.match_analysis)
		if recorded.is_empty(): next.last.stats.erase("match_analysis")
		else: next.last.stats.match_analysis=recorded
	if role_result.measured:
		next.last["role_objective"]=role_result
	if kind=="trial":
		next.academy_matches+=1
		next.trial_count+=1
		next.trial_sum+=grade
		if meaningful:
			next.trial_engaged+=1
		next.trust=clampi(next.trust+delta,0,100)
		if next.trial_count>=2:
			if next.trial_engaged==2 and next.trial_sum/2.0>=float(club(next.club).get("threshold",6.25)):
				next.stage="offer"
				next.message="Seçmeleri geçtin! Profesyonel sözleşme teklifin hazır."
			else:
				next.trial_count=0
				next.trial_sum=0.0
				next.trial_engaged=0
				next.message="Seçmelerde yeterli performans gösteremedin. Tekrar dene veya başka akademi seç."
		else:
			next.message="İlk seçme tamamlandı. İkinci maçta güven kazanmaya devam et."
		update_story(next,e,grade,meaningful,score)
	elif kind in ["club_cup","national"]:
		var comp:Dictionary=next.get(kind,{})
		if comp.is_empty():
			comp=Competitions.fresh(int(next.league.season))
		var identity:String=comp.get("country",next.club) if kind=="national" else next.club
		var fixture:=Competitions.cup_fixture(comp,int(next.league.round),kind,next.club,identity)
		if fixture.is_empty():
			return next
		next[kind]=Competitions.result(comp,score,identity,fixture.opponent)
		var played:Dictionary=next[kind].history[-1]
		next.last.penalties=played.penalties
		if kind=="national":
			next.national_caps+=1
			next.national_goals+=int(e.get("goals",0))
			next.national_assists+=int(e.get("assists",0))
		else:
			next.trust=clampi(next.trust+roundi(delta*0.5),0,100)
		if next[kind].status=="champion":
			trophy(next,kind,"Milli kupa şampiyonu" if kind=="national" else "Kulüp kupası şampiyonu",identity)
		var result_text:String="Turu geçtin" if played.win else "Turnuvadan elendin"
		if not played.penalties.is_empty():
			result_text+=" • Simüle penaltılar %d-%d" % [played.penalties[0],played.penalties[1]]
		next.message=result_text
		next.last.trust_change=roundi(delta*0.5) if kind=="club_cup" else 0
	elif kind=="reserve":
		next.academy_matches+=1
		next.trust=clampi(next.trust+delta,0,100)
		next.message="Rezerv maçının performansı teknik direktöre bildirildi."
	else:
		next.trust=clampi(next.trust+delta,0,100)
		if float(e.get("seconds",0))>=1:
			next.matches+=1
			next.starts+=1 if kind=="starter" else 0
			next.sub_apps+=1 if kind=="bench" else 0
			next.goals+=int(e.get("goals",0))
			next.assists+=int(e.get("assists",0))
			next.rating_sum+=grade
		next.message="Maç değerlendirmesi tamamlandı. Bir sonraki kadro güvenine göre belirlendi."
		if next.stage=="professional" and not next.club.is_empty():
			var season: Dictionary=next.get("league",{})
			if season.is_empty():
				season=League.fresh(next.club)
			next.league=League.advance(season,next.club,score)
			if next.league.round>season.round:
				var form:Dictionary=next.get("season_form",{})
				# Pre-depth mid-season aggregate remains untouched in interpretation.
				# Fresh seasons count actual appearances, not unused bench games.
				if form.is_empty() or form.has("appearances"):
					var appeared:bool=float(e.get("seconds",0.0))>=1.0
					form.appearances=int(form.get("appearances",0))+(1 if appeared else 0)
					form.appearance_rating_sum=float(form.get("appearance_rating_sum",0.0))+(grade if appeared else 0.0)
				form.matches=int(form.get("matches",0))+1
				form.rating_sum=float(form.get("rating_sum",0.0))+grade
				form.goals=int(form.get("goals",0))+int(e.get("goals",0))
				form.assists=int(form.get("assists",0))+int(e.get("assists",0))
				next.season_form=form
				var salary:int=next.contract.get("salary",0)
				var wages:int=salary if int(next.league.round)%4==0 else (roundi(salary*0.5) if next.league.round==League.WEEKS else 0)
				var bonus:int=roundi(salary*0.04) if meaningful and grade>=6.8 and result>0 else 0
				next.wallet=clampi(int(next.get("wallet",0))+wages+bonus,0,2000000000)
				next.earnings=clampi(int(next.get("earnings",0))+wages+bonus,0,2000000000)
				next.last.wages=wages
				next.last.bonus=bonus
			if next.league.finished:
				var rows:=League.standings(next.league)
				if not rows.is_empty() and rows[0].id==next.club:
					trophy(next,"league","Lig şampiyonu",next.club)
				var final_form:Dictionary=next.season_form
				if int(final_form.get("matches",0))>=10 and season_average(next)>=7.8:
					trophy(next,"performance","Sezon performans ödülü",next.club)
				next.message="Lig sezonu tamamlandı. Puan tablosunu incele."
			if next.league.round>season.round and meaningful:
				evaluate_growth(next,e,role)
			if next.league.round>season.round:
				update_story(next,e,grade,meaningful,score)
				var trust_before_depth:=int(next.trust)
				advance_depth(next,float(e.get("seconds",0.0))>=1.0,kind=="starter",grade)
				SeasonJourney.record(next,int(season.round),kind,e,role,grade,role_result)
				season_personal_awards(next)
				next.last.trust_change=int(next.last.trust_change)+int(next.trust)-trust_before_depth
				# Real table movement is mentioned only at sporting checkpoints.
				var row:=League.row_for(next.league,next.club)
				if not row.is_empty() and int(next.league.round) in [4,8,12,League.WEEKS]:
					story_log(next,"%d. hafta: %d. sıra, %d puan." % [next.league.round,row.rank,row.points])
	if state.stage=="professional":
		Selection.record(next,kind,role,e,grade,role_result)
	if kind!="national" and role_result.measured:
		var league_played:bool=kind in ["starter","bench"] and next.stage=="professional" and int(next.league.get("round",0))>int(state.get("league",{}).get("round",0))
		RoleForm.append_result(next,role_result,league_played)
	next.coach_feedback=coach_note(e,role,grade,meaningful)
	if role_result.measured:
		next.coach_feedback+=" • Mevki görevi: "+("tamamlandı." if role_result.passed else "geliştirilmeli.")
	add_match_microcard(state,next,kind,e,role,score)
	var trust_before_interview:=int(next.trust)
	var interview_xp:=Interview.after_match(state,next,kind,e,grade,role_result,score)
	Office.advance(state,next,kind,e,role,role_result)
	next.last.trust_change=int(next.last.trust_change)+int(next.trust)-trust_before_interview
	if interview_xp>0 and int(next.level)<99:
		next.last.xp=int(next.last.xp)+interview_xp
		next.last.earned_points=int(next.last.earned_points)+apply_xp(next,interview_xp)
	update_milestones(next)
	return next

static func finish(e:Dictionary,role:String,score:Array) -> bool:
	if session.is_empty() or current.get("stage","")=="retired":
		return false
	var next:=apply_result(current,session.kind,e,role,score)
	var trust_before:=int(next.trust)
	Interview.half_outcome(next,session,e)
	next.last.trust_change=int(next.last.trust_change)+int(next.trust)-trust_before
	if not persist(next):
		return false
	session={}
	clear_resume()
	return true

static func sign_offer() -> bool:
	ensure()
	if current.stage!="offer" or active_fixture_locked():
		return false
	var c:=club(current.club)
	var next:=current.duplicate(true)
	next.stage="professional"
	next.contract={"salary":c.salary,"seasons":1,"club":current.club}
	next.league=League.fresh(current.club)
	next.season_objective=Depth.new_objective(current.club,int(next.league.season))
	next.season_journey=SeasonJourney.new_tracker(current.club,int(next.league.season),str(Profile.current.get("role","")))
	normalize_competitions(next)
	next.trust=clampi(next.trust,48,72)
	next.message="İlk profesyonel sözleşmeni imzaladın. Forma rekabeti başladı."
	Interview.queue(next,"signing")
	update_milestones(next)
	return persist(next)

static func market_value(base:Dictionary,state:Dictionary) -> int:
	var gen:=Profile.rating(effective_profile(base,state))
	var average:float=float(state.rating_sum)/maxi(1,int(state.matches))
	var price:float=50000.0+pow(maxi(0,gen-35),2)*350+maxf(0,average-5.5)*55000+int(state.trust)*1000+int(state.level)*3000
	return clampi(roundi(price/1000)*1000,50000,12000000)

static func season_average(state:Dictionary) -> float:
	var form:Dictionary=state.get("season_form",{})
	if form.has("appearances"):
		return float(form.get("appearance_rating_sum",0.0))/maxi(1,int(form.get("appearances",0)))
	if int(form.get("matches",0))>0:
		return float(form.get("rating_sum",0))/int(form.matches)
	return float(state.rating_sum)/maxi(1,int(state.matches))

static func offers(base:Dictionary,state:Dictionary) -> Array:
	if state.stage!="professional" or not state.league.get("finished",false) or Lifecycle.must_retire(base,state):
		return []
	var out:Array=[]
	if not state.get("loan",{}).is_empty(): return [Management.return_offer(state)]
	var gen:=Profile.rating(effective_profile(base,state))
	var average:=season_average(state)
	var salary:int=state.contract.get("salary",club(state.club).salary)
	var active:int=int(state.contract.get("seasons",1))-1
	var season:int=state.league.season
	if active>0:
		out.append({"id":"stay:%d" % season,"club":state.club,"kind":"stay","salary":salary,"years":active,"bonus":0})
	else:
		var raise_factor:=1.1 if average>=6.5 and state.trust>=60 else 1.0
		out.append({"id":"renew:%d" % season,"club":state.club,"kind":"renew","salary":roundi(salary*raise_factor),"years":2 if state.trust>=65 else 1,"bonus":0})
	for c in all_clubs():
		if c.id==state.club:
			continue
		var minimum_gen:int=int(c.get("min_gen",50))
		var minimum_trust:int=int(c.get("min_trust",38))
		var grade_requirement:=6.6 if c.id in ["birlik","zirve"] else 5.8
		if gen<minimum_gen or int(state.trust)<minimum_trust or average<grade_requirement or not RoleForm.market_fit(state,c.id):
			continue
		var recent:=Selection.scouting(state,base,c.id)
		if not recent.eligible: continue
		var scout:=RoleForm.scouting(state)
		var scout_bonus:=clampf((float(scout.points)-63.0)*0.003,0.0,0.10) if scout.samples>=3 else 0.0
		var proposed:=roundi(float(c.salary)*(1.0+clampf((average-6.0)*0.11,0,0.35)+scout_bonus))
		var offer_id:String="%s:%d" % [c.id,season]
		var negotiation:Dictionary=state.negotiations.get(offer_id,{})
		if negotiation.get("declined",false):
			continue
		var counter_mode:=str(negotiation.get("mode","salary10"))
		var years:=2 if state.trust>=65 else 1
		if negotiation.get("accepted",false):
			match counter_mode:
				"salary5": proposed+=roundi(proposed*0.05)
				"duration": years=mini(4,years+1)
				_: proposed+=roundi(proposed*0.10)
		out.append({"id":offer_id,"club":c.id,"kind":"transfer","salary":proposed,"years":years,"bonus":roundi(proposed*0.5),"negotiated":negotiation.get("attempted",false),"counter_accepted":negotiation.get("accepted",false),"counter_mode":counter_mode,"scout":scout,"recent":recent,"expectation":Depth.offer_role(gen,minimum_gen,average,int(state.trust),scout)})
	out.append_array(Management.loan_candidates(state,base,gen,average,all_clubs()))
	return out

static func choose_agent_meeting(stamp_id:String,priority:String)->bool:
	ensure()
	if active_fixture_locked(): return false
	var next:=Office.agent(current,stamp_id,priority)
	return not next.is_empty() and persist(next)

static func choose_press_conference(stamp_id:String,answer:String)->bool:
	ensure()
	if active_fixture_locked(): return false
	var next:=Office.press(current,stamp_id,answer)
	return not next.is_empty() and persist(next)

static func choose_coach_plan(stamp_id:String,goal:String)->bool:
	ensure()
	if active_fixture_locked(): return false
	var next:=Office.coach(current,stamp_id,str(Profile.current.get("role","")),goal)
	return not next.is_empty() and persist(next)

static func set_agent_priority(priority:String)->bool:
	ensure()
	if priority not in Management.PRIORITIES or active_fixture_locked() or current.stage!="professional": return false
	var next:=current.duplicate(true)
	next.agent_priority=priority
	return persist(next)

static func agent_advice(base:Dictionary,state:Dictionary)->Dictionary:
	return Management.recommend(offers(base,state),state,base,Profile.rating(effective_profile(base,state)))

static func negotiate(base:Dictionary,offer_id:String) -> bool:
	return negotiate_terms(base,offer_id,"salary10")

static func negotiate_terms(base:Dictionary,offer_id:String,mode:String)->bool:
	ensure()
	if mode not in ["salary5","salary10","duration"] or active_fixture_locked() or current.negotiations.has(offer_id): return false
	for offer in offers(base,current):
		if offer.id==offer_id and offer.kind=="transfer":
			if mode=="duration" and int(offer.years)>=4: return false
			var next:=current.duplicate(true)
			var accepted:bool=false
			match mode:
				"salary5": accepted=season_average(current)>=6.6 and int(current.trust)>=60
				"salary10": accepted=season_average(current)>=6.9 and int(current.trust)>=65
				"duration": accepted=season_average(current)>=6.7 and int(current.trust)>=62
			next.negotiations[offer_id]={"attempted":true,"accepted":accepted,"mode":mode}
			var request:String={"salary5":"%5 maaş artışını","salary10":"%10 maaş artışını","duration":"bir sezonluk ek süreyi"}[mode]
			next.message="Kulüp "+request+" kabul etti." if accepted else "Kulüp karşı teklifi reddetti. İlk teklif hâlâ geçerli."
			return persist(next)
	return false

static func decline_transfer(base:Dictionary,offer_id:String) -> bool:
	ensure()
	if active_fixture_locked():
		return false
	for offer in offers(base,current):
		if offer.id==offer_id and offer.kind=="transfer":
			var next:=current.duplicate(true)
			next.negotiations[offer_id]={"declined":true}
			next.message="Transfer teklifi reddedildi."
			return persist(next)
	return false

static func accept_contract(base:Dictionary,offer_id:String) -> bool:
	ensure()
	if active_fixture_locked():
		return false
	var selected:Dictionary={}
	for offer in offers(base,current):
		if offer.id==offer_id:
			selected=offer
			break
	if selected.is_empty():
		return false
	var next:=current.duplicate(true)
	var rows:=League.standings(next.league)
	for i in range(rows.size()):
		if rows[i].id==next.club:
			next.previous_season={"season":next.league.season,"rank":i+1,"points":rows[i].points,"club":next.club}
			break
	var archive:=Depth.clean_archive(next.get("season_archive",[]))
	var archived:=Depth.archive_result(next,season_average(next))
	if not archived.is_empty():
		archive.append(archived)
		next.season_archive=archive.slice(-Depth.ARCHIVE_LIMIT)
	SeasonJourney.archive_finished(next)
	var old_club:String=next.club
	var new_club:String=selected.club
	var new_year:int=int(next.league.season)+1
	var previous_loan:Dictionary=next.get("loan",{})
	if selected.kind=="loan":
		next.loan={"parent":old_club,"borrower":new_club,"season":new_year,"parent_salary":int(next.contract.salary),"parent_remaining":int(selected.parent_remaining),"parent_trust":int(next.trust)}
	elif selected.kind=="return":
		next.loan={}
	next.club=new_club
	next.contract={"salary":selected.salary,"seasons":selected.years,"club":new_club}
	if new_club!=old_club:
		next.transfers.append({"season":new_year,"from":old_club,"to":new_club,"salary":selected.salary,"years":selected.years,"kind":selected.kind})
		var expectation:Dictionary=selected.get("expectation",{})
		if selected.kind=="return":
			next.trust=Management.return_trust(previous_loan,current,season_average(current))
		elif selected.kind=="loan":
			next.trust=clampi(roundi(float(next.trust)*0.7)+int(selected.depth_relief),50,72)
		else:
			next.trust=Depth.signing_trust(int(next.trust),str(expectation.get("role","development")))
		next.role_form=[]
		next.selection_history=[]
	next.wallet=clampi(next.wallet+int(selected.bonus),0,2000000000)
	next.earnings=clampi(next.earnings+int(selected.bonus),0,2000000000)
	next.league=League.rollover(next.league,new_club,new_year)
	next.career_office=Office.for_state(next)
	next.season_objective=Depth.new_objective(new_club,new_year)
	next.contract_promise=Depth.new_promise(selected,new_club,new_year) if new_club!=old_club else {}
	normalize_competitions(next)
	next.national_callup={}
	next.season_form={}
	next.season_role_form={}
	next.season_journey=SeasonJourney.new_tracker(new_club,new_year,str(base.get("role","")))
	next.negotiations={}
	next.message="Yeni kulübüne transfer oldun!" if new_club!=old_club else "Sözleşme kararı tamamlandı, yeni sezon başladı."
	if selected.kind=="loan": next.message="Bir sezonluk kiralık transfer tamamlandı. Sonraki sezon bonservis kulübüne döneceksin."
	elif selected.kind=="return": next.message="Kiralık sözleşme tamamlandı, bonservis kulübüne döndün."
	if new_club!=old_club:
		var contract_target:=Depth.expectation_text(selected)
		if not contract_target.is_empty(): next.message+=" • "+contract_target
	story_log(next,next.message)
	Interview.queue(next,"transfer" if new_club!=old_club else "renewal")
	return persist(next)

# Retirement is a normal season-end decision and a separate terminal stage;
# no deletion, career reset, bonus XP or match result is produced.
static func retire(base:Dictionary) -> bool:
	ensure()
	if base.is_empty() or active_fixture_locked() or not weekly_drill_ticket.is_empty() or not Lifecycle.can_retire(base,current):
		return false
	var next:=current.duplicate(true)
	next.start_age=Lifecycle.start_age(base,next)
	var final_age:=Lifecycle.age(base,next)
	var archived:=Depth.archive_result(next,season_average(next))
	var archive:=Depth.clean_archive(next.get("season_archive",[]))
	if not archived.is_empty() and not archive.any(func(record):return int(record.season)==int(archived.season) and str(record.club)==str(archived.club)):
		archive.append(archived)
	next.season_archive=archive.slice(-Depth.ARCHIVE_LIMIT)
	SeasonJourney.archive_finished(next)
	next.retirement={"age":final_age,"season":int(next.league.season),"club":str(next.club),"reason":"age_limit" if final_age>=Lifecycle.FINAL_AGE else "choice"}
	next.story_pending={}
	next.story_tactic=""
	var story:=Interview.for_state(next)
	story.pending={}
	story.promise={}
	next.journey_story=story
	next.stage="retired"
	next.message="%d yaşında futbol kariyerini tamamladın. Tüm kayıtların, kazancın, kupaların ve sezonların burada."%final_age
	story_log(next,next.message)
	update_milestones(next)
	if not persist(next): return false
	clear_resume()
	return true

static func new_season() -> bool:
	ensure()
	# Only explicit renewal/stay accepts the first offer. Transfers require selection.
	var available:=offers(Profile.current,current)
	return accept_contract(Profile.current,available[0].id) if not available.is_empty() else false

static func forfeit_active_match()->bool:
	if not active_fixture_locked() or current.get("stage","")=="retired": return false
	var kind:=str(session.get("kind",""))
	if session.get("club","")!=current.get("club","") or int(session.get("serial",-1))!=int(current.matches)+int(current.academy_matches)+1: return false
	if session.has("fixture_lock") and session.fixture_lock!=fixture_lock(current,kind): return false
	var next:=current.duplicate(true)
	var message:="Maçtan ayrıldın. Kişisel maç istatistiği, XP veya prim verilmedi."
	match kind:
		"starter","bench":
			if next.stage!="professional": return false
			var fixture:=League.next_fixture(next.league,next.club)
			if fixture.is_empty() or (session.has("opponent") and session.opponent!=fixture.opponent): return false
			var prior_round:=int(next.league.round)
			next.league=League.advance(next.league,next.club,[0,3])
			if int(next.league.round)!=prior_round+1: return false
			var role:=str(Profile.current.get("role","ST"))
			SeasonJourney.record(next,prior_round,"forfeit",{},role,0.0,{})
			Office.advance(current,next,"forfeit",{},role,{})
			advance_depth(next,false,false,0.0)
			season_personal_awards(next)
			message="Lig maçı hükmen 0-3 kaybedildi. Fikstür ilerledi; kişisel maç istatistiği, XP veya prim verilmedi."
			# Regular calendar wage, if due, is not a match or performance reward.
			var salary:=int(next.contract.get("salary",0))
			var wages:=salary if int(next.league.round)%4==0 else (roundi(salary*0.5) if next.league.round==League.WEEKS else 0)
			next.wallet=clampi(int(next.wallet)+wages,0,2000000000)
			next.earnings=clampi(int(next.earnings)+wages,0,2000000000)
			if wages>0: message+=" • Sözleşme maaşı ₺%d"%wages
			if next.league.finished:
				var rows:=League.standings(next.league)
				if not rows.is_empty() and rows[0].id==next.club: trophy(next,"league","Lig şampiyonu",next.club)
		"club_cup","national":
			if next.stage!="professional": return false
			var comp:Dictionary=next.get(kind,{})
			var identity:=str(comp.get("country",next.club)) if kind=="national" else str(next.club)
			var fixture:=Competitions.cup_fixture(comp,int(next.league.round),kind,next.club,identity)
			if fixture.is_empty() or (session.has("opponent") and session.opponent!=fixture.opponent): return false
			next[kind]=Competitions.result(comp,[0,3],identity,fixture.opponent)
			message="Kupa maçı hükmen 0-3 kaybedildi; turnuvadan elendin. Kişisel maç istatistiği, XP veya prim verilmedi."
		"trial":
			if next.stage!="academy": return false
			next.academy_matches+=1
			next.trial_count+=1
			# Failed attempt, no invented played grade or engagement.
			if int(next.trial_count)>=2:
				next.trial_count=0
				next.trial_sum=0.0
				next.trial_engaged=0
				message="Seçmeler tamamlanamadı. İki seçme hakkı sona erdi; yeniden seçmelere katılmalısın."
			else: message="Seçme hakkından ayrıldın. Bu deneme başarısız sayıldı; kişisel puan veya XP yok."
		"reserve":
			if next.stage!="professional": return false
			next.academy_matches+=1
			message="Rezerv karşılaşmasından ayrıldın. Kişisel maç istatistiği veya XP verilmedi."
		_: return false
	if next.stage=="professional" and kind!="national":
		next.trust=maxi(0,int(next.trust)-3)
	next.message=message
	story_log(next,message)
	if not persist(next): return false
	session={}
	clear_resume()
	return true

static func abandon() -> bool:
	if current.get("stage","")=="retired": return session.is_empty()
	if session.is_empty():
		return true
	var next:=current.duplicate(true)
	if next.stage=="professional" and session.kind!="national":
		next.trust=maxi(0,next.trust-3)
	next.message="Maçtan ayrıldın; maç sonucu ve istatistikler kaydedilmedi."
	if not persist(next):
		return false
	session={}
	clear_resume()
	return true
