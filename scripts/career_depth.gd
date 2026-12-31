extends RefCounted
## Seasonal objectives/contract promises are evaluated only from played league
## fixtures. Optional schema-3 fields migrate empty in pre-depth careers.
const League=preload("res://scripts/league.gd")
const CLUB_RANK_TARGETS:={"kayisdagi":6,"atasehir":6,"marmara":5,"bogaz":5,"giresun":4,"liman":4,"anadolu":4,"birlik":3,"zirve":1}
const ROLE_LABELS:={"starter":"İlk 11 adayı","rotation":"Rotasyon oyuncusu","development":"Gelişim oyuncusu"}
const ARCHIVE_LIMIT:=32 # enough for every season from age 16 through retirement
const CLUB_BASE_POWER:={"kayisdagi":54,"atasehir":55,"marmara":56,"bogaz":59,"giresun":61,"liman":63,"anadolu":64,"birlik":70,"zirve":74}

static func valid_numbers(raw:Dictionary,fields:Array)->bool:
	for key in fields:
		if not raw.has(key): continue
		var number=raw[key]
		if not (number is int or number is float) or not is_finite(float(number)):
			return false
	return true

static func new_objective(club:String,season:int)->Dictionary:
	return {"club":club,"season":season,"target_rank":int(CLUB_RANK_TARGETS.get(club,5)),"target_appearances":7,"appearances":0,"status":"active"}

static func clean_objective(raw:Dictionary,club:String,season:int)->Dictionary:
	if raw.is_empty() or not valid_numbers(raw,["season","target_rank","target_appearances","appearances"]) or str(raw.get("club",""))!=club or int(raw.get("season",0))!=season or not str(raw.get("status","")) in ["active","passed","missed","insufficient"]:
		return {}
	return {"club":club,"season":season,"target_rank":clampi(int(raw.get("target_rank",5)),1,8),"target_appearances":clampi(int(raw.get("target_appearances",7)),1,League.WEEKS),"appearances":clampi(int(raw.get("appearances",0)),0,League.WEEKS),"status":str(raw.status)}

static func offer_role(gen:int,min_gen:int,average:float,trust:int,scout:Dictionary)->Dictionary:
	var measured:=int(scout.get("samples",0))>=3
	var evidence:=int(scout.get("points",0)) if measured else roundi(clampf(average*10.0,0.0,100.0))
	var role:="development"
	if gen>=min_gen+7 and average>=7.0 and trust>=65 and evidence>=67:
		role="starter"
	elif gen>=min_gen+2 and average>=6.3 and evidence>=57:
		role="rotation"
	var appearances:int={"starter":4,"rotation":3,"development":2}[role]
	var starts:int=3 if role=="starter" else 0
	var target_grade:float={"starter":6.6,"rotation":6.2,"development":6.0}[role]
	return {"role":role,"label":ROLE_LABELS[role],"deadline":5,"target_appearances":appearances,"target_starts":starts,"target_average":target_grade}

static func new_promise(offer:Dictionary,club:String,season:int)->Dictionary:
	var expectation:Dictionary=offer.get("expectation",{})
	if expectation.is_empty() or not ROLE_LABELS.has(str(expectation.get("role",""))):
		return {}
	return {"club":club,"season":season,"role":expectation.role,"deadline":int(expectation.deadline),"target_appearances":int(expectation.target_appearances),"target_starts":int(expectation.target_starts),"target_average":float(expectation.target_average),"appearances":0,"starts":0,"rating_sum":0.0,"status":"active","rest_extensions":0}

static func clean_promise(raw:Dictionary,club:String,season:int)->Dictionary:
	if raw.is_empty() or not valid_numbers(raw,["season","deadline","target_appearances","target_starts","target_average","appearances","starts","rating_sum","rest_extensions"]) or str(raw.get("club",""))!=club or int(raw.get("season",0))!=season or not ROLE_LABELS.has(str(raw.get("role",""))) or not str(raw.get("status","")) in ["active","passed","missed"]:
		return {}
	var appearances:=clampi(int(raw.get("appearances",0)),0,7)
	return {"club":club,"season":season,"role":str(raw.role),"deadline":clampi(int(raw.get("deadline",5)),1,7),"target_appearances":clampi(int(raw.get("target_appearances",3)),1,5),"target_starts":clampi(int(raw.get("target_starts",0)),0,5),"target_average":clampf(float(raw.get("target_average",6.2)),3.0,10.0),"appearances":appearances,"starts":clampi(int(raw.get("starts",0)),0,appearances),"rating_sum":clampf(float(raw.get("rating_sum",0.0)),0.0,appearances*10.0),"status":str(raw.status),"rest_extensions":clampi(int(raw.get("rest_extensions",0)),0,2)}

static func signing_trust(previous:int,role:String)->int:
	match role:
		"starter": return clampi(66+roundi((previous-65)*0.30),65,75)
		"rotation": return clampi(roundi(previous*0.72),48,63)
		_: return clampi(roundi(previous*0.65),38,55)

static func expectation_text(offer:Dictionary)->String:
	var expectation:Dictionary=offer.get("expectation",{})
	if expectation.is_empty(): return ""
	var text:="%s • ilk %d hafta: %d maç" % [expectation.label,expectation.deadline,expectation.target_appearances]
	if int(expectation.target_starts)>0:
		text+=" (%d ilk 11)" % int(expectation.target_starts)
	return text+" • %.1f ortalama" % float(expectation.target_average)

static func promise_text(raw:Dictionary)->String:
	if raw.is_empty(): return ""
	var average:float=float(raw.rating_sum)/maxi(1,int(raw.appearances))
	var status_text:String={"active":"Devam ediyor","passed":"Başarıldı","missed":"Gerçekleşmedi"}.get(raw.status,"")
	return "%s • %s | %d/%d maç, %d/%d ilk 11, %.1f/%.1f ort. • %d. hafta" % [ROLE_LABELS.get(raw.role,"Kadro hedefi"),status_text,raw.appearances,raw.target_appearances,raw.starts,raw.target_starts,average,raw.target_average,raw.deadline]

static func objective_text(state:Dictionary)->String:
	var objective:Dictionary=state.get("season_objective",{})
	if objective.is_empty(): return ""
	var row:=League.row_for(state.get("league",{}),str(state.get("club","")))
	var target_text:="Şampiyonluk" if int(objective.target_rank)==1 else ("İlk %d" % int(objective.target_rank))
	var status_text:String={"active":"Devam ediyor","passed":"Başarıldı","missed":"Gerçekleşmedi","insufficient":"Katılım yetersiz"}.get(objective.status,"")
	var rank_text:="—" if int(row.get("played",0))==0 else str(row.get("rank",0))
	return "%s • sıra %s • %d/%d maç • %s" % [target_text,rank_text,objective.appearances,objective.target_appearances,status_text]

static func objective_result(state:Dictionary,played:bool)->String:
	var objective:Dictionary=state.get("season_objective",{})
	if objective.is_empty() or objective.status!="active":
		return ""
	if played: objective.appearances=min(League.WEEKS,int(objective.appearances)+1)
	if not state.league.get("finished",false): return ""
	var row:=League.row_for(state.league,state.club)
	if row.is_empty(): return ""
	if int(objective.appearances)<int(objective.target_appearances):
		objective.status="insufficient"
		return "Sezon hedefi: %d. sıra; kişisel değerlendirme için yeterli lig katılımı olmadı." % int(row.rank)
	var passed:bool=int(row.rank)<=int(objective.target_rank)
	objective.status="passed" if passed else "missed"
	var before:=int(state.trust)
	state.trust=clampi(before+(5 if passed else -3),0,100)
	return "Sezon hedefi %s: %d. sıra • teknik direktör güveni %+d." % ["başarıldı" if passed else "gerçekleşmedi",row.rank,int(state.trust)-before]

static func promise_result(state:Dictionary,played:bool,started:bool,grade:float,injury_rest:bool=false)->String:
	var promise:Dictionary=state.get("contract_promise",{})
	if promise.is_empty() or promise.status!="active":
		return ""
	if injury_rest and int(promise.rest_extensions)<2:
		promise.deadline=mini(7,int(promise.deadline)+1)
		promise.rest_extensions=int(promise.rest_extensions)+1
	if played:
		promise.appearances=int(promise.appearances)+1
		promise.starts=int(promise.starts)+(1 if started else 0)
		promise.rating_sum=float(promise.rating_sum)+clampf(grade,0.0,10.0)
	if int(state.league.round)<int(promise.deadline) and not state.league.get("finished",false):
		return ""
	var average:=float(promise.rating_sum)/maxi(1,int(promise.appearances))
	var passed:bool=int(promise.appearances)>=int(promise.target_appearances) and int(promise.starts)>=int(promise.target_starts) and average>=float(promise.target_average)
	promise.status="passed" if passed else "missed"
	var before:=int(state.trust)
	state.trust=clampi(before+(6 if passed else -4),0,100)
	return "Sözleşme hedefi %s: %d maç, %d ilk 11, %.1f ortalama • güven %+d." % ["başarıldı" if passed else "gerçekleşmedi",promise.appearances,promise.starts,average,int(state.trust)-before]

static func archive_result(state:Dictionary,average:float)->Dictionary:
	var row:=League.row_for(state.get("league",{}),str(state.get("club","")))
	if row.is_empty() or not state.league.get("finished",false):
		return {}
	var personal:Dictionary=state.get("season_form",{})
	var measured_rating:bool=int(personal.get("appearances",0))>0 if personal.has("appearances") else int(personal.get("matches",0))>0
	return {"season":int(state.league.season),"club":str(state.club),"rank":int(row.rank),"points":int(row.points),"gf":int(row.gf),"ga":int(row.ga),"matches":int(personal.get("appearances",0)),"appearances_known":personal.has("appearances"),"average_known":measured_rating,"goals":int(personal.get("goals",0)),"assists":int(personal.get("assists",0)),"average":snappedf(clampf(average,0.0,10.0),0.1) if measured_rating else 0.0,"objective":str(state.get("season_objective",{}).get("status",""))}

static func clean_archive(raw:Array)->Array:
	var result:Array=[]
	for entry in raw.slice(-ARCHIVE_LIMIT):
		if not entry is Dictionary or not (entry.get("club") is String) or str(entry.club).is_empty() or not valid_numbers(entry,["season","rank","points","gf","ga","matches","goals","assists","average"]): continue
		if int(entry.get("season",0))<1 or int(entry.get("rank",0))<1: continue
		var status:=str(entry.get("objective",""))
		if status not in ["","active","passed","missed","insufficient"]: status=""
		result.append({"season":clampi(int(entry.season),1,999),"club":str(entry.club),"rank":clampi(int(entry.rank),1,8),"points":clampi(int(entry.get("points",0)),0,42),"gf":clampi(int(entry.get("gf",0)),0,1386),"ga":clampi(int(entry.get("ga",0)),0,1386),"matches":clampi(int(entry.get("matches",0)),0,League.WEEKS),"appearances_known":bool(entry.get("appearances_known",false)),"average_known":bool(entry.get("average_known",false)),"goals":clampi(int(entry.get("goals",0)),0,1386),"assists":clampi(int(entry.get("assists",0)),0,1386),"average":snappedf(clampf(float(entry.get("average",0.0)),0.0,10.0),0.1),"objective":status})
	return result
