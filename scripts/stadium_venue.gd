extends RefCounted
## Original, stylized club-themed venues, never replicas of real stadiums.
## Fixture identity is the sole input. Pure data, no save writes or match RNG.
## [primary, secondary, seat pattern, side crowd %, end crowd %]
const CLUBS:Dictionary={
	"marmara":["#bd303b","#263f75",0,60,50],
	"bogaz":["#be2634","#202332",1,65,54],
	"liman":["#d9b32c","#26303a",2,62,52],
	"anadolu":["#3869a6","#f1f4f7",1,68,57],
	"birlik":["#25282f","#e8e9e7",0,73,66],
	"zirve":["#bf3036","#edb52c",2,73,66],
	"yildirim":["#243b70","#f1d23a",0,73,66],
	"marti":["#ddad2b","#ae3439",1,71,63],
	"hisar":["#91364e","#73b5db",2,72,64],
	"ova":["#3b8958","#e8efe5",0,68,60],
	"sahil":["#d23840","#f4efed",1,69,61],
	"tepe":["#2a8854","#edf2ec",2,70,62],
	"demir":["#438bc7","#20334e",0,69,60],
	"kayisdagi":["#24583c","#edf0e8",1,48,39],
	"atasehir":["#b73537","#e6b239",2,50,41],
	"giresun":["#237a49","#f0f5ea",1,64,55]
}
const Competitions=preload("res://scripts/competitions.gd")

static func club_colors(id:String)->Array[Color]:
	if CLUBS.has(id):
		return [Color(CLUBS[id][0]),Color(CLUBS[id][1])]
	var nation:=Competitions.COUNTRIES.find(id)
	if nation>=0:
		var primary:=Color(Competitions.COLORS[nation])
		return [primary,Color("#26354b") if primary.get_luminance()>0.45 else Color("#efefeb")]
	return []

static func neutral()->Dictionary:
	return {"active":false,"host":"","visitor":"","neutral":true,"primary":Color("#27394b"),"secondary":Color("#344653"),"visitor_colors":[],"pattern":0,"side_density":73,"end_density":66}

static func for_session(session:Dictionary)->Dictionary:
	var own:=str(session.get("club",""))
	var opponent:=str(session.get("opponent",""))
	var kind:=str(session.get("kind",""))
	var neutral_match:=kind in ["club_cup","national"]
	if kind=="national":
		own=str(session.get("country",""))
	var host:=own
	var visitor:=opponent
	if not neutral_match and session.get("home",true)==false:
		host=opponent
		visitor=own
	var colors:=club_colors(host)
	if colors.is_empty(): return neutral()
	var profile:=neutral()
	profile.active=true
	profile.host="" if neutral_match else host
	profile.visitor="" if neutral_match else visitor
	profile.neutral=neutral_match
	profile.primary=colors[0]
	profile.secondary=colors[1]
	profile.seat_primary=colors[0].lerp(Color("#2b3745"),0.30)
	profile.seat_secondary=colors[1].lerp(Color("#2b3745"),0.38)
	profile.visitor_colors=club_colors(visitor)
	if CLUBS.has(host) and not neutral_match:
		var row:Array=CLUBS[host]
		profile.pattern=row[2]
		profile.side_density=row[3]
		profile.end_density=row[4]
	return profile

# A compact dedicated away corner; in neutral cup games supporters occupy
# opposite end stands and half of each side. No real-world seating claims.
static func visiting_sector(profile:Dictionary,end_stand:bool,side:int,block:int)->bool:
	if profile.visitor_colors.is_empty(): return false
	if profile.neutral:
		return side>0 if end_stand else block>=5
	return end_stand and side>0 and block>=5

static func seat_tint(profile:Dictionary,block:int,row:int,seat:int)->Color:
	# Seat shells remain host themed even when the visiting crowd fills a sector.
	# Always exactly three possible colors (same batch count as the old stadium).
	if not profile.active or profile.neutral:
		if (seat+block+row)%19==0: return Color("#d7dde0")
		return Color("#263f57") if (block+row)%3==0 else Color("#34728d")
	var stripe:=false
	match int(profile.pattern):
		0: stripe=block%2==0
		1: stripe=row%2==0
		_: stripe=(block+row)%3==0
	if (seat+block+row)%19==0: return Color("#d7dde0")
	return profile.seat_primary if stripe else profile.seat_secondary

static func fascia(profile:Dictionary)->Color:
	if not profile.active or profile.neutral: return Color("#27394b")
	return profile.primary.lerp(Color("#1f2b3c"),0.22)

static func rear(profile:Dictionary)->Color:
	if not profile.active or profile.neutral: return Color("#344653")
	return profile.secondary.lerp(Color("#344653"),0.60)
