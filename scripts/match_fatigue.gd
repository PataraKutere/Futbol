extends RefCounted
# Rates in reference 240-second active match time. Continuous maximal
# sprint depletes more than intermittent running; jogging is not standing rest.
static func step(value:float,dt:float,scale:float,skill:float,role:String,effort:float,sprinting:bool,sliding:bool)->float:
 if sliding: return value
 var work:=clampf(effort,0.0,1.0)
 var engine:=clampf(skill,0.7,1.4)
 var role_load:=0.78 if role=="GK" else (1.10 if role in ["LWB","RWB"] else (1.06 if role in ["LW","RW","LB","RB","CM","LCM","RCM","LM","RM"] else 0.96))
 var drain:=0.0155*role_load/engine*pow(work,1.75) if sprinting else 0.0012*role_load/engine*work
 var recovery:=0.0 if sprinting else 0.0185*engine*(1.0-work*0.60)
 return clampf(value+(recovery-drain)*dt*scale,0.0,1.0)

# One compressed dressing-room break, not active-match clock or pause time.
static func halftime(value:float,skill:float)->float:
 return clampf(value+(1.0-value)*0.15*clampf(skill,0.7,1.4),0.0,1.0)
