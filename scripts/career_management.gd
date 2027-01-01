extends RefCounted
## Offline career management. All market advice is computed from real offer
## terms and positional evidence; no outside services or invented match stats.
const Selection=preload("res://scripts/career_selection.gd")
const Journey=preload("res://scripts/career_season_journey.gd")
const Competitions=preload("res://scripts/competitions.gd")
const League=preload("res://scripts/league.gd")
const PRIORITIES:=["minutes","earnings","development"]
const PRIORITY_NAMES:=["Oyun süresi","Kazanç","Gelişim"]
const AWARDS:={"role_excellence":"Mevki başarı ödülü","season_consistency":"Sezon istikrar ödülü"}

static func clean_priority(raw:Variant)->String:
	return str(raw) if raw in PRIORITIES else "minutes"

static func clean_loan(raw:Dictionary,club:String,season:int,club_ids:Array)->Dictionary:
	if raw.is_empty() or str(raw.get("borrower",""))!=club or str(raw.get("parent",""))==club or not str(raw.get("parent","")) in club_ids:
		return {}
	for key in ["season","parent_salary","parent_remaining","parent_trust"]:
		if not Journey.number(raw.get(key,null)): return {}
	if int(raw.season)!=season or int(raw.parent_salary)<1000 or int(raw.parent_salary)>1000000 or int(raw.parent_remaining)<2 or int(raw.parent_remaining)>4: return {}
	return {"parent":str(raw.parent),"borrower":club,"season":season,"parent_salary":int(raw.parent_salary),"parent_remaining":int(raw.parent_remaining),"parent_trust":clampi(int(raw.parent_trust),0,100)}

static func clean_callup(raw:Dictionary,season:int)->Dictionary:
	if raw.is_empty() or not Journey.number(raw.get("season",null)) or int(raw.season)!=season or not str(raw.get("country","")) in Competitions.COUNTRIES or not str(raw.get("status","")) in ["accepted","declined"] or not Journey.number(raw.get("week",null)): return {}
	var week:=int(raw.week)
	if week<4 or week>League.WEEKS: return {}
	return {"season":season,"country":str(raw.country),"week":week,"status":str(raw.status)}

static func loan_candidates(state:Dictionary,base:Dictionary,gen:int,average:float,clubs:Array)->Array:
	# Genuine low playing time despite an adequate recent level, not a
	# fictitious old history. Loans move down the modeled depth chart.
	var role:=str(base.get("role","ST"))
	var form:=Selection.evidence(state,role,false)
	var parent:=str(state.club)
	var depth:=Selection.depth_target(parent,role)
	if form.fixtures<3 or form.measured<2 or form.appearances<2 or form.starts>=3 or form.grade<5.7 or average<5.7 or int(state.trust)<30: return []
	var salary:=int(state.contract.get("salary",0))
	var season:=int(state.league.season)
	var remaining:=maxi(2,int(state.contract.get("seasons",1))-1)
	var out:Array=[]
	for c in clubs:
		var id:=str(c.id)
		var target:=Selection.depth_target(id,role)
		if id==parent or target>depth-4 or gen<int(c.get("min_gen",50)) or gen<target-6 or form.points<target-12: continue
		out.append({"id":"loan:%s:%d"%[id,season],"club":id,"kind":"loan","salary":salary,"years":1,"bonus":0,"parent":parent,"parent_remaining":remaining,"parent_extension":remaining>int(state.contract.get("seasons",1))-1,"depth_relief":depth-target,"recent":form})
	out.sort_custom(func(a,b): return int(a.depth_relief)>int(b.depth_relief) if a.depth_relief!=b.depth_relief else str(a.club)<str(b.club))
	return out.slice(0,3)

static func return_offer(state:Dictionary)->Dictionary:
	var loan:Dictionary=state.loan
	return {"id":"return:%d"%int(state.league.season),"club":loan.parent,"kind":"return","salary":loan.parent_salary,"years":int(loan.parent_remaining)-1,"bonus":0}

static func return_trust(loan:Dictionary,state:Dictionary,average:float)->int:
	var tracker:=Journey.clean_tracker(state.get("season_journey",{}),str(state.club),int(state.league.season),League.WEEKS)
	var review:=Journey.evaluate(tracker,true)
	# Loan only contributes an actual, meaningful number of appearances.
	var shift:=clampi(roundi((average-6.3)*8.0),-10,12) if int(review.get("rated",0))>=4 else -3
	return clampi(int(loan.parent_trust)+shift,30,90)

static func assess_offer(offer:Dictionary,state:Dictionary,base:Dictionary,gen:int)->Dictionary:
	var priority:=clean_priority(state.get("agent_priority","minutes"))
	var role:=str(base.get("role","ST"))
	var old_depth:=Selection.depth_target(str(state.club),role)
	var depth:=Selection.depth_target(str(offer.club),role)
	var headroom:=gen-depth
	var salary:=float(offer.salary)
	var promise:=str(offer.get("expectation",{}).get("role",""))
	var security:=int(offer.years)+(1 if offer.kind=="loan" else 0)
	var playing:=float(headroom)*3.5+float({"starter":20,"rotation":9,"development":0}.get(promise,0))+(10.0 if offer.kind=="loan" else 0.0)
	var score:=playing+float(security)*2.0+salary/30000.0
	var reason:="GEN / mevki rekabeti farkı %+d • hedeflenen rol: %s."%[headroom,{"starter":"İlk 11 adayı","rotation":"Rotasyon","development":"Gelişim"}.get(promise,"Kadro rekabeti")]
	if priority=="earnings":
		score=salary*12*float(offer.years)+float(offer.bonus)
		reason="Mevcut teklifte toplam sözleşme maaşı ve imza primi ₺%d."%roundi(score)
	elif priority=="development":
		score=float(depth-old_depth)*1.8+float(headroom)*1.2+float(security)*4.0+(12.0 if offer.kind=="loan" else 0.0)
		reason="Mevki rekabeti ve sözleşme güvencesi birlikte değerlendirildi."
	return {"score":score,"reason":reason,"priority":priority,"headroom":headroom,"depth":depth,"contract_total":roundi(salary*12*float(offer.years)+float(offer.bonus))}

static func recommend(offers:Array,state:Dictionary,base:Dictionary,gen:int)->Dictionary:
	var best:Dictionary={}
	var best_score:=-INF
	for offer in offers:
		var evaluated:=assess_offer(offer,state,base,gen)
		if float(evaluated.score)>best_score:
			best_score=float(evaluated.score)
			best={"id":str(offer.id),"club":str(offer.club),"kind":str(offer.kind),"reason":evaluated.reason,"priority":evaluated.priority}
	return best

static func personal_awards(state:Dictionary)->Array:
	var league:Dictionary=state.get("league",{})
	if not league.get("finished",false): return []
	var tracker:=Journey.clean_tracker(state.get("season_journey",{}),str(state.club),int(league.season),int(league.round))
	# An older partially tracked save never retroactively wins a whole-season prize.
	if tracker.is_empty() or int(tracker.start_week)!=1 or tracker.entries.size()!=League.WEEKS: return []
	var review:=Journey.evaluate(tracker,true)
	var awards:Array=[]
	if int(review.role_rated)>=8 and int(review.position_measured)>=8 and int(review.tasks_passed)>=7 and float(review.average)>=6.8:
		awards.append("role_excellence")
	if int(review.rated)>=10:
		var quality:=0
		for entry in tracker.entries:
			if float(entry.grade)>=7.0: quality+=1
		if quality>=9: awards.append("season_consistency")
	return awards
