extends RefCounted
## Deliberate 0.12.17 BALANCE profile, layered on unchanged 0.12.14 tuning.
## Only tactical choices, pressure and physical interception/clearance behavior.
const PROFILE_ID:="0.12.17-balance"
const WIDE_ROLE_X:=17.0
const WING_MIN_X:=28.8
const WING_MAX_X:=32.2
const FLANK_BACK_X:=31.2
const CROSS_MIN_X:=22.0
const CROSS_MIN_DEPTH:=34.0
const CROSS_MIN_HOLD:=0.65
const CLEAR_MIN_X:=23.5
const CLEAR_OWN_DEPTH:=-10.0
const CLEAR_PRESSURE:=2.40
const CLEAR_SPEED:=15.5
const CLEAR_LOFT:=0.40
const OFFSIDE_DECISION_TOLERANCE:=0.68
const OFFSIDE_RUN_MARGIN:=1.65
const OFFSIDE_RECOVER_MARGIN:=-1.10
const OFFSIDE_RUN_WINDOW:=2.15
const FOUL_CONTACT_RADIUS:=0.64
const FOUL_RELATIVE_CLOSING:=1.40
const FOUL_RUN_SPEED:=5.6
const FOUL_BALL_DISTANCE:=0.82
const FOUL_REAR_DOT:=-0.55

const EDGE_CONTACT_X:=27.8
const EDGE_POKE_RELATIVE:=1.35
const EDGE_LOOSE_CONTACT_RADIUS:=0.37

# Earlier tracking and body coverage remain physical, not ball attraction.
const KEEPER_TRACK_TIME:=1.55
const KEEPER_REACT_TIME:=0.65
const KEEPER_MOVE_FACTOR:=4.0
const KEEPER_BODY_REACH:=1.13

# Avoid a speculative long shot when a real unpressured carry is available.
const LONG_SHOT_MIN_DEPTH:=29.5
const CARRY_TO_DEPTH:=35.0

# Full arm extension covers a swept contact only while diving.
const KEEPER_ARM_REACH:=1.51
const KEEPER_DIVE_EXTENSION:=0.14
