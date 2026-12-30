extends RefCounted
## Deliberate 0.12.16 BALANCE profile, layered on unchanged 0.12.14 tuning.
## Only tactical choices, pressure and physical interception/clearance behavior.
const PROFILE_ID:="0.12.16-balance"
const WIDE_ROLE_X:=17.0
const WING_MIN_X:=27.5
const WING_MAX_X:=31.0
const FLANK_BACK_X:=29.1
const CROSS_MIN_X:=22.0
const CROSS_MIN_DEPTH:=34.0
const CROSS_MIN_HOLD:=0.65
const CLEAR_MIN_X:=25.0
const CLEAR_OWN_DEPTH:=-12.0
const CLEAR_PRESSURE:=1.95
const CLEAR_SPEED:=15.5
const CLEAR_LOFT:=0.40
const OFFSIDE_DECISION_TOLERANCE:=0.48
const OFFSIDE_RUN_MARGIN:=1.30
const OFFSIDE_RECOVER_MARGIN:=-1.10
const OFFSIDE_RUN_WINDOW:=2.15
const FOUL_CONTACT_RADIUS:=0.64
const FOUL_RELATIVE_CLOSING:=1.40
const FOUL_RUN_SPEED:=5.6
const FOUL_BALL_DISTANCE:=0.82
const FOUL_REAR_DOT:=-0.55

const EDGE_CONTACT_X:=29.0
const EDGE_POKE_RELATIVE:=1.35
const EDGE_LOOSE_CONTACT_RADIUS:=0.37

# Earlier tracking and body coverage remain physical, not ball attraction.
const KEEPER_TRACK_TIME:=1.25
const KEEPER_REACT_TIME:=0.48
const KEEPER_MOVE_FACTOR:=3.7
const KEEPER_BODY_REACH:=0.98

# Avoid a speculative long shot when a real unpressured carry is available.
const LONG_SHOT_MIN_DEPTH:=29.5
const CARRY_TO_DEPTH:=35.0
