extends RefCounted
const Profile=preload("res://scripts/profile.gd")
const Duration=preload("res://scripts/match_duration.gd")
const FORMATIONS=["4-3-3","4-4-2","3-5-2","4-2-3-1"]
const DIFFICULTIES=["Kolay","Dengeli","Zor","Uzman"]
const WEATHER=["Açık","Bulutlu","Yağmurlu"]
static var pending:Dictionary={}
static func defaults()->Dictionary:
 return {"role":"ST","ovr":60,"age":20,"height":178,"weight":70,"foot":"Sağ","weak_foot":3,"own_formation":"4-3-3","enemy_formation":"4-4-2","difficulty":"Dengeli","own_rating":60,"enemy_rating":60,"own_gk":60,"enemy_gk":60,"weather":"Açık","minutes":4}
static func clean(raw:Dictionary)->Dictionary:
 var d:=defaults()
 for key in ["ovr","own_rating","enemy_rating","own_gk","enemy_gk"]: d[key]=clampi(int(raw.get(key,d[key])),40,99)
 d.weak_foot=clampi(int(raw.get("weak_foot",3)),1,5)
 for key in ["age","height","weight"]:
  var limits:Dictionary={"age":Vector2i(16,40),"height":Vector2i(155,200),"weight":Vector2i(48,100)}
  d[key]=clampi(int(raw.get(key,d[key])),limits[key].x,limits[key].y)
 for key in ["role","foot","own_formation","enemy_formation","difficulty","weather"]:
  var options:Dictionary={"role":Profile.ROLES,"foot":["Sağ","Sol"],"own_formation":FORMATIONS,"enemy_formation":FORMATIONS,"difficulty":DIFFICULTIES,"weather":WEATHER}
  if raw.get(key) in options[key]: d[key]=raw[key]
 d.minutes=Duration.valid_minutes(raw.get("minutes",4))
 return d
static func arm(raw:Dictionary)->void: pending=clean(raw)
static func consume()->Dictionary:
 var result:=pending.duplicate(true)
 pending.clear()
 return result
static func clear()->void: pending.clear()
static func role_for(slot:int,formation_name:String="4-3-3")->String:
 var roles:Array=["ST","LW","RW","CM","CM","DM","LB","CB","CB","RB","GK"]
 match formation_name:
  "4-4-2": roles=["ST","LW","RW","CM","ST","DM","LB","CB","CB","RB","GK"]
  "3-5-2": roles=["ST","LB","RB","CM","ST","DM","CB","CB","CB","CM","GK"]
  "4-2-3-1": roles=["ST","LW","RW","DM","CM","DM","LB","CB","CB","RB","GK"]
 return roles[slot]
static func slot_for(role:String,formation_name:String)->int:
 if role in Profile.EXTENDED_ROLES:
  match role:
   "CAM": return 3 if formation_name in ["4-4-2","3-5-2"] else 4
   "SS": return 4
   "LCM": return 3
   "RCM": return 9 if formation_name=="3-5-2" else (5 if formation_name in ["4-4-2","4-2-3-1"] else 4)
   "LM": return 1
   "RM": return 2
   "LWB": return 1 if formation_name=="3-5-2" else 6
   "RWB": return 2 if formation_name=="3-5-2" else 9
 for i in range(11):
  if role_for(i,formation_name)==role: return i
 return 1 if role=="LW" else 2 if role=="RW" else Profile.slot(role)

static func formation(name:String)->Array:
 match name:
  "4-4-2": return [Vector2(-7,2),Vector2(-24,17),Vector2(24,17),Vector2(-7,20),Vector2(7,2),Vector2(7,20),Vector2(-25,31),Vector2(-8,34),Vector2(8,34),Vector2(25,31),Vector2(0,50)]
  "3-5-2": return [Vector2(-7,2),Vector2(-26,17),Vector2(26,17),Vector2(-8,17),Vector2(7,2),Vector2(0,25),Vector2(-22,33),Vector2(0,35),Vector2(22,33),Vector2(9,19),Vector2(0,50)]
  "4-2-3-1": return [Vector2(0,2),Vector2(-23,11),Vector2(23,11),Vector2(-8,25),Vector2(0,13),Vector2(8,25),Vector2(-25,32),Vector2(-8,35),Vector2(8,35),Vector2(25,32),Vector2(0,50)]
 return [Vector2(0,1),Vector2(-21,5),Vector2(21,5),Vector2(-11,16),Vector2(11,16),Vector2(0,23),Vector2(-25,30),Vector2(-8,34),Vector2(8,34),Vector2(25,30),Vector2(0,50)]
# Coordinates normalized to the home-team half; adjusted user anchor is
# physical, not cosmetic. The opponent and every other home player retain
# the selected formation. All new slots avoid the ST/keeper.
static func with_user_role(positions:Array,role:String,formation_name:String)->Array:
 var result:=positions.duplicate()
 if role not in Profile.EXTENDED_ROLES: return result
 var at:Vector2={
  "CAM":Vector2(0,12),"SS":Vector2(6,8),
  "LCM":Vector2(-11,18),"RCM":Vector2(11,18),
  "LM":Vector2(-25,17),"RM":Vector2(25,17),
  "LWB":Vector2(-27,25),"RWB":Vector2(27,25)
 }[role]
 result[slot_for(role,formation_name)]=at
 return result

static func rated(role:String,ovr:int,variation:int=0)->Dictionary:
 var offsets:Dictionary={"ST":[1,6,-2,2,-11,0,1],"LW":[5,1,0,5,-8,1,-3],"RW":[5,1,0,5,-8,1,-3],"CM":[0,-2,6,3,0,4,-1],"DM":[-2,-7,5,0,6,4,3],"CB":[-3,-10,-2,-5,7,1,6],"LB":[4,-6,2,0,4,5,0],"RB":[4,-6,2,0,4,5,0],"GK":[-5,-14,-1,-9,8,0,5],"CAM":[0,3,7,5,-6,0,-3],"SS":[2,6,2,5,-8,0,0],"LCM":[0,-2,6,2,1,4,0],"RCM":[0,-2,6,2,1,4,0],"LM":[4,0,3,3,-3,4,-2],"RM":[4,0,3,3,-3,4,-2],"LWB":[4,-5,3,1,3,6,-1],"RWB":[4,-5,3,1,3,6,-1]}
 var out:Dictionary={"role":role}
 var bias:Array=offsets.get(role,offsets.CM)
 for i in Profile.STATS.size(): out[Profile.STATS[i]]=clampi(ovr+bias[i]+variation,40,99)
 var target:=clampi(ovr+variation,40,99)
 for attempt in range(20):
  var difference:=target-Profile.rating(out)
  if difference==0: break
  for key in Profile.STATS: out[key]=clampi(int(out[key])+signi(difference),40,99)
 return out
static func profile(config:Dictionary)->Dictionary:
 var p:=Profile.defaults()
 p.merge(rated(config.role,config.ovr),true)
 for k in ["role","age","height","weight","foot"]: p[k]=config[k]
 p.dominant_foot="left" if p.foot=="Sol" else "right"
 p.weak_foot=config.weak_foot
 p.first="Test"
 p.last="Futbolcusu"
 return p
static func roster(role:String,ovr:int,side:int,slot:int)->Dictionary:
 var result:=rated(role,ovr,0 if role=="GK" else (slot*7+side*3)%5-2)
 result.dominant_foot="left" if (slot+side*3)%4==1 else "right"
 result.weak_foot=2+(slot+side)%3
 return result


# Stable fictional squad names (not claims about actual licensed rosters).
# Club + slot determinism keeps names across saves, replays and return legs.
const FIRST_NAMES=["Emir","Kaan","Aras","Kerem","Mert","Ozan","Efe","Deniz","Baran","Can","Bora","Eren","Yiğit","Umut","Ali","Onur","Doruk","Alp","Selim","Cem","Tolga","Sarp","Yusuf"]
const LAST_NAMES=["Aydın","Kaya","Çelik","Demir","Yılmaz","Sarı","Koç","Arslan","Aksoy","Kurt","Şahin","Taş","Güneş","Yavuz","Öztürk","Özkan","Kılıç","Polat","Kara","Acar","Kaplan","Aslan","Bulut"]
static func roster_name(club:String,side:int,index:int)->Dictionary:
 var seed:=absi(club.hash())
 return {"first":FIRST_NAMES[posmod(seed+index+side*11,FIRST_NAMES.size())],"last":LAST_NAMES[posmod(seed / 23 + index*7+side*5,LAST_NAMES.size())]}
