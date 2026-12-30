extends RefCounted
## Optional match time profile. Four real active minutes retains the original
## simulation. Longer options change only match schedule and fatigue clock.
const DEFAULT_SECONDS:int = 240
const OPTIONS_MINUTES:Array[int] = [4,6,8]
const OPTIONS_SECONDS:Array[int] = [240,360,480]

static func valid_minutes(value:Variant)->int:
	if not (value is int or value is float):
		return 4
	var number:=float(value)
	for option in OPTIONS_MINUTES:
		if number==float(option): return option
	return 4

static func valid_seconds(value:Variant)->int:
	if not (value is int or value is float):
		return DEFAULT_SECONDS
	var number:=float(value)
	for option in OPTIONS_SECONDS:
		if number==float(option): return option
	return DEFAULT_SECONDS

static func scale(seconds:int)->float:
	return float(valid_seconds(seconds))/float(DEFAULT_SECONDS)

static func reference_rate(seconds:int)->float:
	return float(DEFAULT_SECONDS)/float(valid_seconds(seconds))

static func reference_clock(elapsed:float,seconds:int)->float:
	# Preserve the original four-minute path exactly, including floating values.
	return elapsed if seconds==DEFAULT_SECONDS else elapsed*reference_rate(seconds)

static func lock_seconds(preference_minutes:int,resume:Dictionary={},is_resume:bool=false)->int:
	# An old save without an explicit duration must remain a four-minute match,
	# irrespective of what the next-match menu now says.
	if is_resume:
		return valid_seconds(resume.get("match_duration_seconds",DEFAULT_SECONDS))
	return valid_minutes(preference_minutes)*60
