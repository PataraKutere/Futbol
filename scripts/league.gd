extends RefCounted
# Custom eight-club career league; names represent real clubs, not official standings. Each round has four unique fixtures.
const OPPONENTS:=[
	{"id":"yildirim","name":"Fenerbahçe","short":"FB","color":"#243b70","power":68},
	{"id":"marti","name":"Göztepe","short":"GÖZ","color":"#ddad2b","power":59},
	{"id":"hisar","name":"Trabzonspor","short":"TS","color":"#91364e","power":65},
	{"id":"ova","name":"Konyaspor","short":"KON","color":"#3b8958","power":56},
	{"id":"sahil","name":"Samsunspor","short":"SAM","color":"#d23840","power":62},
	{"id":"tepe","name":"Bursaspor","short":"BUR","color":"#2a8854","power":70},
	{"id":"demir","name":"Adana Demirspor","short":"ADS","color":"#438bc7","power":66},
]
const WEEKS:=14

static func clubs(own:String) -> Array:
	var ids: Array=[own]
	for t in OPPONENTS:
		ids.append(t.id)
	return ids

static func opponent(id:String) -> Dictionary:
	for t in OPPONENTS:
		if t.id==id:
			return t
	return {}

static func fixtures(own:String,week:int) -> Array:
	if own.is_empty() or week<0 or week>=WEEKS:
		return []
	var ids:=clubs(own)
	var r:=week%7
	for i in range(r):
		ids.insert(1,ids.pop_back())
	var pairs: Array=[]
	for i in range(4):
		var a:String=ids[i]
		var b:String=ids[7-i]
		if (r+i)%2==1:
			var tmp:=a
			a=b
			b=tmp
		if week>=7:
			var tmp:=a
			a=b
			b=tmp
		pairs.append({"home":a,"away":b})
	return pairs

static func fresh(own:String,season:int=1) -> Dictionary:
	var rows: Dictionary={}
	for id in clubs(own):
		rows[id]={"played":0,"wins":0,"draws":0,"losses":0,"gf":0,"ga":0,"points":0}
	return {"season":maxi(1,season),"round":0,"table":rows,"history":[],"finished":false}

static func next_fixture(state:Dictionary,own:String) -> Dictionary:
	if state.get("finished",false):
		return {}
	for f in fixtures(own,int(state.get("round",0))):
		if own in [f.home,f.away]:
			return {"opponent":f.away if f.home==own else f.home,"home":f.home==own,"week":int(state.get("round",0))+1}
	return {}

static func record(table:Dictionary,home:String,away:String,hs:int,ascore:int) -> void:
	var h:Dictionary=table[home]
	var a:Dictionary=table[away]
	h.played+=1
	a.played+=1
	h.gf+=hs
	h.ga+=ascore
	a.gf+=ascore
	a.ga+=hs
	if hs==ascore:
		h.draws+=1
		a.draws+=1
		h.points+=1
		a.points+=1
	elif hs>ascore:
		h.wins+=1
		a.losses+=1
		h.points+=3
	else:
		a.wins+=1
		h.losses+=1
		a.points+=3

static func simulated_score(home:String,away:String,season:int,week:int) -> Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("%s:%s:%d:%d" % [home,away,season,week])
	var h:float=float(opponent(home).get("power",60))/60.0
	var a:float=float(opponent(away).get("power",60))/60.0
	return [clampi(roundi(rng.randf_range(0.0,3.1)*h+0.20),0,4),clampi(roundi(rng.randf_range(0.0,3.1)*a),0,4)]

static func advance(state:Dictionary,own:String,score:Array) -> Dictionary:
	var out:=state.duplicate(true)
	var week:int=out.get("round",0)
	if week>=WEEKS or out.get("finished",false) or score.size()!=2:
		return out
	var games: Array=[]
	for f in fixtures(own,week):
		var goals:Array
		if f.home==own:
			goals=[clampi(int(score[0]),0,99),clampi(int(score[1]),0,99)]
		elif f.away==own:
			goals=[clampi(int(score[1]),0,99),clampi(int(score[0]),0,99)]
		else:
			goals=simulated_score(f.home,f.away,out.season,week)
		record(out.table,f.home,f.away,goals[0],goals[1])
		games.append({"home":f.home,"away":f.away,"hs":goals[0],"as":goals[1]})
	out.history.append(games)
	out.round=week+1
	out.finished=out.round>=WEEKS
	return out

# Restore only the validated, consecutive fixture history; table is derived from actual results.
static func restore(raw:Dictionary,own:String) -> Dictionary:
	var out:=fresh(own,clampi(int(raw.get("season",1)),1,999))
	var history=raw.get("history",[])
	if not history is Array:
		return out
	for week in range(mini(history.size(),WEEKS)):
		var games=history[week]
		var expected:=fixtures(own,week)
		if not games is Array or games.size()!=4:
			break
		var good:=true
		for i in range(4):
			var g=games[i]
			if not g is Dictionary or g.get("home")!=expected[i].home or g.get("away")!=expected[i].away:
				good=false
				break
			for key in ["hs","as"]:
				var v=g.get(key)
				if not (v is int or v is float) or v<0 or v>99 or int(v)!=v:
					good=false
		if not good:
			break
		for g in games:
			record(out.table,g.home,g.away,int(g.hs),int(g.as))
		out.history.append(games.duplicate(true))
		out.round+=1
	out.finished=out.round>=WEEKS
	return out

static func standings(state:Dictionary) -> Array:
	var table:Dictionary=state.get("table",{})
	var rows: Array=[]
	for id in table:
		var row:Dictionary=table[id].duplicate()
		row.id=id
		rows.append(row)
	rows.sort_custom(func(a,b):
		if a.points!=b.points: return a.points>b.points
		var ad:int=a.gf-a.ga
		var bd:int=b.gf-b.ga
		if ad!=bd: return ad>bd
		if a.gf!=b.gf: return a.gf>b.gf
		return a.id<b.id)
	return rows
