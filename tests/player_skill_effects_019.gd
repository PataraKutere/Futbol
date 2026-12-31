extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Effects=preload("res://scripts/player_skill_effects.gd")
const Ground=preload("res://scripts/ground_pass_profile.gd")
const DT:=1.0/60.0
const RATES:=[35,60,99]
var m
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS SKILL_EFFECTS_019 ",label)
	else:
		failures+=1
		push_error("SKILL_EFFECTS_019 "+label)

func reset_scene()->void:
	m.reset_match_discipline()
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(23.0 if p.team==0 else -23.0,0.02,16.0+float(i%11)*2.0)
		p.velocity=Vector3.ZERO
		p.facing=Vector3.FORWARD
		p.anim_bridge.clear()
		p.clear_tackle()
		p.stamina=1.0
		p.header_time=0.0
		p.tackle_cooldown=3.0
		p.shield_axis=Vector3.ZERO
		p.shield_weight=0.0
	m.controls.clear_input()
	m.restart=""
	m.finished=false
	m.on_field=true
	m.clock=1.0
	m.half=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.flagged.clear()
	m.skill_move_cooldown=0.0
	m.feint_cooldown=0.0
	m.feint_time=0.0
	m.previous_manual=Vector3.ZERO
	m.ai_targets.clear()
	m.user.turn_lean=0.0

func setup_pass(d:float,pressure:bool,moving:bool)->CharacterBody3D:
	reset_scene()
	m.user.position=Vector3(0,0.02,0.60)
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0
	# Legally onside receiver: two deep rivals remain outside the lane.
	m.players[11].position=Vector3(25,0.02,-47)
	m.players[12].position=Vector3(-25,0.02,-44)
	var mate:CharacterBody3D=m.players[3]
	mate.position=Vector3(0,0.02,-d)
	mate.velocity=Vector3.RIGHT*2.5 if moving else Vector3.ZERO
	mate.facing=Vector3.RIGHT if moving else Vector3.FORWARD
	if pressure:
		m.players[13].position=Vector3(1.04,0.02,0.60)
	m.reset_ball(Vector3(0,0.12,0))
	m.ball.freeze=false
	m.cooldown=0.0
	m.carrier=m.user
	m.last_touch=m.user.team
	m.held_by=m.user
	m.held_time=0.9
	m.claim_lock=0.0
	return mate

func pass_flight(rating:int,d:float,pressure:bool=false,moving:bool=false,driven:bool=false)->Dictionary:
	var mate:=setup_pass(d,pressure,moving)
	await physics_frame
	# Real production input, windup and rigid-body impulse.
	var before:Vector3=m.ball.position
	var attempts:int=m.match_passes[0]
	m.queue_user_kick("SERT PAS" if driven else "PAS",Vector3.FORWARD,0.5)
	check(m.pending_kick.get("receiver")==mate and m.carrier==m.user and m.match_passes[0]==attempts,"same chosen teammate at input, no early kick")
	for i in 4: m.advance_kick_windup()
	check(m.intended_receiver==mate and m.ground_pass_active and m.carrier==null and m.match_passes[0]==attempts+1 and m.ball.position==before,"one actual selected pass at contact")
	var target:Vector3=m.route_receive_target
	var origin:Vector3=m.flat(m.ball.position)
	var projected_time:float=m.route_receive_remaining
	var first:=0.0
	var arrival:=0.0
	var elapsed:=0.0
	var best:=INF
	var velocity:Vector3=mate.velocity
	var previous:Vector3=origin-m.flat(mate.position)
	var best_time:=0.0
	for tick in range(1,280):
		await physics_frame
		if tick==1: first=m.flat(m.ball.linear_velocity).length()
		if moving: mate.drive(velocity/(5.0*mate.skill("speed")),false,DT)
		var relative:Vector3=m.flat(m.ball.position-mate.position)
		var segment:=relative-previous
		var fraction:=clampf(-previous.dot(segment)/maxf(0.000001,segment.length_squared()),0,1)
		var gap:=previous.lerp(relative,fraction).length()
		if gap<best:
			best=gap
			best_time=(tick-1+fraction)*DT
		previous=relative
		if origin.z-m.ball.position.z>=d and not moving:
			elapsed=tick*DT
			arrival=m.flat(m.ball.linear_velocity).length()
			break
		if moving and tick*DT>projected_time+0.4:
			elapsed=best_time
			break
	check(elapsed>0 and first<=23.0 and first>=Ground.MIN_SPEED-0.20 and (target-origin).normalized().dot(Vector3.FORWARD)>0.84,"bounded pace and selected physical pass sector")
	check(best<=(0.75 if moving else 0.30),"actual ball reaches same target or runner")
	var result:Dictionary={"rating":rating,"distance":d,"pressed":pressure,"driven":driven,"moving":moving,"launch":first,"arrival":arrival,"time":elapsed,"miss":best,"predicted_time":projected_time}
	print("SKILL_PASS ",JSON.stringify(result))
	return result

# Same crossing defender and grounded receiver in every rating band.
# Faster precise delivery can actually beat the defender's moving boot;
# do not assign the result from a rating-based probability.
func real_interception_case(rating:int)->bool:
	var mate:=setup_pass(20.0,false,false)
	var defender:CharacterBody3D=m.players[13]
	defender.position=Vector3(-4.3,0.02,-10.0)
	defender.velocity=Vector3.RIGHT*5.0
	defender.facing=Vector3.RIGHT
	await physics_frame
	m.queue_user_kick("PAS",Vector3.FORWARD,0.5)
	for tick in 4: m.advance_kick_windup()
	check(m.intended_receiver==mate and not m.flagged.has(mate),"same intended legal receiver before live interception")
	var recipient:=false
	for tick in range(180):
		await physics_frame
		defender.drive(Vector3.RIGHT,false,DT)
		var before:Vector3=m.ball.position
		m.update_carrier(DT)
		if m.carrier!=null:
			recipient=m.carrier==mate
			check(m.carrier in [mate,defender] and m.ball.position==before and m.flat(m.carrier.position-before).length()<=1.18,"actual moving boot wins the lane, no fabricated turnover")
			print("SKILL_LANE rating=",rating," received=",recipient," time=",tick*DT," contact_gap=",m.flat(m.carrier.position-before).length())
			return recipient
	check(false,"actual crossing lane must resolve a physical boot contact")
	return false

func no_recipient_setup()->void:
	setup_pass(20.0,false,false)
	for p in m.players:
		if p.team==m.user.team and p!=m.user:
			p.position=Vector3(-24.0,0.02,18.0+float(p.jersey_number)*0.5)

func free_space_pass(rating:int)->void:
	no_recipient_setup()
	await physics_frame
	var origin:Vector3=m.ball.position
	m.queue_user_kick("PAS",Vector3.RIGHT,0.5)
	check(not m.pending_kick.is_empty() and m.pending_kick.receiver==null,"no eligible teammate does not alter manual steer")
	for i in 4: m.advance_kick_windup()
	check(m.intended_receiver==null and m.carrier==null and m.ball.position==origin,"recipient-free physical directional pass")
	for i in 280:
		await physics_frame
		if m.flat(m.ball.linear_velocity).length()<0.09: break
	var displacement:Vector3=m.flat(m.ball.position-origin)
	check(displacement.x>5.0 and displacement.x<16.0 and absf(displacement.z)<0.05,"free-space pass cannot travel excessive distance or drift")
	print("SKILL_SPACE rating=",rating," travel=",displacement)

func aerial_flight(rating:int,cross:bool)->Dictionary:
	no_recipient_setup()
	await physics_frame
	var origin:Vector3=m.ball.position
	m.controls.style="KAVİS" if cross else ""
	var intended:Vector3=Vector3(m.cross_plan(m.user,Vector3.RIGHT,0.5,"KAVİS").target) if cross else m.flat(origin)+Vector3.RIGHT*19.0
	m.queue_user_kick("ORTA" if cross else "LOB",Vector3.RIGHT,0.5)
	check(not m.pending_kick.is_empty() and m.carrier==m.user,"actual lofted kick winds up")
	for i in 5: m.advance_kick_windup()
	check(m.carrier==null and m.ball.position==origin,"actual lofted release without relocation")
	var launched:=0.0
	var airborne:=false
	var elapsed:=0.0
	var land:=Vector3.INF
	for tick in range(1,220):
		await physics_frame
		if tick==1: launched=m.flat(m.ball.linear_velocity).length()
		if m.ball.position.y>0.50: airborne=true
		if airborne and m.ball.position.y<=0.24 and m.ball.linear_velocity.y<0:
			elapsed=tick*DT
			land=m.flat(m.ball.position)
			break
	var miss:=land.distance_to(intended)
	check(land.is_finite() and land.x>10.0 and miss<=2.0,"actual lofted ball lands in requested corridor")
	var result:Dictionary={"rating":rating,"cross":cross,"launch":launched,"time":elapsed,"miss":miss}
	print("SKILL_AERIAL ",JSON.stringify(result))
	return result

func setup_shot(pressure:bool)->void:
	reset_scene()
	m.user.position=Vector3(0,0.02,-32.40)
	m.user.facing=Vector3(0.50,0,-0.8660254)
	m.user.rig.rotation.y=-PI/6.0
	if pressure: m.players[13].position=Vector3(-1.04,0.02,-32.40)
	m.reset_ball(Vector3(0,0.12,-33.0))
	m.ball.freeze=false
	m.cooldown=0.0
	m.carrier=m.user
	m.claim_lock=0.0
	m.last_touch=m.user.team
	m.clock=1.0

func shot_flight(rating:int,style:String,pressure:bool)->Dictionary:
	setup_shot(pressure)
	await physics_frame
	m.controls.style=style
	var before:Vector3=m.ball.position
	var attempts:int=m.match_shots[0]
	m.queue_user_kick("ŞUT",Vector3.FORWARD,0.60)
	check(not m.pending_kick.is_empty() and m.carrier==m.user and m.match_shots[0]==attempts,"shot windup before real contact")
	for i in 6: m.advance_kick_windup()
	check(m.carrier==null and m.match_shots[0]==attempts+1 and before==m.ball.position,"one real shot impulse, no relocation")
	await physics_frame
	var actual:Vector3=m.ball.linear_velocity
	var direction:Vector3=m.flat(actual).normalized()
	var error:=rad_to_deg(absf(Vector3.FORWARD.signed_angle_to(direction,Vector3.UP)))
	check(error<4.1 and actual.length()<31.01 and actual.z< -8.0,"manual shot retains direction and physical speed cap")
	var result:Dictionary={"rating":rating,"style":style,"pressed":pressure,"speed":m.flat(actual).length(),"loft":actual.y,"error_deg":error}
	if style=="NORMAL":
		var previous:Vector3=m.ball.position
		var crossing:=Vector3.INF
		for tick in range(120):
			await physics_frame
			var point:Vector3=m.ball.position
			if point.z<=-52.5 and previous.z> -52.5:
				var fraction:=clampf((-52.5-previous.z)/(point.z-previous.z),0.0,1.0)
				crossing=previous.lerp(point,fraction)
				break
			previous=point
		check(crossing.is_finite() and absf(crossing.x)<1.5,"actual shot reaches requested goal-plane corridor, no trajectory correction")
		result["goal_x"]=absf(crossing.x)
		result["goal_y"]=crossing.y
	print("SKILL_SHOT ",JSON.stringify(result))
	return result

func setup_receive(incoming:float,pressure:bool)->void:
	reset_scene()
	m.user.position=Vector3(0,0.02,0)
	m.user.velocity=Vector3.ZERO
	m.user.facing=Vector3.BACK
	m.user.rig.rotation.y=PI
	if pressure: m.players[13].position=Vector3(1.05,0.02,0)
	m.reset_ball(Vector3(0,0.12,0.65))
	m.ball.freeze=false
	m.ball.linear_velocity=Vector3.FORWARD*incoming
	m.intended_receiver=m.user
	m.release_player=m.players[2]
	m.last_pass_side=m.user.team
	m.last_touch=m.user.team
	m.receive_window=1.0
	m.touch_delay=0.0
	m.pass_awaited=true
	m.ground_pass_active=true
	m.last_pass_distance=20.0

func first_touch(rating:int,incoming:float,pressure:bool)->Dictionary:
	setup_receive(incoming,pressure)
	await physics_frame
	var before:Vector3=m.ball.position
	m.ball.linear_velocity=Vector3.FORWARD*incoming
	var previous:int=m.match_pass_completed[0]
	m.update_carrier(DT)
	var got:bool=m.carrier==m.user
	check(m.ball.position.is_equal_approx(before),"receiving contact does not teleport")
	check(m.match_pass_completed[0]==previous+(1 if got else 0),"actual claimed contact only counts")
	await physics_frame
	var actual:Vector3=m.flat(m.ball.linear_velocity)
	var result:Dictionary={"rating":rating,"incoming":incoming,"pressure":pressure,"controlled":got,"residual":actual.dot(Vector3.FORWARD),"speed":actual.length()}
	print("SKILL_RECEIVE ",JSON.stringify(result))
	return result

func skill_move(rating:int)->Dictionary:
	reset_scene()
	m.user.position=Vector3(0,0.02,0)
	m.user.velocity=Vector3.FORWARD*2.0
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0.0
	m.user.stamina=0.90
	m.players[13].position=Vector3(0.75,0.02,-1.35)
	m.reset_ball(Vector3(0,0.12,-0.48))
	m.ball.freeze=false
	m.ball.linear_velocity=Vector3.FORWARD*2.0
	m.carrier=m.user
	m.claim_lock=0.0
	m.last_touch=m.user.team
	await physics_frame
	var start_stamina:float=m.user.stamina
	check(m.begin_skill_move(Vector3.RIGHT),"real tight dribble action queued")
	var recovery:float=m.skill_move_cooldown
	var contacted:=false
	var before:=Vector3.ZERO
	for tick in range(15):
		await physics_frame
		before=m.ball.position
		m.advance_skill_move(DT)
		if m.skill_move_last.get("result")=="controlled":
			contacted=true
			break
	check(contacted and m.ball.position==before and m.carrier==m.user,"one actual skill boot contact, no relocation")
	await physics_frame
	var actual:Vector3=m.flat(m.ball.linear_velocity)
	check(actual.x>0.10 and m.ball.position.x>before.x,"actual ball follows lateral skill")
	var result:Dictionary={"rating":rating,"quality":m.skill_move_last.get("quality",0.0),"recovery":recovery,"stamina_cost":start_stamina-m.user.stamina,"direction_error_deg":rad_to_deg(absf(Vector3.RIGHT.signed_angle_to(actual.normalized(),Vector3.UP))),"touch_speed":actual.length()}
	print("SKILL_MOVE ",JSON.stringify(result))
	return result

func career_fixture(rating:int)->Dictionary:
	var base:=Profile.defaults()
	base.first="Stat"
	base.last="Fixture"
	base.role="ST"
	for key in ["shot","pass","dribble"]: base[key]=35
	var state:=Career.fresh()
	state.club="marmara"
	state.stage="academy"
	for key in ["shot","pass","dribble"]: state.training[key]=rating-35
	# Actual on-disk profile and career, using isolated test paths.
	Profile.save_path="user://attribute_019_profile_%d.json"%rating
	Career.save_path="user://attribute_019_career_%d.json"%rating
	check(Profile.save(base,Profile.save_path) and Career.save(state,Career.save_path),"isolated career saves written")
	Profile.current=Profile.load_saved(Profile.save_path)
	Career.current=Career.load_saved(Career.save_path)
	Career.session={"kind":"trial","club":"marmara","serial":1}
	var profile_hash:=FileAccess.get_sha256(Profile.save_path)
	var career_hash:=FileAccess.get_sha256(Career.save_path)
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	check(m.career_match and int(m.user.identity.pass)==rating and int(m.user.identity.shot)==rating and int(m.user.identity.dribble)==rating,"actual loaded career training becomes physical athlete ratings")
	check(int(Profile.current.pass)==35 and int(Career.current.training.pass)==rating-35,"permanent base and training remain separate")
	return {"profile_hash":profile_hash,"career_hash":career_hash}

func increasing(a:float,b:float,c:float)->bool: return a<b and b<c
func decreasing(a:float,b:float,c:float)->bool: return a>b and b>c

func run()->void:
	check(FileAccess.get_sha256("res://scripts/match_tuning.gd")=="a0484e2a77995e921305859236d666045b2bce19d6a74fdbe68ec55e2770417b","frozen tuning unchanged")
	check(FileAccess.get_sha256("res://scripts/ground_pass_profile.gd")=="cba5fb7471489fe930dbd1cb88bbc3e780a790852a209b267faddce8899deeae","reference rolling profile unchanged")
	check(Effects.pass_quality(1.0)==1.0 and Effects.hurried_weight(1.0,Vector3.BACK,Vector3.FORWARD,0.9,0.3)==1.0 and Effects.receiving_quality(0.91,1.0,21,0.9,0.3)==0.91,"neutral contact effects match original")
	var all:Dictionary={}
	for rating in RATES:
		var hashes:=await career_fixture(rating)
		var data:Dictionary={"pass":{},"shots":{}}
		for d in [5.0,10.0,20.0,30.0]:
			data.pass[str(d)]=await pass_flight(rating,d)
		data.pass.press=await pass_flight(rating,20.0,true)
		data.pass.moving=await pass_flight(rating,20.0,false,true)
		data.pass.lane=await real_interception_case(rating)
		data.pass.driven=await pass_flight(rating,20.0,false,false,true)
		await free_space_pass(rating)
		data.pass.lob=await aerial_flight(rating,false)
		data.pass.cross=await aerial_flight(rating,true)
		for style in ["NORMAL","GÜÇ","AŞIRT"]:
			data.shots[style]=await shot_flight(rating,style,true)
		data.shots.clean=await shot_flight(rating,"NORMAL",false)
		data.receive=await first_touch(rating,18.0,true)
		data.fast=await first_touch(rating,23.0,false)
		data.dribble=await skill_move(rating)
		check(FileAccess.get_sha256(Profile.save_path)==hashes.profile_hash and FileAccess.get_sha256(Career.save_path)==hashes.career_hash,"physical gameplay tests did not mutate saved career")
		all[rating]=data
		m.queue_free()
		await process_frame
		Career.session={}
	for d in [5.0,10.0,20.0,30.0]:
		var key:=str(d)
		var lo:Dictionary=all[35].pass[key]
		var mid:Dictionary=all[60].pass[key]
		var hi:Dictionary=all[99].pass[key]
		check(increasing(lo.launch,mid.launch,hi.launch),"pass progression real launch %dm"%d)
		check(decreasing(lo.time,mid.time,hi.time),"pass progression real travel time %dm"%d)
	for rating in RATES:
		var row:Dictionary=all[rating].pass
		check(row.driven.launch>=row["20.0"].launch and row.driven.launch-row["20.0"].launch<=1.32,"firm pass remains bounded")
	check(all[35].pass.press.launch<all[35].pass["20.0"].launch-0.30 and absf(all[60].pass.press.launch-all[60].pass["20.0"].launch)<0.12,"actual pressure weighs weak pass only, neutral unchanged")
	check(increasing(all[35].pass.moving.launch,all[60].pass.moving.launch,all[99].pass.moving.launch),"moving receiver receives skill-dependent physical delivery")
	check(not all[35].pass.lane and all[99].pass.lane,"actual quicker high-rated delivery beats the same moving interceptor")
	for style in ["lob","cross"]:
		check(increasing(all[35].pass[style].launch,all[60].pass[style].launch,all[99].pass[style].launch) and decreasing(all[35].pass[style].time,all[60].pass[style].time,all[99].pass[style].time),"trained lofted "+style+" remains directed and becomes quicker")
	for style in ["NORMAL","GÜÇ","AŞIRT"]:
		check(increasing(all[35].shots[style].speed,all[60].shots[style].speed,all[99].shots[style].speed),style+" actual physical power scales with trained skill")
	check(decreasing(all[35].shots.NORMAL.error_deg,all[60].shots.NORMAL.error_deg,all[99].shots.NORMAL.error_deg),"shot accuracy improves under same pressured body geometry")
	check(decreasing(all[35].shots.NORMAL.goal_x,all[60].shots.NORMAL.goal_x,all[99].shots.NORMAL.goal_x),"actual physical lateral miss at the goal plane improves with training")
	check(all[35].shots.NORMAL.error_deg>all[35].shots.clean.error_deg+0.10,"actual side pressure increases weak shot contact error")
	check(all[35].receive.controlled and all[60].receive.controlled and all[99].receive.controlled and decreasing(all[35].receive.residual,all[60].receive.residual,all[99].receive.residual),"trained control leaves progressively less forward residual momentum")
	check(not all[35].fast.controlled and all[60].fast.controlled and all[99].fast.controlled,"faster real boot contact demands trained control, no extra reach")
	check(decreasing(all[35].dribble.recovery,all[60].dribble.recovery,all[99].dribble.recovery) and decreasing(all[35].dribble.stamina_cost,all[60].dribble.stamina_cost,all[99].dribble.stamina_cost),"trained dribble uses less stamina and recovers sooner")
	check(decreasing(all[35].dribble.direction_error_deg,all[60].dribble.direction_error_deg,all[99].dribble.direction_error_deg),"actual skill touch direction accuracy follows progression")
	print("PLAYER_SKILL_EFFECTS_019 ",checks-failures,"/",checks)
	quit(failures)
