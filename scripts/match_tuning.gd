extends RefCounted
## FROZEN reference profile: FUTBOL 0.12.14 (ca5599a).
## Keep these numbers identical in feature commits. Balance changes require a
## dedicated commit, explicit profile revision and updated tuning-lock evidence.
const PROFILE_ID:="0.12.14-reference"
const BALL_RADIUS:=0.11
const BALL_MASS:=0.43
const BALL_GROUND_DRAG:=1.35
const BALL_AIR_DRAG:=0.012
const BALL_MAX_SPEED:=31.0
const BALL_FRICTION:=0.48
const BALL_BOUNCE:=0.45
const BALL_SPIN_MAX:=9.0
const KICK_MIN_SPEED:=3.0
const KICK_MAX_SPEED:=29.0
const PASS_ARRIVE_NEAR:=5.5
const PASS_ARRIVE_FAR:=11.0
const PASS_DISTANCE_NEAR:=12.0
const PASS_DISTANCE_FAR:=42.0
const PASS_DISTANCE_FACTOR:=4.6
const PASS_SKILL_MIN:=0.90
const PASS_SKILL_MAX:=1.15
const PASS_MIN:=7.0
const PASS_MAX:=23.0
const PASS_THROUGH_BONUS:=1.0
const PASS_GROUND_LOFT:=0.12
const PASS_THROUGH_LOFT:=0.30
const SHOT_BASE_MIN:=17.0
const SHOT_BASE_MAX:=28.5
const SHOT_MIN:=12.0
const SHOT_MAX:=29.0
const SHOT_ASSIST_ANGLE_DEG:=25.0
const SHOT_ASSIST_BLEND:=0.30
const SHOT_LOW_LOFT:=0.45
const SHOT_AIR_THRESHOLD:=0.4
const SHOT_LOFT_MIN:=3.1
const SHOT_LOFT_MAX:=8.7
const SHOT_AI_POWER:=24.0
const SHOT_AI_LOFT:=1.5
const KEEPER_DEPTH:=50.5
const KEEPER_STEP_OUT:=1.65
const KEEPER_REACT_TIME:=0.30
const KEEPER_REACT_EARLY:=-0.05
const KEEPER_GOAL_REACH_X:=4.1
const KEEPER_DIVE_DURATION:=0.28
const KEEPER_DIVE_EXTENSION:=0.18
const KEEPER_MOVE_SPEED_FACTOR:=2.5
const KEEPER_DIRECT_REACH:=0.83
const KEEPER_DIRECT_HEIGHT:=1.76
const KEEPER_SAVE_TIME:=0.38
const KEEPER_CLEAR_SPEED:=10.0
const KEEPER_CLEAR_LOFT:=2.0
const KEEPER_TOUCH_DELAY:=0.45
const KEEPER_SAVE_COOLDOWN:=0.34

static func pass_speed(distance:float,quality:float=1.0)->float:
	var arriving:=lerpf(PASS_ARRIVE_NEAR,PASS_ARRIVE_FAR,smoothstep(PASS_DISTANCE_NEAR,PASS_DISTANCE_FAR,distance))
	return clampf(sqrt(PASS_DISTANCE_FACTOR*maxf(0.0,distance)+arriving*arriving)*clampf(quality,PASS_SKILL_MIN,PASS_SKILL_MAX),PASS_MIN,PASS_MAX)

static func shot_speed(power:float,quality:float=1.0)->float:
	return clampf(lerpf(SHOT_BASE_MIN,SHOT_BASE_MAX,power)*quality,SHOT_MIN,SHOT_MAX)

static func keeper_depth(ball_position:Vector3,side:float)->float:
	var approach:=1.0-smoothstep(5.0,21.0,52.5+ball_position.z*side)
	return KEEPER_DEPTH-approach*KEEPER_STEP_OUT*(1.0-smoothstep(5.0,16.0,absf(ball_position.x)))
