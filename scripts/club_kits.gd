extends RefCounted
# Original gameplay kits using real club colors and recognizable patterns;
# not exact licensed replica uniforms or sponsor artwork. 0 solid, 1
# vertical stripes, 2 split panels, 3 horizontal stripes, 4 contrasting trim.
const Identity=preload("res://scripts/club_identity.gd")
const PROFILES:Dictionary={
	"marmara":["#203968","#253669",1],
	"bogaz":["#171920","#171920",1],
	"liman":["#161820","#161820",1],
	"anadolu":["#f5f7fa","#f5f7fa",1],
	"birlik":["#f0f2f1","#181b20",1],
	"zirve":["#f3b62b","#f0c042",2],
	"yildirim":["#f4d43b","#1a2d58",1],
	"marti":["#b52d38","#a42c34",1],
	"hisar":["#83c3e8","#8b354a",1],
	"ova":["#f0f5ef","#f0f5ef",1],
	"sahil":["#f8f7f2","#d73840",1],
	"tepe":["#f1f5ed","#f1f5ed",1],
	"demir":["#20334e","#20334e",1],
	"kayisdagi":["#f0f1e9","#174b37",4],
	"atasehir":["#edb838","#282b34",4],
	"giresun":["#f1f5ee","#277850",1],
	"Türkiye":["#f1f5f4","#d6323c",4]
}
static func profile(id:String,base:Color,away:bool=false)->Dictionary:
	if base==Color.TRANSPARENT: return {}
	if away:
		return {"primary":base,"secondary":base.darkened(0.18) if base.get_luminance()>0.45 else base.lightened(0.25),"pattern":4,"shorts":base.darkened(0.18),"badge":Identity.texture_for(id)}
	if not PROFILES.has(id): return {}
	var p:Array=PROFILES[id]
	return {"primary":base,"secondary":Color(p[0]),"shorts":Color(p[1]),"pattern":int(p[2]),"badge":Identity.texture_for(id)}

static func alternative_needed(a:Color,b:Color)->bool:
	if a==Color.TRANSPARENT or b==Color.TRANSPARENT:return false
	return Vector3(a.r,a.g,a.b).distance_to(Vector3(b.r,b.g,b.b))<0.38
