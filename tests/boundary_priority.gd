extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Football=preload("res://scripts/football.gd")
var checks:=0
var failures:=0
const DT:=1.0/60.0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok:
		print("PASS BOUNDARY_PRIORITY ",label)
	else:
		failures+=1
		push_error("FAIL BOUNDARY_PRIORITY "+label)
func _initialize()->void:
	run.call_deferred()
func arrange(m:Node3D)->void:
	for i in m.players.size():
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-22 if i%2==0 else 22,0.02,30)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.cooldown=1.0
	m.touch_delay=0.0
	m.controls.clear_input()
	m.controls.clear_actions()
	m.flagged.clear()
func strike_across(m:Node3D,start:Vector3,direction:Vector3,near_player:CharacterBody3D,near_pos:Vector3,old_touch:int,whole:bool=true)->bool:
	arrange(m)
	near_player.position=near_pos
	near_player.facing=-direction
	m.reset_ball(start)
	m.restart=""
	m.ball.freeze=false
	m.last_touch=old_touch
	m.release_player=m.players[1 if old_touch==0 else 11]
	m.touch_delay=0.0
	m.ball.strike(direction,8.8,0.0)
	for i in range(20):
		await physics_frame
		var pos:Vector3=m.ball.position
		var x_limit:=34.0+Football.RADIUS if whole else 34.0
		var z_limit:=52.5+Football.RADIUS if whole else 52.5
		if absf(pos.x)>x_limit or absf(pos.z)>z_limit:
			return true
	return false
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3):
		await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	# Ball physically crosses x=34.11 before nearby opponent can reclaim it.
	check(await strike_across(m,Vector3(33.8,0.12,0),Vector3.RIGHT,m.players[11],Vector3(34.45,0.02,0.8),0),"physical whole-ball touchline crossing")
	check(m.ball.position.x>34.0+Football.RADIUS and m.flat(m.players[11].position-m.ball.position).length()<1.1,"out-of-play ball was within old opposing claim radius")
	var clock_before:float=m.clock
	m._physics_process(DT)
	check(m.restart=="Taç" and m.taker.team==1 and m.last_touch==0,"throw awarded from pre-crossing last touch, not opponent nearby")
	check(is_equal_approx(m.clock,clock_before+DT) and m.diagnostic_counts.throw_awarded[1]==1,"clock advances once and actual throw counted once")
	# Goal-line crossing: defending team touches last; attacker outside would
	# previously reclaim it and incorrectly convert the corner to a goal kick.
	var corner_before:int=m.diagnostic_counts.corner_awarded[0]
	var goal_kicks_before:Array=m.diagnostic_counts.goal_kick_awarded.duplicate()
	check(await strike_across(m,Vector3(15,0.12,-52.2),Vector3.FORWARD,m.players[1],Vector3(15.8,0.02,-52.85),1),"physical whole-ball goal-line crossing")
	check(m.ball.position.z< -52.5-Football.RADIUS and m.flat(m.players[1].position-m.ball.position).length()<1.1,"out-of-play ball was within old attacking claim radius")
	m._physics_process(DT)
	check(m.restart=="Korner" and m.taker.team==0 and m.last_touch==1,"actual corner no longer converted to goal kick")
	check(m.diagnostic_counts.corner_awarded[0]==corner_before+1 and m.diagnostic_counts.goal_kick_awarded==goal_kicks_before,"corner counted exactly once")
	# Centre has crossed the painted line but the entire ball has not.
	var throw_before:Array=m.diagnostic_counts.throw_awarded.duplicate()
	check(await strike_across(m,Vector3(33.8,0.12,0),Vector3.RIGHT,m.players[11],Vector3(20,0.02,10),0,false),"partial physical line crossing")
	check(m.ball.position.x>34.0 and m.ball.position.x<=34.0+Football.RADIUS,"whole ball still in play")
	m._physics_process(DT)
	check(m.restart=="" and m.diagnostic_counts.throw_awarded==throw_before,"partial crossing never ends live play")
	# Attacker last touch outside the posts remains an ordinary goal kick.
	check(await strike_across(m,Vector3(15,0.12,-52.2),Vector3.FORWARD,m.players[11],Vector3(15.8,0.02,-52.85),0),"physical attacker goal-line miss")
	m._physics_process(DT)
	check(m.restart=="Aut" and m.taker.team==1 and m.last_touch==0,"attacker miss remains a genuine goal kick")
	# Real goal through the mouth: no new claim changes last touch or score.
	check(await strike_across(m,Vector3(0,0.12,-52.2),Vector3.FORWARD,m.players[11],Vector3(0.8,0.02,-52.85),0),"physical goal-mouth crossing")
	m._physics_process(DT)
	check(m.restart=="Santra" and m.taker.team==1 and m.score==[1,0] and m.last_touch==0,"actual goal and kickoff unchanged")
	# A pending foul with ball still inside must remain a foul, not a boundary.
	arrange(m)
	var victim:CharacterBody3D=m.players[1]
	var aggressor:CharacterBody3D=m.players[11]
	victim.position=Vector3(0,0.02,0)
	victim.facing=Vector3.FORWARD
	victim.velocity=Vector3.ZERO
	aggressor.position=Vector3(0,0.02,0.5)
	aggressor.velocity=Vector3.FORWARD*7.0
	m.reset_ball(Vector3(0,0.12,-0.7))
	m.restart=""
	m.ball.freeze=false
	m.carrier=victim
	m.last_touch=0
	check(m.reckless_rear_contact(aggressor,victim,m.ball.position),"genuine in-play rear foul geometry")
	m._physics_process(DT)
	check(m.restart=="Serbest vuruş" and m.taker.team==0,"real in-play foul priority preserved")
	# At the halftime tick, a crossing occurred before the pending whistle.
	check(await strike_across(m,Vector3(33.8,0.12,0),Vector3.RIGHT,m.players[11],Vector3(34.45,0.02,0.8),0),"physical crossing immediately before halftime")
	m.clock=float(m.match_duration_seconds)*0.5-DT*0.5
	m.half=false
	m._physics_process(DT)
	check(m.restart=="Taç" and m.taker.team==1 and not m.half,"already crossed ball classified before halftime, no retroactive whistle")
	check(m.clock>=float(m.match_duration_seconds)*0.5,"boundary tick still advances the half clock")
	arrange(m)
	m.half=false
	m.clock=float(m.match_duration_seconds)*0.5
	m.reset_ball(Vector3.ZERO+Vector3.UP*0.12)
	m.restart=""
	m.ball.freeze=false
	m._physics_process(DT)
	check(m.half and m.restart=="Santra" and m.taker.team==1,"subsequent normal halftime whistle preserved")
	# Existing restart phase itself remains frozen and cannot be double-awarded.
	var before:Array=m.diagnostic_counts.throw_awarded.duplicate()
	clock_before=m.clock
	m._physics_process(DT)
	check(m.diagnostic_counts.throw_awarded==before and is_equal_approx(m.clock,clock_before),"stoppage remains frozen and no duplicate award")
	# Full-time boundary is still classified, but the completed match must
	# not await or execute the newly awarded restart.
	check(await strike_across(m,Vector3(33.8,0.12,0),Vector3.RIGHT,m.players[11],Vector3(34.45,0.02,0.8),0),"physical throw crossing at full time")
	m.clock=float(m.match_duration_seconds)-DT*0.5
	m.half=true
	m.finished=false
	m._physics_process(DT)
	check(m.finished and m.restart=="Taç" and m.taker.team==1,"expiry throw classified and final whistle immediate")
	clock_before=m.clock
	var fulltime_passes:Array=m.match_passes.duplicate()
	for i in range(120):
		m._physics_process(DT)
	check(m.finished and m.ball.freeze and m.match_passes==fulltime_passes and is_equal_approx(m.clock,clock_before),"no kickoff/throw execution or clock after fulltime")
	m.finished=false
	check(await strike_across(m,Vector3(0,0.12,-52.2),Vector3.FORWARD,m.players[11],Vector3(0.8,0.02,-52.85),0),"physical goal crossing at full time")
	m.clock=float(m.match_duration_seconds)-DT*0.5
	m.half=true
	var score_before:int=m.score[0]
	m._physics_process(DT)
	check(m.finished and m.score[0]==score_before+1 and m.restart=="Santra","expiry goal counted once before immediate final whistle")
	clock_before=m.clock
	m._physics_process(DT)
	check(m.finished and m.score[0]==score_before+1 and is_equal_approx(m.clock,clock_before),"expiry goal never duplicates or resumes")
	m.queue_free()
	await process_frame
	print("BOUNDARY_PRIORITY %d/%d" % [checks-failures,checks])
	quit(1 if failures else 0)
