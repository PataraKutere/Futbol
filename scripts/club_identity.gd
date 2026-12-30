extends RefCounted
# Stable internal keys are deliberately unchanged. Only verified authentic
# artwork is shipped. Unavailable badges return null, never invented shields.
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const Competitions=preload("res://scripts/competitions.gd")
const TEXTURES:Dictionary={
	"marmara":preload("res://assets/club_identity/marmara.svg"),
	"birlik":preload("res://assets/club_identity/birlik.svg"),
	"zirve":preload("res://assets/club_identity/zirve.png"),
	"Türkiye":preload("res://assets/club_identity/turkiye.svg")
}
static func identity(id:String) -> Dictionary:
	var c:=Career.club(id)
	if not c.is_empty(): return c
	c=League.opponent(id)
	if not c.is_empty(): return c
	var country:=Competitions.COUNTRIES.find(id)
	if country>=0:
		return {"id":id,"name":id,"short":"TÜR" if id=="Türkiye" else id.left(3).to_upper(),"color":Competitions.COLORS[country]}
	return {}

static func name_for(id:String,fallback:String="") -> String:
	return str(identity(id).get("name",fallback))

static func short_for(id:String,fallback:String="") -> String:
	return str(identity(id).get("short",fallback))

static func color_for(id:String,fallback:Color=Color.TRANSPARENT) -> Color:
	var data:=identity(id)
	return Color(str(data.color)) if data.has("color") else fallback

static func texture_for(id:String) -> Texture2D:
	return TEXTURES.get(id,null)

static func artwork_kind(id:String) -> String:
	if not TEXTURES.has(id): return ""
	return "national_flag" if id=="Türkiye" else "club_crest"
