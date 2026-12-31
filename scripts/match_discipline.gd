extends RefCounted
## Match-only discipline classification from confirmed actual fouls.
## These are game severity bands, not randomized card quotas.
const NONE:="none"
const YELLOW:="yellow"
const RED:="red"
const SECOND_YELLOW:="second_yellow"
const MINIMUM_PLAYERS:=7

static func classify(cause:String,body_gap:float,ball_gap:float,relative_speed:float,closing_speed:float,rear_dot:float,ball_first:bool,sliding:bool)->String:
	if cause not in ["reckless_rear","late_slide","rear_standing"] or body_gap>0.80 or closing_speed<1.0: return NONE
	# Invalid collision telemetry must never produce a disciplinary card.
	if not is_finite(body_gap) or not is_finite(ball_gap) or not is_finite(relative_speed) or not is_finite(closing_speed) or not is_finite(rear_dot): return NONE
	if body_gap<0.0 or ball_gap<0.0 or relative_speed<0.0 or closing_speed>relative_speed+0.01 or absf(rear_dot)>1.001: return NONE
	# A genuine excessive-force late slide, no ball and from behind.
	# Do not speculate about denial of an obvious goal-scoring opportunity.
	if sliding and not ball_first and rear_dot< -0.55 and body_gap<0.60 and ball_gap>0.82 and relative_speed>=6.5 and closing_speed>=5.5:
		return RED
	# Reckless collision requires a meaningful closing impact; mere contact
	# or a low-relative late foul is careless rather than automatically booked.
	if cause=="reckless_rear" and rear_dot< -0.55 and ball_gap>0.82 and relative_speed>=3.2 and closing_speed>=2.8:
		return YELLOW
	if cause=="late_slide" and sliding and not ball_first and relative_speed>=3.0 and closing_speed>=2.5:
		return YELLOW
	if cause=="rear_standing" and rear_dot< -0.45 and not ball_first and relative_speed>=3.2 and closing_speed>=2.8:
		return YELLOW
	return NONE

static func resulting_card(card:String,previous_yellows:int)->String:
	if card==YELLOW and previous_yellows>=1: return SECOND_YELLOW
	return card

static func clean_state(raw:Variant)->Dictionary:
	if not raw is Dictionary: return {"yellow":0,"dismissed":false,"direct_red":false}
	# A malformed snapshot cannot manufacture a card or crash a restore.
	# JSON numerics are allowed for legacy saves; only real booleans can
	# mark a direct dismissal (e.g. the string "false" must not dismiss).
	var count:Variant=raw.get("yellow",0)
	var yellow:=0
	if (count is float or count is int) and is_finite(float(count)):
		yellow=int(clampf(float(count),0.0,2.0))
	var red:Variant=raw.get("direct_red",false)
	var direct:bool=red is bool and red==true
	var dismissed:bool=direct or yellow>=2
	return {"yellow":yellow,"dismissed":dismissed,"direct_red":direct}
