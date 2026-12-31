extends SceneTree
const DT:=1.0/60.0
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS BYLINE_020 ",label)
	else:
		failures+=1
		push_error("FAIL BYLINE_020 "+label)
func fixture(m:Node3D,team:int,flank:float)->void:
	var side:float=1.0 if team==1 else -1.0
	m.restart=""
	m.ball.freeze=false
	for i in range(m.players.size()):
		var q:CharacterBody3D=m.players[i]
		q.position=Vector3(-flank*(14.0+float(i%5)*3),0.02,-side*(10.0+float(i%9)*2))
		q.velocity=Vector3.ZERO
		q.stamina=1.0
	var p:CharacterBody3D=m.players[12 if team==1 else 1]
	var receiver:CharacterBody3D=m.players[13 if team==1 else 2]
	var defender:CharacterBody3D=m.players[1 if team==1 else 12]
	var deep_a:CharacterBody3D=m.players[2 if team==1 else 13]
	var deep_b:CharacterBody3D=m.players[3 if team==1 else 14]
	p.position=Vector3(flank*29.5,0.02,side*38)
	p.facing=Vector3(0,0,side)
	p.velocity=p.facing*4.8
	receiver.position=Vector3(0,0.02,side*38)
	deep_a.position=Vector3(-flank*23,0.02,side*44)
	deep_b.position=Vector3(-flank*23,0.02,side*50)
	m.reset_ball(p.position+Vector3(0,0.1,side*0.65))
	m.carrier=p
	m.held_time=1.2
	m.cooldown=0
	check(m.can_progress_to_byline(p,side),"free physically attainable corridor")
	var target:Vector3=m.dribble_lane(p,side)
	check(absf(target.x)>absf(p.position.x) and target.z*side>p.position.z*side+2.0,"carry direction actually advances outside")
	check(not m.try_wide_delivery(p,side) and m.pending_kick.is_empty(),"cross to unadvanced receiver postponed without kick or counter")
	# Opponent physically occupies the route; no arbitrary extra hold.
	defender.position=Vector3(flank*31,0.02,side*41)
	check(not m.can_progress_to_byline(p,side),"closing defender shuts byline corridor")
	check(m.try_wide_delivery(p,side) and m.pending_kick.get("receiver")==receiver,"genuine pressured wide carrier retains cross option")
	m.cancel_kick_windup()
	defender.position=Vector3(-flank*20,0.02,-side*15)
	receiver.position.z=side*42
	check(m.try_wide_delivery(p,side),"advanced recipient remains viable without mandatory delay")
	m.cancel_kick_windup()
	p.position.z=side*46
	check(not m.can_progress_to_byline(p,side),"byline cutoff prevents running straight out")
	# Actual physics, not only the target-selection helper. Start at a
	# forward-running winger and let the existing contact/drive mechanism
	# carry the rigid ball into the exterior lane.
	p.position=Vector3(flank*29.5,0.02,side*38)
	p.facing=Vector3(0,0,side)
	p.velocity=p.facing*4.8
	m.reset_ball(p.position+Vector3(0,0.12,side*0.65))
	m.carrier=p
	m.held_by=p
	m.held_time=1.2
	m.cooldown=100.0
	var start:Vector3=p.position
	for tick in range(35):
		await physics_frame
		m.clock+=DT
		m.update_carrier(DT)
		m.team_step(DT)
		if m.carrier!=p or m.restart!="": break
	print("BYLINE_DRIVE ",team," x=",p.position.x," z=",p.position.z," ball=",m.ball.position)
	check(p.position.z*side>start.z*side+1.7 and absf(p.position.x)>absf(start.x)+0.4,"physical drive advances winger outward and forward")
	check(m.carrier==p and absf(m.ball.position.x)<34.0 and absf(m.ball.position.z)<52.5,"real rolling ball stays live and inside field")
	m.reset_ball(Vector3.ZERO+Vector3.UP*0.12)
	m.cancel_kick_windup()
func run()->void:
	var m:Node3D=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	await physics_frame
	m.set_physics_process(false)
	await fixture(m,0,1.0)
	await fixture(m,1,-1.0)
	m.queue_free()
	await process_frame
	print("BYLINE_020 %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
