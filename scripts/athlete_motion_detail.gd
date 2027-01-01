extends RefCounted
## Secondary articulation on the existing CC0 weighted rig. This layer never
## writes ball, character-body position, stamina or the authoritative clock.

static func kick_yaw(technique:String,foot:int)->float:
	var side:=float(2*foot-1)
	match technique:
		"PLASE": return side*0.34
		"DIŞ": return -side*0.30
		"AŞIRT": return side*0.09
	return 0.0

static func breath(time:float,stamina:float,pace:float)->float:
	var fatigue:=1.0-clampf(stamina,0.0,1.0)
	return sin(time*TAU*lerpf(0.29,0.72,fatigue))*lerpf(0.009,0.027,fatigue)*(1.0-smoothstep(0.25,2.0,pace))

static func wrist(elbow:float,swing:float,side:float,effort:float)->Quaternion:
	# Subtle flexion/pronation; no extra bones or draw surfaces.
	return Quaternion.from_euler(Vector3(clampf(-0.10*elbow+0.07*swing,-0.22,0.18)*effort,side*0.12*effort,side*0.07*effort))

static func celebration_style(running:bool,credited:bool,late:bool,margin_after:int)->String:
	if not credited: return "team_response"
	if late and margin_after==1: return "victory_jump"
	if running: return "knee_slide"
	if late and margin_after==0: return "fist_pump"
	return "arms_wide"

# Approximate points on the original cleat shell, in foot-bone space.
# The medial/lateral points are distinct from the default toe and mirrored.
static func kick_surface(technique:String,foot:int)->Vector3:
	var side:=float(2*foot-1)
	match technique:
		"PLASE": return Vector3(-side*0.043,-0.025,-0.095)
		"DIŞ": return Vector3(side*0.041,-0.020,-0.105)
	return Vector3(0,-0.025,-0.14)
