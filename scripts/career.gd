extends RefCounted

const FILE:="user://career_v1.json"
const CLUBS:=[
	{"id":"marmara","name":"Marmara Yıldızları","level":"Yerel akademi","threshold":6.25,"salary":12500,"color":"#277bad"},
	{"id":"bogaz","name":"Boğaz Akademi","level":"Bölgesel akademi","threshold":6.65,"salary":21500,"color":"#257c65"},
	{"id":"liman","name":"Kuzey Liman SK","level":"Seçkin akademi","threshold":7.15,"salary":32000,"color":"#8454b3"}
]
static var current:Dictionary={}
static var session:Dictionary={}
static var save_path:=FILE

static func fresh() -> Dictionary:
	return {"stage":"academy","club":"","trial_count":0,"trial_sum":0.0,"trial_engaged":0,"academy_matches":0,
		"trust":45,"matches":0,"starts":0,"sub_apps":0,"goals":0,"assists":0,"rating_sum":0.0,
		"contract":{},"last":{},"message":"Bir akademi seç ve sahada kendini göster."}

static func club(id:String) -> Dictionary:
	for c in CLUBS:
		if c.id==id:
			return c
	return {}

static func save(state:Dictionary,path:String=FILE) -> bool:
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify({"schema":1,"career":state}))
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
	if not d.stage in ["academy","offer","professional"] or (d.club!="" and club(d.club).is_empty()):
		return fresh()
	if d.stage!="academy" and d.club=="":
		return fresh()
	d.trust=clampi(d.trust,0,100)
	d.trial_count=clampi(d.trial_count,0,2)
	d.trial_engaged=clampi(d.trial_engaged,0,d.trial_count)
	return d

static func ensure() -> void:
	if current.is_empty():
		current=load_saved(save_path)

static func persist(next:Dictionary) -> bool:
	if not save(next,save_path):
		return false
	current=next
	return true

static func choose(id:String) -> bool:
	ensure()
	if current.stage!="academy" or not session.is_empty() or club(id).is_empty():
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
	if state.stage=="academy":
		return "trial"
	if state.stage=="offer":
		return "offer"
	if state.trust>=65:
		return "starter"
	if state.trust>=30:
		return "bench"
	return "reserve"

static func begin() -> bool:
	ensure()
	if not session.is_empty() or club(current.club).is_empty() or current.stage=="offer":
		return false
	session={"kind":selection(current),"club":current.club,"serial":current.matches+current.academy_matches+1}
	return true

static func events() -> Dictionary:
	return {"seconds":0.0,"goals":0,"assists":0,"shots":0,"pass_attempts":0,"pass_completed":0,"recoveries":0,
		"losses":0,"saves":0,"fouls":0,"distance":0.0}

static func involved(e:Dictionary) -> int:
	return int(e.get("pass_completed",0))+int(e.get("recoveries",0))+int(e.get("shots",0))+int(e.get("saves",0))

static func rating(e:Dictionary,role:String,result:int) -> float:
	var duration:=float(e.get("seconds",0))
	if duration<1.0:
		return 0.0
	var attempts:=int(e.get("pass_attempts",0))
	var complete:=int(e.get("pass_completed",0))
	var defensive:=role in ["GK","CB","LB","RB","DM"]
	var grade:=5.8
	grade+=minf(0.8,complete*0.10)
	if attempts>0:
		grade+=0.65*(float(complete)/attempts-0.55)
	grade+=minf(0.9,int(e.get("recoveries",0))*(0.24 if defensive else 0.14))
	grade+=minf(2.5,int(e.get("goals",0))*1.05+int(e.get("assists",0))*0.7+int(e.get("saves",0))*0.55)
	grade+=minf(0.35,int(e.get("shots",0))*0.08)
	grade-=minf(1.6,int(e.get("losses",0))*0.12+int(e.get("fouls",0))*0.3)
	grade+=0.12*result if involved(e)>0 else -0.25
	return snappedf(clampf(grade,3.0,10.0),0.1)

static func apply_result(state:Dictionary,kind:String,e:Dictionary,role:String,score:Array) -> Dictionary:
	var next:=state.duplicate(true)
	var result:=signi(int(score[0])-int(score[1]))
	var grade:=rating(e,role,result)
	var engagement:=involved(e)
	var meaningful:=float(e.get("seconds",0))>=25 and engagement>=2
	var delta:=clampi(roundi((grade-6.3)*9),-12,14) if meaningful else -6
	next.last={"rating":grade,"score":score.duplicate(),"stats":e.duplicate(true),"kind":kind,"trust_change":delta}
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
	return next

static func finish(e:Dictionary,role:String,score:Array) -> bool:
	if session.is_empty():
		return false
	var next:=apply_result(current,session.kind,e,role,score)
	if not persist(next):
		return false
	session={}
	return true

static func sign_offer() -> bool:
	ensure()
	if current.stage!="offer":
		return false
	var c:=club(current.club)
	var next:=current.duplicate(true)
	next.stage="professional"
	next.contract={"salary":c.salary,"seasons":1,"club":current.club}
	next.trust=clampi(next.trust,48,72)
	next.message="İlk profesyonel sözleşmeni imzaladın. Forma rekabeti başladı."
	return persist(next)

static func abandon() -> bool:
	if session.is_empty():
		return true
	var next:=current.duplicate(true)
	if next.stage=="professional":
		next.trust=maxi(0,next.trust-3)
	next.message="Maçtan ayrıldın; maç sonucu ve istatistikler kaydedilmedi."
	if not persist(next):
		return false
	session={}
	return true
