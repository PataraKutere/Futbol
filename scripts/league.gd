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

static func fresh(own:String,season:int=1,strengths:Dictionary={}) -> Dictionary:
	var rows: Dictionary={}
	for id in clubs(own):
		rows[id]={"played":0,"wins":0,"draws":0,"losses":0,"gf":0,"ga":0,"points":0}
	return {"season":maxi(1,season),"round":0,"table":rows,"history":[],"finished":false,"strengths":clean_strengths(strengths)}

static func next_fixture(state:Dictionary,own:String) -> Dictionary:
	if state.get("finished",false):
		return {}
	for f in fixtures(own,int(state.get("round",0))):
		if own in [f.home,f.away]:
			var enemy:String=f.away if f.home==own else f.home
			return {"opponent":enemy,"home":f.home==own,"week":int(state.get("round",0))+1,"context":fixture_context(state,own,enemy),"opponent_strength":effective_strength(state,enemy)}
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
			goals=simulated_fixture_score(out,f.home,f.away)
		record(out.table,f.home,f.away,goals[0],goals[1])
		games.append({"home":f.home,"away":f.away,"hs":goals[0],"as":goals[1]})
	out.history.append(games)
	out.round=week+1
	out.finished=out.round>=WEEKS
	return out

# Restore only the validated, consecutive fixture history; table is derived from actual results.
static func restore(raw:Dictionary,own:String) -> Dictionary:
	var raw_strengths=raw.get("strengths",{})
	var out:=fresh(own,clampi(int(raw.get("season",1)),1,999),raw_strengths if raw_strengths is Dictionary else {})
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
		var normalized:Array=[]
		for g in games:
			record(out.table,g.home,g.away,int(g.hs),int(g.as))
			var entry:Dictionary=g.duplicate(true)
			entry.hs=int(g.hs)
			entry.as=int(g.as)
			normalized.append(entry)
		out.history.append(normalized)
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


# The fixture ledger remains the source of truth for form. No synthetic
# matches are inserted and no already-recorded score is ever rerolled.
static func form(state:Dictionary,id:String,limit:int=5)->Dictionary:
	var history:Array=state.get("history",[])
	var streak:Array=[]
	var goals_for:=0
	var goals_against:=0
	var points:=0
	var n:=clampi(limit,1,14)
	for i in range(history.size()-1,-1,-1):
		var round_games=history[i]
		if not round_games is Array: continue
		for game in round_games:
			if not game is Dictionary or id not in [game.get("home",""),game.get("away","")]: continue
			var own_home:bool=game.home==id
			var scored:int=int(game.get("hs" if own_home else "as",0))
			var conceded:int=int(game.get("as" if own_home else "hs",0))
			streak.push_front("G" if scored>conceded else ("B" if scored==conceded else "M"))
			points+=3 if scored>conceded else (1 if scored==conceded else 0)
			goals_for+=scored
			goals_against+=conceded
			break
		if streak.size()>=n: break
	return {"played":streak.size(),"results":streak,"points":points,"gf":goals_for,"ga":goals_against}

static func row_for(state:Dictionary,id:String)->Dictionary:
	var rows:=standings(state)
	for i in range(rows.size()):
		if rows[i].id==id:
			var row:Dictionary=rows[i]
			row.rank=i+1
			return row
	return {}

static func clean_strengths(raw:Dictionary)->Dictionary:
	var result:Dictionary={}
	for c in OPPONENTS:
		var value=raw.get(c.id,null)
		if (value is int or value is float) and is_finite(float(value)):
			result[c.id]=clampi(int(value),52,79)
	return result

static func base_strength(state:Dictionary,id:String,fallback:int=60)->int:
	var original:Dictionary=opponent(id)
	var baseline:int=int(original.get("power",fallback))
	var strengths:Dictionary=state.get("strengths",{})
	return clampi(int(strengths.get(id,baseline)),52,79)

static func effective_strength(state:Dictionary,id:String,fallback:int=60)->int:
	var recent:=form(state,id)
	var shift:=0
	if recent.played>=2:
		shift=clampi(roundi((float(recent.points)/float(recent.played)-1.4)*2.8),-4,4)
	return clampi(base_strength(state,id,fallback)+shift,52,79)

static func fixture_context(state:Dictionary,own:String,enemy:String)->Dictionary:
	var own_row:=row_for(state,own)
	var rival:=row_for(state,enemy)
	var rows:=standings(state)
	var own_form:=form(state,own)
	var opponent_form:=form(state,enemy)
	var week:=int(state.get("round",0))+1
	var leader_points:int=0 if rows.is_empty() else int(rows[0].points)
	var own_points:=int(own_row.get("points",0))
	var opponent_points:=int(rival.get("points",0))
	var rank:=int(own_row.get("rank",0))
	var rival_rank:=int(rival.get("rank",0))
	var title_gap:=leader_points-own_points
	var remaining:=maxi(0,WEEKS-week+1)
	var stake:="Lig maçı"
	if rows.size()>=2 and rank==1 and own_points>int(rows[1].points)+3*remaining:
		stake="Şampiyonluk garantilendi"
	elif week>=9 and rows.size()>=2 and rank==1 and own_points+3>int(rows[1].points)+3*remaining:
		stake="Kazanırsan şampiyonluk kesin"
	elif week>=9 and rank<=3 and rank>0 and title_gap<=remaining*3 and absi(own_points-opponent_points)<=6:
		stake="Zirve mücadelesi"
	elif week==WEEKS:
		stake="Sezon kapanışı"
	elif week>=5 and absi(rank-rival_rank)<=2 and absi(own_points-opponent_points)<=3:
		stake="Sıralama mücadelesi"
	elif opponent_form.played>=3 and int(opponent_form.points)>=int(opponent_form.played)*2:
		stake="Formda rakip"
	return {"rank":rank,"opponent_rank":rival_rank,"points":own_points,"opponent_points":opponent_points,"leader_gap":title_gap,"own_form":own_form,"opponent_form":opponent_form,"stake":stake}

# Venue form is derived from already-played fixtures. Never regenerate the
# history of an old save; a new fixture is the only place using this factor.
static func venue_form_factor(state:Dictionary,id:String,home:bool)->float:
	var sample:=0
	var points:=0
	var history:Array=state.get("history",[])
	for week in range(history.size()-1,-1,-1):
		if not history[week] is Array: continue
		for game in history[week]:
			if not game is Dictionary or str(game.get("home" if home else "away",""))!=id: continue
			var scored:=int(game.get("hs" if home else "as",0))
			var conceded:=int(game.get("as" if home else "hs",0))
			points+=3 if scored>conceded else (1 if scored==conceded else 0)
			sample+=1
			break
		if sample>=4: break
	if sample<3: return 1.0
	return clampf(1.0+(float(points)/float(sample)-1.5)*0.035,0.95,1.05)

# Deterministic off-screen results respond to real prior results and a small
# home advantage instead of drawing the same ability range every round.
static func simulated_fixture_score(state:Dictionary,home:String,away:String,home_fallback:int=60,away_fallback:int=60)->Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("%s:%s:%d:%d" % [home,away,int(state.get("season",1)),int(state.get("round",0))])
	var h:=float(effective_strength(state,home,home_fallback))/60.0
	var a:=float(effective_strength(state,away,away_fallback))/60.0
	var home_chance:=(1.6*h/maxf(0.8,a)+0.15)*venue_form_factor(state,home,true)
	var away_chance:=1.45*a/maxf(0.8,h)*venue_form_factor(state,away,false)
	# Six independent chances: score range remains 0-6, extreme ability
	# differences cannot guarantee goals, and seed is reproducible.
	var hs:=0
	var ascore:=0
	for i in range(6):
		if rng.randf()<clampf(home_chance/6.0,0.10,0.48): hs+=1
		if rng.randf()<clampf(away_chance/6.0,0.10,0.48): ascore+=1
	return [hs,ascore]

# Promotion/relegation is intentionally not implied: this custom league
# keeps its same stable schedule/IDs. Clubs' *strength* evolves from their
# completed season record, a bounded carryover of sporting performance.
static func rollover(previous:Dictionary,new_club:String,season:int)->Dictionary:
	var strengths:=clean_strengths(previous.get("strengths",{}))
	if not previous.get("finished",false): return fresh(new_club,season,strengths)
	for c in OPPONENTS:
		var row:=row_for(previous,c.id)
		var n:=int(row.get("played",0))
		if n<1: continue
		var original:=int(c.power)
		var previous_strength:=base_strength(previous,c.id,original)
		var expected_ppg:=1.38+(original-60)*0.025
		var actual_ppg:=float(row.points)/float(n)
		var goal_difference:=float(row.gf-row.ga)/float(n)
		var improvement:=clampi(roundi((actual_ppg-expected_ppg)*3.2+goal_difference*.7),-4,4)
		# Mean reversion avoids power drift beyond the club's known baseline.
		strengths[c.id]=clampi(roundi(lerpf(previous_strength,original,0.3))+improvement,maxi(52,original-8),mini(79,original+8))
	return fresh(new_club,season,strengths)
