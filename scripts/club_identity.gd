extends RefCounted
# Stable internal keys are deliberately unchanged. Only verified authentic
# artwork is shipped. Unavailable badges return null, never invented shields.
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const Competitions=preload("res://scripts/competitions.gd")
const CrestSurface=preload("res://scripts/crest_surface.gd")
const TEXTURES:Dictionary={
	"marmara":preload("res://assets/club_identity/marmara.svg"),
	"birlik":preload("res://assets/club_identity/birlik.svg"),
	"zirve":preload("res://assets/club_identity/zirve.png"),
	"atasehir":preload("res://assets/club_identity/atasehir_original.svg"),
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

# Optional, explicitly selected personal artwork is isolated in the app's
# private user storage. No web requests, executable resources or repo upload.
const PRIVATE_PACK:="user://edo_private_crests_v1.json"
const EMBEDDED_PACK:="res://assets/edo_private/crests.json"
const MAX_PACK_BYTES:=6*1024*1024
const MAX_PNG_BYTES:=600*1024
const MAX_EDGE:=512
static var private_loaded:=false
# Keep validated compressed PNGs, upload only badges actually requested by UI/kit.
# Source integrity is still checked for every entry before activation.
static var private_pngs:Dictionary={}
static var private_textures:Dictionary={}

static func sha256(bytes:PackedByteArray)->String:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()

static func png_dimension(bytes:PackedByteArray,offset:int)->int:
	return (int(bytes[offset])<<24)|(int(bytes[offset+1])<<16)|(int(bytes[offset+2])<<8)|int(bytes[offset+3])

static func validated_pack(payload:PackedByteArray,eager_textures:bool=true)->Dictionary:
	if payload.is_empty() or payload.size()>MAX_PACK_BYTES: return {"ok":false,"error":"Dosya boyutu geçersiz."}
	var parsed:Variant=JSON.parse_string(payload.get_string_from_utf8())
	if not parsed is Dictionary or parsed.get("version",0)!=1 or not parsed.get("crests",null) is Dictionary:
		return {"ok":false,"error":"Arma paketi biçimi geçersiz."}
	var entries:Dictionary=parsed.crests
	if entries.is_empty() or entries.size()>24: return {"ok":false,"error":"Arma sayısı geçersiz."}
	var textures:Dictionary={}
	var pngs:Dictionary={}
	var png_magic:=PackedByteArray([137,80,78,71,13,10,26,10])
	for key in entries:
		var id:=str(key)
		if id!="Türkiye" and (identity(id).is_empty() or Competitions.COUNTRIES.has(id)):
			return {"ok":false,"error":"Bilinmeyen kulüp: "+id}
		var row:Variant=entries[key]
		if not row is Dictionary or not row.get("png_base64",null) is String or not row.get("sha256",null) is String:
			return {"ok":false,"error":"Arma kaydı geçersiz: "+id}
		var encoded:String=row.png_base64
		if encoded.length()>MAX_PNG_BYTES*4/3+4: return {"ok":false,"error":"Arma çok büyük: "+id}
		var bytes:=Marshalls.base64_to_raw(encoded)
		if bytes.size()<24 or bytes.size()>MAX_PNG_BYTES or bytes.slice(0,8)!=png_magic or bytes.slice(12,16).get_string_from_ascii()!="IHDR":
			return {"ok":false,"error":"Geçersiz PNG: "+id}
		var w:=png_dimension(bytes,16)
		var h:=png_dimension(bytes,20)
		if w<1 or h<1 or w>MAX_EDGE or h>MAX_EDGE or sha256(bytes)!=str(row.sha256).to_lower():
			return {"ok":false,"error":"Arma boyutu veya özeti geçersiz: "+id}
		var image:=Image.new()
		if image.load_png_from_buffer(bytes)!=OK or image.get_width()!=w or image.get_height()!=h:
			return {"ok":false,"error":"Arma okunamadı: "+id}
		pngs[id]=bytes
		if eager_textures:
			image=CrestSurface.prepared(image)
			textures[id]=ImageTexture.create_from_image(image)
	return {"ok":true,"textures":textures,"pngs":pngs}

static func read_pack(path:String)->PackedByteArray:
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null: return PackedByteArray()
	var size:=f.get_length()
	if size>MAX_PACK_BYTES or size<=0:
		f.close()
		return PackedByteArray()
	var data:=f.get_buffer(size)
	f.close()
	return data

static func load_private()->void:
	if private_loaded: return
	private_loaded=true
	private_pngs.clear()
	private_textures.clear()
	# Private APK embeds verified source art at export time; first launch
	# needs no user file selection, network, or extra storage permissions.
	if FileAccess.file_exists(EMBEDDED_PACK):
		var embedded:=validated_pack(read_pack(EMBEDDED_PACK),false)
		if embedded.get("ok",false): private_pngs=embedded.pngs
	if FileAccess.file_exists(PRIVATE_PACK):
		var result:=validated_pack(read_pack(PRIVATE_PACK),false)
		if result.get("ok",false): private_pngs.merge(result.pngs,true)

static func import_private_pack(path:String)->Dictionary:
	var payload:=read_pack(path)
	var result:=validated_pack(payload,false)
	if not result.get("ok",false): return result
	# Commit a fully validated pack atomically; old personal pack stays
	# intact on decode, write or rename failure. Career saves are unrelated.
	var f:=FileAccess.open(PRIVATE_PACK+".tmp",FileAccess.WRITE)
	if f==null: return {"ok":false,"error":"Paket kaydedilemedi."}
	f.store_buffer(payload)
	var write_error:=f.get_error()
	f.close()
	if write_error!=OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(PRIVATE_PACK+".tmp"),ProjectSettings.globalize_path(PRIVATE_PACK))!=OK:
		return {"ok":false,"error":"Paket kaydedilemedi."}
	private_loaded=true
	private_pngs=result.pngs
	private_textures.clear()
	return {"ok":true,"count":private_pngs.size()}

static func texture_for(id:String) -> Texture2D:
	load_private()
	if private_textures.has(id): return private_textures[id]
	if private_pngs.has(id):
		var image:=Image.new()
		if image.load_png_from_buffer(private_pngs[id])==OK:
			image=CrestSurface.prepared(image)
			var texture:=ImageTexture.create_from_image(image)
			private_textures[id]=texture
			return texture
	return TEXTURES.get(id,null)

static func artwork_kind(id:String) -> String:
	load_private()
	if private_pngs.has(id): return "personal_crest"
	if not TEXTURES.has(id): return ""
	if id=="atasehir": return "custom_crest"
	return "national_flag" if id=="Türkiye" else "club_crest"
