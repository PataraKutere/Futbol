extends RefCounted
const League=preload("res://scripts/league.gd")
const COUNTRIES:=["Türkiye","Almanya","Fransa","İngiltere","İspanya","İtalya","Portekiz","Hollanda","Brezilya","Arjantin","Nijerya"]
const COLORS:=["#b53238","#e8e7e0","#35578f","#e6dfd7","#d5a438","#3463a4","#af4145","#d77a31","#e2c044","#85c8e4","#1b8c4d"]
const ROUNDS:=["Çeyrek final","Yarı final","Final"]

static func fresh(season:int,country:String="") -> Dictionary:
	return {"season":season,"round":0,"status":"active","history":[],"country":country}

static func eligible(state:Dictionary,country:String,gen:int,average:float) -> bool:
	return country in COUNTRIES and state.stage=="professional" and int(state.league.round)>=4 and gen>=64 and int(state.trust)>=65 and average>=6.7

static func cup_fixture(comp:Dictionary,league_round:int,kind:String,club:String,country:String="") -> Dictionary:
	if comp.get("status","active")!="active":
		return {}
	var r:int=comp.get("round",0)
	if r<0 or r>=3:
		return {}
	var required:int=[4,8,12][r] if kind=="national" else [2,6,10][r]
	if league_round<required:
		return {}
	var season:int=comp.get("season",1)
	if kind=="national":
		var nation:String=comp.get("country",country)
		if nation.is_empty():
			nation=country
		if not nation in COUNTRIES:
			return {}
		var candidates:Array=COUNTRIES.duplicate()
		candidates.erase(nation)
		if nation!="Nijerya": candidates.erase("Nijerya")
		var enemy:String=candidates[(season+r*3)%candidates.size()]
		return {"round":r,"label":ROUNDS[r],"country":nation,"opponent":enemy,"opponent_name":enemy,"enemy_color":COLORS[COUNTRIES.find(enemy)],"self_color":COLORS[COUNTRIES.find(nation)],"short":enemy.left(3).to_upper()}
	var opponents:=League.OPPONENTS
	var enemy:Dictionary=opponents[(season+r*2)%opponents.size()]
	return {"round":r,"label":ROUNDS[r],"opponent":enemy.id,"opponent_name":enemy.name,"enemy_color":enemy.color,"short":enemy.short}

static func result(comp:Dictionary,score:Array,identity:String,opponent:String) -> Dictionary:
	var out:=comp.duplicate(true)
	if out.get("status","active")!="active" or score.size()!=2:
		return out
	var played:Array=[clampi(int(score[0]),0,99),clampi(int(score[1]),0,99)]
	var win:bool=played[0]>played[1]
	var penalties:Array=[]
	if played[0]==played[1]:
		var rng:=RandomNumberGenerator.new()
		rng.seed=hash("%s/%s/%d/%d" % [identity,opponent,out.season,out.round])
		win=rng.randf()>0.48
		penalties=[5,4] if win else [4,5]
	out.history.append({"round":out.round,"opponent":opponent,"score":played,"penalties":penalties,"win":win})
	if not win:
		out.status="eliminated"
	else:
		out.round+=1
		if out.round==3:
			out.status="champion"
	return out

static func status_text(comp:Dictionary) -> String:
	match comp.get("status","active"):
		"champion": return "Şampiyon"
		"eliminated": return "Elendi"
	return ROUNDS[clampi(int(comp.get("round",0)),0,2)]
