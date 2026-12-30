extends RefCounted
## 0.12.22 tactical/physical contact layer. No rule decisions generated here.
const RUN_START_DEPTH:=9.0
const RUN_END_DEPTH:=35.0
const RUN_LINE_GAP:=6.0
const RUN_MAX_LEAD:=2.4
const BLOCK_RADIUS:=0.58
const BLOCK_REACH_HEIGHT:=0.83
const BLOCK_SPEED:=12.0
const DUEL_RADIUS:=0.67
const DUEL_CLOSING:=2.8

static func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0,v.z)

static func depth_run_target(progress:float,line:float,ball_depth:float,forward_speed:float,carrier_forward:float,held:float,stamina:float)->float:
	if ball_depth<RUN_START_DEPTH or ball_depth>RUN_END_DEPTH or progress<line-RUN_LINE_GAP or progress>line+0.4 or carrier_forward<0.45 or held>1.8 or stamina<0.45:
		return -INF
	# A moving forward accelerates through the line; the real kick snapshot,
	# not this target, determines whether he is onside when released.
	return minf(49.0,line+clampf(1.3+forward_speed*0.18,1.3,RUN_MAX_LEAD))

static func shot_contact(ball_at:Vector3,ball_velocity:Vector3,player_at:Vector3,player_velocity:Vector3,dt:float,future:bool=false)->Vector3:
	if ball_at.y>BLOCK_REACH_HEIGHT or ball_at.y<0.0: return Vector3.ZERO
	var relative:=flat(ball_velocity-player_velocity)
	if relative.length()<BLOCK_SPEED: return Vector3.ZERO
	var offset:=flat(ball_at-player_at)
	var start:=offset if future else offset-relative*dt
	var end:=offset+relative*dt if future else offset
	var n:=preload("res://scripts/boundary_balance.gd").contact_normal(start,end,BLOCK_RADIUS)
	if n.length_squared()<0.5 or relative.normalized().dot(n)>-0.42: return Vector3.ZERO
	return n

static func late_duel(aggressor_at:Vector3,aggressor_v:Vector3,victim_at:Vector3,victim_v:Vector3,victim_facing:Vector3,ball_at:Vector3)->bool:
	var offset:=flat(aggressor_at-victim_at)
	var relative:=flat(aggressor_v-victim_v)
	var speed:=flat(aggressor_v).length()
	if offset.length()<0.05 or offset.length()>DUEL_RADIUS or speed<4.8 or ball_at.y>0.55: return false
	var normal:=offset.normalized()
	# Late lateral/rear collision. No offence for a legal frontal challenge
	# or shoulder-to-shoulder running without closing impact.
	var facing:=flat(victim_facing).normalized()
	if normal.dot(facing)>0.10 or -relative.dot(normal)<DUEL_CLOSING: return false
	var to_ball:=flat(ball_at-aggressor_at)
	if to_ball.length()<0.88 or to_ball.length()>2.0: return false
	return to_ball.normalized().dot(flat(aggressor_v).normalized())<0.65
