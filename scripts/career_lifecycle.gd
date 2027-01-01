extends RefCounted
## The profile keeps the age at which the player entered the academy. Career
## time advances by completed league seasons, not wall-clock time or device time.
## Legacy saves have no start_age; derive it from their own saved profile until
## the next normal career write pins that age for this slot.
const FIRST_RETIRE_AGE:=35
const FINAL_AGE:=40
const ARCHIVE_LIMIT:=32

static func clean_start_age(raw:Variant)->int:
	if not (raw is int or raw is float) or not is_finite(float(raw)): return 0
	var candidate:=int(raw)
	return candidate if candidate>=16 and candidate<=19 else 0

static func start_age(base:Dictionary,state:Dictionary)->int:
	var known:=clean_start_age(state.get("start_age",0))
	return known if known>0 else clampi(int(base.get("age",16)),16,19)

static func age(base:Dictionary,state:Dictionary)->int:
	var initial:=start_age(base,state)
	var league:Dictionary=state.get("league",{})
	var years:=maxi(0,int(league.get("season",1))-1) if state.get("stage","") in ["professional","retired"] else 0
	# Do not silently reduce the inferred age of very long legacy saves.
	return initial+years

static func decline(years:int)->Dictionary:
	# Experience and earned technical improvements remain. Athletic losses
	# are derived once from age, never deducted from the saved training field.
	var yrs:=maxi(0,years-30)
	return {"speed":mini(20,roundi(float(yrs)*1.35)),
		"stamina":mini(18,roundi(float(yrs)*1.15)),
		"physical":mini(12,roundi(float(maxi(0,years-32))*.85)),
		"dribble":mini(10,roundi(float(maxi(0,years-33))*.75))}

static func phase(years:int)->String:
	if years<=20: return "Gelişim dönemi"
	if years<=30: return "Zirve yılları"
	if years<FIRST_RETIRE_AGE: return "Tecrübe dönemi"
	return "Son kariyer yılları"

# Derived from the active save only: no migration, new persisted flags or
# wall-clock dependencies. A transfer or season naturally updates this story.
static func chapter(base:Dictionary,state:Dictionary,club_name:String="")->Dictionary:
	var years:=age(base,state)
	var stage:=str(state.get("stage",""))
	var club:=club_name
	if stage=="retired":
		return {"title":"Mirasın", "text":"Son düdük çaldı. Kazandığın formalar ve sezon istatistikleri kariyer arşivinde."}
	if stage!="professional":
		return {"title":"İlk adım", "text":"Altyapıda yerini kazan. Antrenmanlar ve seçmeler ilk profesyonel sözleşmenin yolunu açacak."}
	if years<=20:
		return {"title":"Kendini kanıtla", "text":"Düzenli forma için mücadele et. Maç performansın, teknik direktörün güvenini belirliyor."}
	if years<=30:
		return {"title":"Zirveye yürüyüş", "text":("%s ile takımın yükünü paylaş." % club if not club.is_empty() else "Takımının yükünü paylaş.")+" Sezon hedefleri ve performansın bir sonraki sözleşmeni şekillendiriyor."}
	if years<FIRST_RETIRE_AGE:
		return {"title":"Sahanın tecrübesi", "text":"Hızın zamanla değişirken teknik becerilerin ve doğru kararların önem kazanıyor."}
	return {"title":"Son forma", "text":"Sezonu tamamla; kariyerini sürdürmek veya emekliliğe geçmek artık senin kararın." if years<FINAL_AGE else "Son sezonunu tamamla ve kariyer arşivini gelecek nesle bırak."}

# A contextual journal beat, separate from the lifelong chapter. Recomputed
# from existing save fields, so old saves never require a migration.
static func chapter_context(state:Dictionary)->String:
	var stage:=str(state.get("stage",""))
	if stage=="retired": return "Kariyerin tamamlandı; sezon arşivinde tüm yolculuğu yeniden inceleyebilirsin."
	if stage=="offer": return "Seçmeler geride kaldı. İlk sözleşmenin şartları şimdi önünde."
	if stage!="professional":
		var trials:=clampi(int(state.get("trial_count",0)),0,2)
		return "Seçme maçları: %d/2. Her maç yeni bir fırsat." % trials
	var injury:=int(state.get("injury_weeks",0))
	if injury>0: return "Sakatlık sonrası dönüş: %d hafta. Forma rekabetine dönerken sabırlı ol." % injury
	var league:Dictionary=state.get("league",{})
	if bool(league.get("finished",false)):
		return "Sezon tamamlandı. Sözleşme ve gelecek sezon kararların kariyerinin yeni bölümünü belirleyecek."
	var trust:=int(state.get("trust",45))
	if trust<30: return "Teknik ekip henüz sana güvenmiyor. Antrenman ve süre aldığın maçlar yeniden ilk 11 yolunu açabilir."
	if trust<60: return "Forma rekabeti sürüyor. Antrenmanlarda ve verilen maç fırsatlarında istikrar göster."
	if int(state.get("national_caps",0))>0: return "Milli forma tecrüben var. Kulübündeki istikrar yeni davetler için önemli."
	return "Teknik ekibin güvenini kazandın. Formanı korumak ve sezon hedeflerine yaklaşmak şimdi senin elinde."

static func can_retire(base:Dictionary,state:Dictionary)->bool:
	return state.get("stage","")=="professional" and state.get("league",{}).get("finished",false) and age(base,state)>=FIRST_RETIRE_AGE

static func must_retire(base:Dictionary,state:Dictionary)->bool:
	return can_retire(base,state) and age(base,state)>=FINAL_AGE

static func clean_retirement(raw:Dictionary,state:Dictionary)->Dictionary:
	var initial:=clean_start_age(state.get("start_age",0))
	var season:=int(state.get("league",{}).get("season",0))
	if initial==0 or season<1 or not state.get("league",{}).get("finished",false): return {}
	var expected:=initial+season-1
	if expected<FIRST_RETIRE_AGE or int(raw.get("age",0))!=expected or int(raw.get("season",0))!=season or raw.get("club","")!=state.get("club",""): return {}
	var reason:=str(raw.get("reason",""))
	if reason!=("age_limit" if expected>=FINAL_AGE else "choice"): return {}
	return {"age":expected,"season":season,"club":str(state.club),"reason":reason}
