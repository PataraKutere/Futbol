extends SceneTree
const K=preload("res://scripts/keeper_balance.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
var baseline:=false
var m

func _initialize()->void:
	baseline=OS.get_cmdline_user_args().has("--baseline")
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("KEEPER_REBOUND_0190 "+label)

func choose_seed(team:int,index:int)->int:
	for n in range(1,10000):
		if K.contact_roll(n,team,index)>0.98: return n
	return 0

func real_contact(team:int,side:float,x:float,y:float,lateral:float,direction_x:float,speed:float)->Dictionary:
	for athlete in m.players:
		athlete.position=Vector3(22.0 if athlete.team==0 else -22.0,0.02,10.0)
		athlete.velocity=Vector3.ZERO
		athlete.clear_tackle()
	var p=m.team_keeper(team)
	var origin:=Vector3(x,y,-side*49.65)
	p.position=Vector3(x-lateral,0.02,-side*50.0)
	p.velocity=Vector3.ZERO
	p.save_time=0.0
	p.dive_time=0.0
	p.jump_height=0.0
	m.reset_ball(origin)
	m.restart=""
	m.ball.freeze=false
	m.last_touch=1-team
	m.match_rng.seed=choose_seed(team,m.keeper_contact_index[team]+1)
	var incoming:=Vector3(direction_x,0,-side).normalized()*speed
	m.ball.linear_velocity=incoming
	m.ball.spin=2.5
	var saves:int=m.saves
	var attempts:int=m.diagnostic_counts.keeper_attempts[team]
	var parries:int=m.diagnostic_counts.keeper_parries[team]
	m.keeper_step(p,side,DT)
	check(m.ball.position.distance_to(origin)<0.0001,"accepted contact does not relocate the ball")
	check(m.diagnostic_counts.keeper_attempts[team]==attempts+1 and m.saves==saves+1,"real physical contact registers exactly once")
	check(m.last_touch==team,"real contact updates correct last touch")
	var is_parry:bool=m.diagnostic_counts.keeper_parries[team]==parries+1
	await physics_frame
	var actual:Vector3=m.ball.linear_velocity
	var planar:=Vector3(actual.x,0,actual.z)
	var reverse:=maxf(0.0,-planar.dot(incoming.normalized()))/speed
	var ratio:=planar.length()/speed
	if is_parry:
		check(m.carrier==null,"parried ball remains loose")
		check(actual.length()<speed,"response sheds kinetic speed")
		if not baseline:
			check(reverse<=0.245,"backward energy is bounded, not a violent reverse")
			check(ratio<=0.625,"parry does not retain shot power")
			if y<0.23: check(actual.y<0.37,"low parry remains on turf")
	else:
		check(m.carrier==p and m.ball.linear_velocity.length()<4.0,"aligned catch holds by physical impulse")
	m.keeper_step(p,side,DT)
	check(m.diagnostic_counts.keeper_attempts[team]==attempts+1,"no repeated contact roll on same shot")
	return {"parry":is_parry,"ratio":ratio,"reverse":reverse,"loft":actual.y}

func routed_shot(fail:bool)->void:
	for athlete in m.players:
		athlete.position=Vector3(22.0 if athlete.team==0 else -22.0,0.02,12.0)
		athlete.velocity=Vector3.ZERO
		athlete.clear_tackle()
	var p=m.team_keeper(1)
	var shooter=m.players[2]
	var x:=3.10 if fail else 0.25
	var origin:=Vector3(x,0.112,-49.62)
	p.position=Vector3(x-(0.89 if fail else 0.08),0.02,-50.1)
	p.velocity=Vector3.ZERO
	p.save_time=0.0
	p.dive_time=0.0
	p.jump_height=0.0
	shooter.position=origin+Vector3.BACK*0.58
	shooter.position.y=0.02
	m.reset_ball(origin)
	m.restart=""
	m.ball.freeze=false
	m.carrier=shooter
	m.cooldown=0.0
	check(m.kick(shooter,Vector3(3.25 if fail else 0.25,0,-52.5),16.0,0.0,0.0,"shot"),"real rolling shot enters active-shot route")
	shooter.position=Vector3(22.0,0.02,10.0)
	await physics_frame
	m.touch_delay=0.0
	if fail:
		for seed in range(1,10000):
			if K.contact_roll(seed,1,m.keeper_contact_index[1]+1)<0.01:
				m.match_rng.seed=seed
				break
	else:
		m.match_rng.seed=choose_seed(1,m.keeper_contact_index[1]+1)
	var before:int=m.saves
	var attempts:int=m.diagnostic_counts.keeper_attempts[1]
	m.update_carrier(DT)
	check(m.carrier==null,"generic claim cannot capture active incoming AI-keeper shot")
	m.record_control(null)
	m.keeper_step(p,1.0,DT)
	check(m.diagnostic_counts.keeper_attempts[1]==attempts+1,"actual keeper contact owns the shot")
	if fail:
		check(m.saves==before and m.carrier==null,"difficult contacted ball can still genuinely miss")
		await physics_frame
		m.update_carrier(DT)
		check(m.carrier==null,"miss cannot be rescued by next generic-radius claim")
	else:
		check(m.saves==before+1 and m.active_shot.is_empty(),"real save is counted and resolves active shot")

func run()->void:
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	var total:=0
	var parries:=0
	var severe:=0
	var max_reverse:=0.0
	var ratio_sum:=0.0
	var reverse_sum:=0.0
	var low_loft_sum:=0.0
	var low_count:=0
	var high_count:=0
	for team in [0,1]:
		var side:=1.0 if team==1 else -1.0
		for mirror in [-1.0,1.0]:
			# Front, near-side, far-side and diagonal incoming vectors.
			# Real match keeper_step, both ends, mirrored actual positions.
			for fixture in [[0.4,0.12,0.08,0.0,15.0],[0.9,0.12,0.53,-1.0,27.0],[0.9,0.12,0.53,1.0,26.0],
					[2.9,0.13,0.50,-0.25,28.0],[2.9,1.10,0.40,0.0,28.0],[0.8,1.45,0.50,-0.9,28.0],
					[0.7,0.60,0.30,0.0,18.0],[0.5,1.45,0.25,0.15,26.0]]:
				var result:=await real_contact(team,side,mirror*float(fixture[0]),float(fixture[1]),mirror*float(fixture[2]),mirror*float(fixture[3]),float(fixture[4]))
				total+=1
				if result.parry:
					parries+=1
					ratio_sum+=result.ratio
					reverse_sum+=result.reverse
					max_reverse=maxf(max_reverse,result.reverse)
					if result.reverse>0.25: severe+=1
					if float(fixture[1])<0.23:
						low_count+=1
						low_loft_sum+=result.loft
					if float(fixture[1])>=1.10: high_count+=1
	check(parries>12 and parries<total and low_count>4 and high_count>4,"mix of real low/high parries and holds")
	print("KEEPER_PHYSICAL_0190 ",JSON.stringify({"contacts":total,"parries":parries,"low_parries":low_count,"high_parries":high_count,
		"severe_reverse":severe,"max_reverse_ratio":max_reverse,"mean_reverse_ratio":reverse_sum/maxi(1,parries),"mean_planar_ratio":ratio_sum/maxi(1,parries),"mean_low_vertical":low_loft_sum/maxi(1,low_count)}))
	if not baseline:
		check(severe==0,"no high-power reversed rebounds in physical matrix")
		await routed_shot(false)
		await routed_shot(true)
	print("KEEPER_REBOUND_0190 ",checks-failures,"/",checks)
	m.queue_free()
	await process_frame
	quit(failures)
