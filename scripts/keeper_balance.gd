extends RefCounted
## Save quality is evaluated once per actual contact opportunity, never
## once per frame. Central physical contacts remain reliable; fast, high
## or low corner placement and marginal reach can beat a goalkeeper.
static func miss_probability(goal:Vector3,ball_at:Vector3,velocity:Vector3,contact_edge:float) -> float:
	var corner:=smoothstep(1.05,3.40,absf(goal.x))
	var speed:=smoothstep(16.0,29.0,Vector2(velocity.x,velocity.z).length())
	var high:=smoothstep(1.55,2.26,goal.y)
	var low:=1.0-smoothstep(0.16,0.58,goal.y)
	var edge:=clampf(contact_edge,0.0,1.0)
	# Goal placement, velocity and actual glove/body margin all matter.
	# Well-aligned central stops never rely on luck.
	var difficult_height:=maxf(high,low*0.70)
	var risk:=corner*(0.10+0.26*speed+0.21*edge+0.17*difficult_height)
	risk+=corner*speed*0.08*smoothstep(1.70,2.30,ball_at.y)
	return clampf(risk,0.0,0.86)

# A planted keeper who has reached a rolling shot is not penalised twice
# for its original placement. Actual marginal stretches retain full risk,
# and high/airborne contacts are unaffected.
static func ground_contact_risk(risk:float,ball_at:Vector3,velocity:Vector3,lateral_edge:float,body_contact:bool)->float:
	if not body_contact or ball_at.y>0.23 or absf(velocity.y)>0.8:
		return risk
	var alignment:=1.0-smoothstep(0.25,0.90,lateral_edge)
	return risk*lerpf(1.0,0.42,alignment)

# A real, low, extended glove contact with margin is easier to deflect
# than a high one-handed lunge. Do not enlarge reach or forgive marginal
# fingertip/late contacts. Body stops retain their existing risk profile.
static func low_hand_contact_risk(risk:float,ball_at:Vector3,velocity:Vector3,glove_edge:float,extended:bool,body_contact:bool)->float:
	if body_contact or not extended or ball_at.y>0.23 or absf(velocity.y)>0.8: return risk
	var alignment:=1.0-smoothstep(0.38,0.90,glove_edge)
	return risk*lerpf(1.0,0.50,alignment)

static func contact_roll(seed_value:int,team:int,attempt_index:int) -> float:
	# Stable seeded contact roll independent of the AI's main RNG stream.
	return float(posmod(hash([seed_value,team,attempt_index]),1000003))/1000003.0

static func parry_velocity(ball_at:Vector3,incoming:Vector3,goal:Vector3,side:float) -> Vector3:
	var speed:=Vector2(incoming.x,incoming.z).length()
	var driven:=smoothstep(15.0,28.0,speed)
	var corner:=smoothstep(1.3,3.40,absf(goal.x))
	var outward:=signf(ball_at.x)
	if absf(ball_at.x)<0.15:
		outward=signf(goal.x) if absf(goal.x)>0.10 else (signf(incoming.x) if absf(incoming.x)>0.10 else 1.0)
	# Most contacts push the ball wide and forward; driven near-post stops
	# can redirect outward and behind the line instead, without teleporting.
	var longitudinal:=side*lerpf(1.0,0.46,corner)
	var lateral_contact:=smoothstep(1.25,3.20,absf(ball_at.x))
	var goal_side:=smoothstep(1.35,3.25,absf(goal.x))
	var glance:=maxf(lateral_contact,goal_side)*driven
	if absf(ball_at.x)>1.45 and absf(ball_at.z)>46.0 and glance>0.25:
		# An angled glove can retain part of the actual incoming momentum,
		# especially at full reach. A central aligned stop still pushes forward.
		longitudinal=side*lerpf(0.40,0.08,glance)+(incoming.z/maxf(speed,0.1))*lerpf(0.18,0.65,glance)
		if longitudinal*side<0.0:
			var distance_to_line:=maxf(0.10,52.5-absf(ball_at.z))
			var distance_outside:=maxf(0.20,3.85-absf(ball_at.x))
			# A keeper's outward glove angle avoids redirecting into the goal mouth.
			longitudinal=-side*minf(absf(longitudinal),0.72*distance_to_line/distance_outside)
	var dir:=Vector3(outward*lerpf(0.75,1.0,corner),0,longitudinal).normalized()
	var retained:=clampf(speed*lerpf(0.38,0.56,driven),6.5,16.0)
	var loft:=clampf(0.65+driven*0.85+absf(incoming.y)*0.12,0.65,2.6)
	return dir*retained+Vector3.UP*loft

# A passive contact sheds more energy when it would sharply reverse the
# incoming motion. Preserve its chosen separating direction (especially a
# geometrically safe corner) rather than rotating the ball toward the goal.
# No minimum outgoing speed or energy injection for slow balls.
static func damp_parry(outgoing:Vector3,incoming:Vector3,ball_at:Vector3,side:float,corner:bool,punch:bool)->Vector3:
	var arrival:=Vector2(incoming.x,incoming.z)
	var planar:=Vector2(outgoing.x,outgoing.z)
	var speed:=arrival.length()
	if speed>0.05 and planar.length()>0.05:
		var backward:=-planar.dot(arrival/speed)
		var reversal_ratio:=0.22 if punch else 0.18
		if backward>speed*reversal_ratio:
			planar*=speed*reversal_ratio/backward
		planar=planar.limit_length(speed*(0.58 if corner or punch else 0.49))
	else:
		planar=planar.limit_length(speed*0.49)
	if not corner and planar.y*side<0.0: planar.y=0.0
	var loft:=outgoing.y
	# A glove/boot down at a rolling ball is not an automatic chip kick.
	# Low glancing contacts mostly stay on the turf; airborne punches keep
	# their vertical release and may clear the bar.
	if ball_at.y<0.28 and absf(incoming.y)<0.8:
		loft=minf(loft,lerpf(0.08,0.36,smoothstep(0.13,0.28,ball_at.y)))
	return Vector3(planar.x,loft,planar.y).limit_length(incoming.length()*(0.62 if corner or punch else 0.52))

# A contact response uses the keeper-relative hand/body offset as well as
# the incoming velocity. It is evaluated once, at the actual contact.
static func save_response(ball_at:Vector3,incoming:Vector3,goal:Vector3,side:float,keeper_at:Vector3,keeper_velocity:Vector3,edge:float,direct:bool,handling:float=1.0)->Dictionary:
	var relative:=incoming-keeper_velocity
	var speed:=Vector2(relative.x,relative.z).length()
	var lateral:=ball_at.x-keeper_at.x
	var outward:=signf(lateral) if absf(lateral)>0.13 else signf(ball_at.x) if absf(ball_at.x)>0.15 else signf(incoming.x) if absf(incoming.x)>0.1 else signf(goal.x) if absf(goal.x)>0.1 else 1.0
	# The normal of an aligned glove faces the striker, while an extended
	# glove deflects laterally. The retained tangential component is real.
	var normal:=Vector3(outward*lerpf(0.12,0.96,clampf(absf(lateral)*0.8+edge*0.35,0.0,1.0)),0,side).normalized()
	var reflected:=relative-1.35*minf(0.0,relative.dot(normal))*normal
	var planar:=Vector3(reflected.x,0,reflected.z)
	var contact_speed:=relative.length()
	# A steeply descending ball can have little horizontal speed but still
	# carry too much energy to secure. Use full relative contact speed.
	var quality:=clampf(handling,0.85,1.12)
	var secured:=direct and absf(lateral)<0.85 and ball_at.y<0.48 and absf(goal.x)<2.45 and contact_speed<21.5*quality
	if secured:
		return {"kind":"hold" if contact_speed>=12.0 else "catch","secured":true,"velocity":Vector3(keeper_velocity.x,0,keeper_velocity.z)*0.40+Vector3(0,0,side)*0.55}
	if direct and edge<0.50 and ball_at.y>=0.48 and ball_at.y<0.98 and contact_speed<13.0*quality and absf(lateral)<0.52:
		return {"kind":"catch","secured":true,"velocity":Vector3(keeper_velocity.x,0,keeper_velocity.z)*0.35+Vector3(0,0,side)*0.45}
	# Two hands can absorb a slow, central chest-height arrival. Use the
	# existing proved body contact, a tight forward pocket and total energy.
	# High, glancing or fast balls keep the ordinary parry path.
	var forward_gap:float=(ball_at.z-keeper_at.z)*side
	if direct and edge<0.57 and ball_at.y>=0.98 and ball_at.y<=1.30 and absf(lateral)<0.43 and forward_gap>=0.18 and forward_gap<=0.88 and relative.z*side< -2.0 and contact_speed<10.8*quality and absf(relative.y)<4.0:
		return {"kind":"chest_catch","secured":true,"velocity":Vector3(keeper_velocity.x,0,keeper_velocity.z)*0.35+Vector3(0,-0.32,side*0.38)}
	# Preserve the verified near-post corner path; ordinary saves do not
	# use its minimum speed or its fixed longitudinal component.
	var legacy:=parry_velocity(ball_at,incoming,goal,side)
	if legacy.z*side<0.0:
		return {"kind":"corner","secured":false,"velocity":damp_parry(legacy,incoming,ball_at,side,true,false)}
	var punch:=ball_at.y>1.10 and speed>21.0 and edge<0.78 and absf(goal.x)<1.75
	var direction:=planar.normalized()
	if direction.length_squared()<0.01: direction=Vector3(outward,0,side*0.18).normalized()
	# Glove/arm angle directs the ball away from the goal mouth, not
	# mechanically back along the shot vector.
	direction=(direction*0.55+Vector3(outward*0.85,0,side*(0.40 if punch else 0.12))).normalized()
	if direction.z*side<0.0: direction=Vector3(direction.x,0,side*0.08).normalized()
	var retained:=clampf(speed*lerpf(0.30,0.48,smoothstep(14.0,29.0,speed)),0.0,13.0)
	if punch: retained=minf(15.0,speed*0.54)
	var loft:=clampf(0.25+absf(relative.y)*0.17+ball_at.y*0.32,0.25,2.3)
	if punch: loft=clampf(2.4+ball_at.y*0.55,2.8,4.2)
	var outgoing:Vector3=direction*retained+Vector3.UP*loft+keeper_velocity*0.18
	return {"kind":"punch" if punch else "side","secured":false,"velocity":damp_parry(outgoing,incoming,ball_at,side,false,punch)}

# Actual one-on-one approach along the ball-goal angle, only for an uncovered
# dribbler. Stay short of the ball: this is positioning, not a capture radius.
static func one_v_one_target(ball_at:Vector3,attacker_at:Vector3,attacker_facing:Vector3,side:float,covered:bool)->Vector3:
	if covered or ball_at.y>0.38 or Vector2(ball_at.x-attacker_at.x,ball_at.z-attacker_at.z).length()>1.15: return Vector3.INF
	var goal:=Vector3(0,0,-side*52.5)
	var ray:=Vector3(ball_at.x,0,ball_at.z)-goal
	var depth:=ray.z*side
	if depth<2.8 or depth>20.0 or absf(ball_at.x)>14.0: return Vector3.INF
	var goalward:Vector3=-ray.normalized()
	if Vector3(attacker_facing.x,0,attacker_facing.z).normalized().dot(goalward)<0.40: return Vector3.INF
	var advance:=minf(depth-2.0,lerpf(3.5,6.8,1.0-smoothstep(7.0,20.0,depth)))
	advance*=lerpf(1.0,0.62,smoothstep(5.0,14.0,absf(ball_at.x)))
	var point:=goal+ray*(advance/depth)
	point.x=clampf(point.x,-3.15,3.15)
	return point

static func opponent_lane_gap(ball_at:Vector3,velocity:Vector3,opponents:Array[Vector3])->float:
	var planar:=Vector3(velocity.x,0,velocity.z)
	var speed:=planar.length()
	if speed<1.0: return INF
	var heading:=planar/speed
	var nearest:=INF
	for opponent in opponents:
		var offset:=Vector3(opponent.x-ball_at.x,0,opponent.z-ball_at.z)
		var along:=offset.dot(heading)
		if along<0.35 or along>minf(5.0,speed*0.50): continue
		nearest=minf(nearest,(offset-heading*along).length())
	return nearest

# Only at a proved contact. A small glove-angle correction can avoid an
# immediately occupied loose-ball lane; no target search into goal or extra
# energy, no change to a secured catch or verified near-post corner path.
static func safer_parry(ball_at:Vector3,incoming:Vector3,outgoing:Vector3,side:float,punch:bool,opponents:Array[Vector3])->Vector3:
	var planar:=Vector3(outgoing.x,0,outgoing.z)
	if planar.length()<1.4 or planar.z*side<0.0 or opponent_lane_gap(ball_at,outgoing,opponents)>=0.85: return outgoing
	var best:=outgoing
	var best_gap:=opponent_lane_gap(ball_at,outgoing,opponents)
	for angle in [-0.18,0.18,-0.33,0.33]:
		var changed:=planar.rotated(Vector3.UP,angle)
		if changed.z*side<0.0 or changed.x*planar.x<0.0: continue
		var candidate:=damp_parry(changed+Vector3.UP*outgoing.y,incoming,ball_at,side,false,punch)
		var gap:=opponent_lane_gap(ball_at,candidate,opponents)
		if gap>best_gap+0.12:
			best_gap=gap
			best=candidate
	return best
