extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Balance=preload("res://scripts/match_balance.gd")
var failed:=0
var checks:=0

func _initialize()->void:
	call_deferred("run")
func check(ok:bool,text:String)->void:
	checks+=1
	if ok: print("PASS WIDTH ",text)
	else:
		failed+=1
		push_error("FAIL WIDTH "+text)

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	m.diagnostics_enabled=true
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	for i in range(m.players.size()):
		var p=m.players[i]
		p.position=Vector3(-20 if i%2==0 else 20,0.02,18.0+i)
		p.velocity=Vector3.ZERO
	var wing=m.players[2]
	var back=m.players[9]
	var teammate=m.players[3]
	var opponent=m.players[11]
	wing.position=Vector3(23,0.02,-20)
	wing.facing=Vector3.FORWARD
	m.reset_ball(Vector3(23,0.12,-20.65))
	m.carrier=wing
	m.cooldown=0.0
	m.held_time=1.0
	var target:Vector3=m.dribble_lane(wing,-1.0)
	check(target.x>wing.position.x and target.z<wing.position.z,"wide carrier advances toward available touchline grass")
	var saved_opponent:Vector3=opponent.position
	for flank in [-1.0,1.0]:
		wing.position=Vector3(28.0*flank,0.02,-19)
		var open:Vector3=m.dribble_lane(wing,-1.0)
		check(open.x*flank>30.0 and open.z< -21.0,"advance into open outer four metres on flank "+str(flank))
		opponent.position=Vector3(30.0*flank,0.02,-21.75)
		var closed:Vector3=m.dribble_lane(wing,-1.0)
		check(closed.x*flank<open.x*flank and closed.z< -19.0,"do not force a blocked touchline run "+str(flank))
		opponent.position=saved_opponent
	wing.position=Vector3(29,0.02,-39)
	teammate.position=Vector3(1,0.02,-43)
	m.players[21].position=Vector3(0,0.02,-50.5)
	m.players[12].position=Vector3(12,0.02,-47)
	m.reset_ball(Vector3(29,0.12,-39.6))
	m.carrier=wing
	m.held_time=1.1
	m.cooldown=0.0
	var cross_accepted:bool=m.try_wide_delivery(wing,-1.0)
	for frame in range(5): m.advance_kick_windup()
	check(cross_accepted and m.intended_receiver==teammate,"real wide delivery selects penalty-area teammate")
	var peak:=0.0
	for i in range(55):
		await physics_frame
		peak=maxf(peak,m.ball.position.y)
	check(peak>1.5 and m.ball.position.x<24.0,"cross follows actual aerial physics")
	back.position=Vector3(27,0.02,25)
	back.facing=Vector3.FORWARD
	opponent.position=Vector3(27.9,0.02,25)
	m.reset_ball(Vector3(27,0.12,24.4))
	m.carrier=back
	m.held_time=1.1
	m.cooldown=0.0
	check(m.try_touchline_clearance(back,-1.0),"trapped wide defender attempts physical touchline clearance")
	for frame in range(5): m.advance_kick_windup()
	check(m.intended_receiver==null and m.pass_awaited,"true clearance does not manufacture a receiving teammate")
	for i in range(130):
		await physics_frame
		m.boundary()
		if m.restart=="Taç": break
	check(m.restart=="Taç" and m.diagnostic_counts.throw_awarded[1]==1,"clearance physically crosses touchline and awards opponent")
	m.restart=""
	m.ball.freeze=false
	var attacker=m.user
	attacker.position=Vector3(0,0.02,0)
	attacker.facing=Vector3.FORWARD
	attacker.velocity=Vector3(0,0,-6)
	opponent.position=Vector3(0,0.02,0.49)
	opponent.velocity=Vector3(0,0,-6.4)
	m.ball.position=Vector3(0,0.12,-0.7)
	check(not m.reckless_rear_contact(opponent,attacker,m.ball.position),"parallel running contact does not invent foul")
	attacker.velocity=Vector3.ZERO
	opponent.velocity=Vector3(0,0,-7)
	check(m.reckless_rear_contact(opponent,attacker,m.ball.position),"hard relative rear contact still qualifies foul")
	# Marginal positional decision is allowed; the referee still uses strict
	# offside geometry at release, then waits for the actual receiver touch.
	m.players[21].position=Vector3(0,0,-50.5)
	opponent.position=Vector3(8,0,-35)
	for p in m.players:
		if p.team==1 and p!=opponent and p!=m.players[21]:
			p.position=Vector3(20,0,20)
	wing.position=Vector3(0,0,-35.16)
	back.position=Vector3(2,0,-28)
	m.ball.position=Vector3(2,0.12,-28.6)
	check(not m.likely_offside(wing,0),"AI timing tolerance permits marginal runner")
	m.snapshot(back)
	check(m.flagged.has(wing),"strict referee line still flags marginal offside")
	m.queue_free()
	await process_frame
	print("WIDTH_BALANCE ",checks-failed,"/",checks)
	quit(0 if failed==0 else 1)
