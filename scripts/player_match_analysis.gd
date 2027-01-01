extends RefCounted
const Profile=preload("res://scripts/profile.gd")
## Bounded, optional observation of real controlled-player actions. Never
## consulted by match physics, player selection, ratings, XP or transfers.
const RoleForm=preload("res://scripts/career_role.gd")
const GRID_X:=8
const GRID_Z:=12
const PASS_LIMIT:=64
const SHOT_LIMIT:=32
const MAX_SECONDS:=1200.0
const MAX_ACTIONS:=4096
const PASS_RESULTS:=["pending","complete","intercepted","self","deflected","out","offside","goal","interrupted"]
const SHOT_RESULTS:=["pending","goal","save","blocked","post","miss","out","corner","control","interrupted"]
const ROLE_NAMES:=Profile.ROLE_NAMES

static func fresh()->Dictionary:
	var heat:Array=[]
	heat.resize(GRID_X*GRID_Z)
	heat.fill(0.0)
	return {"schema":1,"heat":heat,"outside_seconds":0.0,"position_sum":0.0,"position_seconds":0.0,
		"passes":[],"shots":[],"pending":"","pass_attempts":0,"shot_attempts":0,"pass_completed":0,"goals":0,"role":"ST"}

static func numeric(value:Variant)->bool:
	return (value is int or value is float) and is_finite(float(value))

static func bounded(raw:Variant,maximum:float)->float:
	return clampf(float(raw),0.0,maximum) if numeric(raw) else 0.0

static func point(p:Vector3)->Array:
	if not p.is_finite() or absf(p.x)>70.0 or absf(p.z)>90.0: return []
	# Exact pitch coordinates; unrepresentable endpoints remain unknown.
	return [snappedf(p.x,0.01),snappedf(p.z,0.01)]

static func clean_point(raw:Variant)->Array:
	if not raw is Array or raw.size()!=2 or not numeric(raw[0]) or not numeric(raw[1]): return []
	if absf(float(raw[0]))>70.0 or absf(float(raw[1]))>90.0: return []
	return [float(raw[0]),float(raw[1])]

static func cell_index(p:Vector3)->int:
	if not p.is_finite() or absf(p.x)>34.0 or absf(p.z)>52.5: return -1
	var x:=clampi(floori((p.x+34.0)/68.0*GRID_X),0,GRID_X-1)
	var z:=clampi(floori((p.z+52.5)/105.0*GRID_Z),0,GRID_Z-1)
	return z*GRID_X+x

static func sample(data:Dictionary,position:Vector3,seconds:float,role:String,position_score:float)->void:
	if not position.is_finite() or not is_finite(seconds) or seconds<=0.0 or seconds>0.25: return
	data.role=role if role in ROLE_NAMES else "ST"
	if float(data.position_seconds)>=MAX_SECONDS: return
	data.position_seconds+=seconds
	data.position_sum+=seconds*clampf(position_score,0.0,1.0)
	var index:=cell_index(position)
	if index>=0: data.heat[index]=float(data.heat[index])+seconds
	else: data.outside_seconds+=seconds

static func begin(data:Dictionary,kind:String,origin:Vector3,target:Vector3,minute:int)->void:
	if kind not in ["pass","shot"]: return
	var from:=point(origin)
	if from.is_empty(): return
	if data.pending!="": finish(data,"interrupted",origin)
	var key:="passes" if kind=="pass" else "shots"
	var count_key:="pass_attempts" if kind=="pass" else "shot_attempts"
	var limit:=PASS_LIMIT if kind=="pass" else SHOT_LIMIT
	var rows:Array=data[key]
	if int(data[count_key])>=MAX_ACTIONS: return
	data[count_key]=int(data[count_key])+1
	rows.append({"origin":from,"aim":point(target),"end":[],"minute":clampi(minute,0,120),"result":"pending","post":[]})
	if rows.size()>limit: rows.pop_front()
	data.pending=kind

static func finish(data:Dictionary,outcome:String,location:Vector3)->void:
	var kind:String=data.get("pending","")
	if kind not in ["pass","shot"]: return
	var rows:Array=data.passes if kind=="pass" else data.shots
	if rows.is_empty() or rows.back().result!="pending":
		data.pending=""
		return
	var row:Dictionary=rows.back()
	var allowed:=PASS_RESULTS if kind=="pass" else SHOT_RESULTS
	if outcome not in allowed or outcome=="pending": outcome="interrupted"
	row.result=outcome
	var endpoint:=point(location)
	row.end=row.post.duplicate() if outcome=="post" and not row.post.is_empty() else endpoint
	if kind=="pass" and outcome=="complete": data.pass_completed=int(data.pass_completed)+1
	if kind=="shot" and outcome=="goal": data.goals=int(data.goals)+1
	data.pending=""

static func post(data:Dictionary,location:Vector3)->void:
	if data.get("pending","")=="shot" and not data.shots.is_empty():
		var row:Dictionary=data.shots.back()
		if row.result=="pending": row.post=point(location)

static func heat_total(data:Dictionary)->float:
	var total:=0.0
	for v in data.get("heat",[]): total+=float(v)
	return total

static func has_measurement(raw:Variant)->bool:
	return raw is Dictionary and numeric(raw.get("schema",null)) and int(raw.schema)==1 and (bounded(raw.get("position_seconds",0.0),MAX_SECONDS)>0.0 or bounded(raw.get("pass_attempts",0),MAX_ACTIONS)+bounded(raw.get("shot_attempts",0),MAX_ACTIONS)>0)

# JSON-safe and bounded. Older saves have no field and remain empty;
# malformed rows/unknown coordinates never become fabricated zero points.
static func clean(raw:Variant,keep_pending:bool=false)->Dictionary:
	if not raw is Dictionary or not numeric(raw.get("schema",null)) or int(raw.schema)!=1: return {}
	var out:=fresh()
	var cells:Variant=raw.get("heat",[])
	if not cells is Array or cells.size()!=GRID_X*GRID_Z: return {}
	var total:=0.0
	for i in range(cells.size()):
		if not numeric(cells[i]) or float(cells[i])<0.0: return {}
		out.heat[i]=minf(float(cells[i]),MAX_SECONDS)
		total+=float(out.heat[i])
	var outside:=bounded(raw.get("outside_seconds",0.0),MAX_SECONDS)
	if total+outside>MAX_SECONDS+0.5: return {}
	out.outside_seconds=outside
	# Every eligible tick is accounted for either inside or outside the pitch.
	out.position_seconds=total+outside
	out.position_sum=bounded(raw.get("position_sum",0.0),out.position_seconds)
	out.role=str(raw.get("role","ST")) if str(raw.get("role","ST")) in ROLE_NAMES else "ST"
	for kind in ["pass","shot"]:
		var key:="passes" if kind=="pass" else "shots"
		var source:Variant=raw.get(key,[])
		var limit:=PASS_LIMIT if kind=="pass" else SHOT_LIMIT
		var allowed:=PASS_RESULTS if kind=="pass" else SHOT_RESULTS
		if not source is Array: continue
		for entry in source.slice(-limit):
			if not entry is Dictionary: continue
			var origin:=clean_point(entry.get("origin",[]))
			if origin.is_empty(): continue
			var result:=str(entry.get("result",""))
			if result not in allowed: continue
			var endpoint:=clean_point(entry.get("end",[]))
			if result=="pending" and not keep_pending: result="interrupted"
			# Unknown means unknown; no endpoint may be synthesized.
			out[key].append({"origin":origin,"aim":clean_point(entry.get("aim",[])),"end":endpoint,
				"post":clean_point(entry.get("post",[])),"minute":int(bounded(entry.get("minute",0),120.0)),"result":result})
	var pending_kind:=str(raw.get("pending",""))
	for key in ["passes","shots"]:
		for i in range(out[key].size()):
			var row:Dictionary=out[key][i]
			if row.result=="pending":
				if keep_pending and i==out[key].size()-1 and pending_kind==("pass" if key=="passes" else "shot") and out.pending=="":
					out.pending=pending_kind
				else: row.result="interrupted"
	var known_passes:int=out.passes.size()
	var known_shots:int=out.shots.size()
	var completes:=0
	var goals:=0
	for row in out.passes: completes+=1 if row.result=="complete" else 0
	for row in out.shots: goals+=1 if row.result=="goal" else 0
	out.pass_attempts=maxi(known_passes,int(bounded(raw.get("pass_attempts",0),MAX_ACTIONS)))
	out.shot_attempts=maxi(known_shots,int(bounded(raw.get("shot_attempts",0),MAX_ACTIONS)))
	out.pass_completed=clampi(int(bounded(raw.get("pass_completed",0),MAX_ACTIONS)),completes,completes+int(out.pass_attempts)-known_passes)
	out.goals=clampi(int(bounded(raw.get("goals",0),MAX_ACTIONS)),goals,goals+int(out.shot_attempts)-known_shots)
	return out if has_measurement(out) else {}

static func result_label(result:String)->String:
	return str({"complete":"Başarılı","intercepted":"Rakip kontrolü","self":"Kendi kontrolü","deflected":"Sekme / temas","out":"Saha dışı","offside":"Ofsayt","goal":"Gol","save":"Kaleci kurtarışı","blocked":"Blok","post":"Direk","miss":"Dışarı","corner":"Korner","control":"Top kontrol edildi","interrupted":"Kesildi / bilinmiyor","pending":"Sürüyor"}.get(result,"Bilinmiyor"))

static func coach_lines(data:Dictionary,stats:Dictionary,kind:String,grade:float,career:bool)->PackedStringArray:
	var role:=str(data.get("role","ST"))
	var duration:=float(data.get("position_seconds",0.0))
	var position:=roundi(float(data.get("position_sum",0.0))/maxf(0.001,duration)*100.0) if duration>=2.0 else -1
	var task:=RoleForm.assignment(role,kind)
	var result:=PackedStringArray(["MEVKİ • "+str(ROLE_NAMES.get(role,role)),str(task.title)])
	# Official career evaluation continues to use its original measured
	# event counters and existing dynamic position scoring, unchanged.
	if career:
		var assessment:=RoleForm.evaluation(stats,role,kind,grade)
		result.append("%s: %d / %d"%[assessment.metric,assessment.actual,assessment.target])
		result.append("Konum: %d / 100 • Hedef %d"%[assessment.position,assessment.zone_target] if int(assessment.position)>=0 else "Konum için yeterli süre yok.")
		result.append("Teknik direktör: "+("Görev başarılı" if assessment.passed else "Görev tamamlanmadı") if assessment.measured else "Kesin görev değerlendirmesi için yeterli katılım yok.")
	else:
		result.append("Konum: %d / 100 • Gerçek süreye göre"%position if position>=0 else "Konum için yeterli süre yok.")
		result.append("Test maçı: kariyer görevi veya puanı verilmez.")
	if position>=0:
		var advice:String={"ST":"Topa göre ileri koşu ve ceza sahası tehdidini koru.","LW":"Sol çizgide genişliği koru, uygun anda içe kat et.","RW":"Sağ çizgide genişliği koru, uygun anda içe kat et.","CM":"Topun yakınında güvenli destek üçgenini koru.","DM":"Savunma önünde pas koridorlarını kapat.","LB":"Sol kanatta destek verirken savunma kademesini kaybetme.","RB":"Sağ kanatta destek verirken savunma kademesini kaybetme.","CB":"Topa göre savunma hattında dengeli kal.","GK":"Kale ve top arasındaki doğru pozisyonu koru.","CAM":"Rakibin orta saha ve savunma hattı arasına gir; yüzünü kaleye dön.","SS":"Santrafora yakın çapraz destek ver, ikinci koşuda ceza sahasına gir.","LCM":"Sol iç koridorda güvenli pas üçgeni oluştur.","RCM":"Sağ iç koridorda güvenli pas üçgeni oluştur.","LM":"Sol çizgide topa pas açısı sağla, topsuzken orta hattı tamamla.","RM":"Sağ çizgide topa pas açısı sağla, topsuzken orta hattı tamamla.","LWB":"Sol çizgide bindir, kayıpta savunma kademesine dön.","RWB":"Sağ çizgide bindir, kayıpta savunma kademesine dön."}.get(role,"Takım şekline göre alanını koru.")
		result.append("Konum örneği hedefin altında: "+advice if position<int(task.zone) else "Kaydedilen konum örneği hedefle uyumlu.")
	var attempts:=int(data.get("pass_attempts",0))
	var completed:=int(data.get("pass_completed",0))
	if attempts>=5:
		var accuracy:=roundi(float(completed)/attempts*100.0)
		result.append("Pas isabeti: %d%% (%d/%d)."%[accuracy,completed,attempts])
		if accuracy<65:
			var intercepted:=0
			var outside:=0
			var offside:=0
			for row in data.get("passes",[]):
				match str(row.get("result","")):
					"intercepted": intercepted+=1
					"out": outside+=1
					"offside": offside+=1
			if intercepted>=2 and intercepted>=maxi(outside,offside):
				result.append("Rakip paslarını kesti: daha açık koridor veya destek pası dene.")
			elif outside>=2 and outside>=offside:
				result.append("Çizgi dışına giden paslar: yönü ve gücü daha kısa tut.")
			elif offside>=2:
				result.append("Ofsayt: derin koşuya pası daha erken bırak.")
			else:
				result.append("Topu tutabileceğin kısa pas seçeneklerini değerlendir.")
	return result
