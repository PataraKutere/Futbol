extends RefCounted
## Optional directional assistance, not a substitute for the controller.
## The match owns actual teammate identity, lead/arrival physics and kick.
const OFF:=0
const LOW:=1
const NORMAL:=2
const MIN_INPUT:=0.12
const STRONG_INPUT:=0.78
const STRONG_POWER:=0.78
const LOW_ANGLE:=12.0
const NORMAL_ANGLE:=22.0

static func active(level:int,intent:Vector3,power:float,through:bool,lob:bool,driven:bool)->bool:
	var magnitude:=Vector3(intent.x,0,intent.z).length()
	# Neutral keeps its existing fallback, direct full stick and held
	# passes keep the previous exact manual selection and power contract.
	return level in [LOW,NORMAL] and not lob and not driven and magnitude>MIN_INPUT and magnitude<STRONG_INPUT and (through or power<STRONG_POWER)

static func angle_cap(level:int)->float:
	return LOW_ANGLE if level==LOW else NORMAL_ANGLE

static func min_alignment(level:int)->float:
	return cos(deg_to_rad(angle_cap(level)))

static func angle_of(alignment:float)->float:
	return rad_to_deg(acos(clampf(alignment,-1.0,1.0)))

static func admissible(level:int,alignment:float,distance:float,risk:float,space:float,margin:float,feasible:bool,onside:bool)->bool:
	return level in [LOW,NORMAL] and feasible and onside and alignment>=min_alignment(level) and distance>=2.5 and distance<=32.0 and risk<0.82 and space>=1.15 and margin>=-0.24

static func score(level:int,alignment:float,risk:float,space:float,margin:float)->float:
	var angle:=angle_of(alignment)
	# The ray and predicted actual lane are the priorities, never the
	# nearest body or a favorite AI slot. No distance-only bonus.
	return (1.0-risk)*12.0+(1.0-angle/angle_cap(level))*9.0+clampf(margin,0.0,1.0)*2.0+minf(3.0,space)*0.30

static func may_replace(level:int,baseline_angle:float,baseline_distance:float,baseline_risk:float,baseline_offside:bool,candidate_angle:float,candidate_distance:float,candidate_risk:float)->bool:
	# Do not exchange a deliberate short pass for a long one, or vice
	# versa, simply because another athlete is closer to the aimer.
	if absf(candidate_distance-baseline_distance)>maxf(3.0,baseline_distance*0.30): return false
	if baseline_offside: return true # candidate already confirmed onside
	var required_safety:=0.12 if level==LOW else 0.06
	var required_angle:=3.0 if level==LOW else 2.0
	# Explicit risk improvement OR tighter aim that is not materially less
	# safe. An optional mode must not turn one good pass into a risky snap.
	return candidate_risk<=baseline_risk-required_safety or (candidate_angle<=baseline_angle-required_angle and candidate_risk<=baseline_risk+0.03)
