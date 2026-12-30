extends SceneTree
const Balance=preload("res://scripts/keeper_balance.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String) -> void:
	checks+=1
	if ok: print("PASS KEEPER ",label)
	else:
		failures+=1
		push_error("FAIL KEEPER "+label)

func _initialize() -> void:
	call_deferred("run")

func choose_seed(team:int,index:int,low:bool) -> int:
	for n in range(1,10000):
		var r:=Balance.contact_roll(n,team,index)
		if (r<0.03 if low else r>0.97): return n
	return 0

func run() -> void:
	var center:=Balance.miss_probability(Vector3(0.0,2.15,-52.5),Vector3(0,2.1,-50),Vector3(0,2,-26),0.8)
	var corner:=Balance.miss_probability(Vector3(3.30,2.15,-52.5),Vector3(3.1,2.1,-50),Vector3(0,2,-28),0.8)
	var soft:=Balance.miss_probability(Vector3(3.30,2.15,-52.5),Vector3(3.1,2.1,-50),Vector3(0,0,-15),0.8)
	check(center==0.0 and corner>0.45,"placed corner harder than centrally aligned save")
	check(soft<corner,"actual speed affects miss chance")
	check(Balance.miss_probability(Vector3(3.3,1.0,-52.5),Vector3(3.1,1.0,-50),Vector3(0,0,-28),0.1)<corner,"height and contact margin affect miss")
	check(Balance.contact_roll(234,1,4)==Balance.contact_roll(234,1,4),"seeded one-contact roll reproducible")
	var outward:=Balance.parry_velocity(Vector3(2.9,1.0,-50),Vector3(0,0,-28),Vector3(3.3,1.0,-52.5),1.0)
	check(outward.x>0 and outward.z<0,"fast near-post parry toward outside goal line")
	check(outward.length()<28.0,"deflection loses incoming speed")
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	var keeper=m.players[21]
	var origin:=Vector3(3.10,1.1,-50.25)
	var incoming:=Vector3(0.0,0.0,-28.0)
	m.reset_ball(origin)
	m.restart=""
	m.ball.freeze=false
	m.last_touch=0
	keeper.position=Vector3(2.7,0.02,-50.5)
	keeper.velocity=Vector3.ZERO
	keeper.save_time=0
	keeper.dive_time=0
	m.match_rng.seed=choose_seed(1,m.keeper_contact_index[1]+1,true)
	var goals_before:int=m.score[0]
	var saves_before:int=m.saves
	m.ball.linear_velocity=incoming
	m.keeper_step(keeper,1.0,1.0/60.0)
	check(m.diagnostic_counts.keeper_attempts[1]==1 and m.diagnostic_counts.keeper_misses[1]==1 and m.saves==saves_before,"physical difficult contact can miss once")
	check(m.ball.linear_velocity.is_equal_approx(incoming) and m.score[0]==goals_before,"miss does not alter velocity or fabricate goal")
	for i in range(4): m.keeper_step(keeper,1.0,1.0/60.0)
	check(m.diagnostic_counts.keeper_attempts[1]==1,"same incoming contact cannot reroll")
	for i in range(40):
		await physics_frame
		m.boundary()
		if m.score[0]>goals_before: break
	check(m.score[0]==goals_before+1,"missed ball must physically cross goal line")
	m.reset_ball(origin)
	m.restart=""
	m.ball.freeze=false
	m.last_touch=0
	keeper.position=Vector3(2.7,0.02,-50.5)
	keeper.velocity=Vector3.ZERO
	keeper.save_time=0
	keeper.dive_time=0
	m.match_rng.seed=choose_seed(1,m.keeper_contact_index[1]+1,false)
	m.ball.linear_velocity=incoming
	m.keeper_step(keeper,1.0,1.0/60.0)
	check(m.diagnostic_counts.keeper_attempts[1]==2 and m.diagnostic_counts.keeper_parries[1]==1 and m.saves==saves_before+1,"new seeded contact can make a parry")
	check(m.last_touch==1,"keeper gets real last touch on parry")
	for i in range(120):
		await physics_frame
		m.boundary()
		if m.restart!="": break
	check(m.restart=="Korner" and m.diagnostic_counts.corner_awarded[0]==1,"actual outward parry crosses end line for corner")
	check(m.score[0]==goals_before+1,"parry does not fabricate a goal")
	# Close, manageable ground shot: actual contact can collect instead of parrying.
	var ground_origin:=Vector3(0.70,0.16,-50.25)
	m.reset_ball(ground_origin)
	m.restart=""
	m.ball.freeze=false
	m.last_touch=0
	keeper.position=Vector3(0.62,0.02,-50.5)
	keeper.velocity=Vector3.ZERO
	keeper.save_time=0.0
	keeper.dive_time=0.0
	m.ball.linear_velocity=Vector3(0,0,-15)
	var collection_before:int=m.diagnostic_counts.keeper_collections[1]
	var save_before:int=m.saves
	m.keeper_step(keeper,1.0,1.0/60.0)
	check(m.carrier==keeper and m.diagnostic_counts.keeper_collections[1]==collection_before+1 and m.saves==save_before+1,"centered close ground contact collects and counts the save")
	check(m.ball.position.is_equal_approx(ground_origin),"collection never relocates the ball")
	await physics_frame
	check(m.ball.linear_velocity.length()<4.0,"collection uses an actual stopping impulse")
	m.queue_free()
	await process_frame
	print("KEEPER_BALANCE %d/%d passed"%[checks-failures,checks])
	quit(failures)
