extends SceneTree
const Contact=preload("res://scripts/boundary_balance.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS BOUNDARY ",label)
	else:
		failures+=1
		push_error("FAIL BOUNDARY "+label)
func _initialize()->void:
	run.call_deferred()
func arrange(m:Node3D)->void:
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-22 if i%2==0 else 22,0.02,32)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.cooldown=0.0
	m.touch_delay=0.0
func run()->void:
	var contact:=Contact.contact_normal(Vector3(0.35,0,0.75),Vector3(0.35,0,0.35),Contact.BLOCK_RADIUS)
	check(contact.length_squared()>0.8 and Contact.glancing(contact,Vector3(0,0,-15)),"real swept glancing contact requires crossing boot radius")
	check(Contact.contact_normal(Vector3(1.4,0,0.7),Vector3(1.4,0,-0.7),Contact.BLOCK_RADIUS)==Vector3.ZERO,"near-miss cannot deflect")
	var reflected:=Contact.reflected_velocity(Vector3(0,0,-15),Vector3.ZERO,contact)
	check(reflected.x>0 and reflected.z<0 and reflected.length()<15,"normal-based reflection retains tangential momentum and loses energy")
	check(not Contact.glancing(Vector3.BACK,Vector3.FORWARD*15.0),"aligned central ball remains controllable")
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	arrange(m)
	var passer=m.players[1] if m.players[1]!=m.user else m.players[2]
	var defender=m.players[11]
	var wide=m.players[3] if m.players[3]!=passer else m.players[4]
	passer.position=Vector3(2,0.02,0)
	passer.facing=Vector3.FORWARD
	wide.position=Vector3(24,0.02,-7)
	defender.position=Vector3(0.2,0.02,1.2)
	m.players[21].position=Vector3(0,0.02,-50.5)
	m.players[20].position=Vector3(-20,0.02,-36.0)
	m.reset_ball(Vector3(2,0.12,-0.6))
	m.carrier=passer
	m.cooldown=0
	m.held_time=1.35
	var outlet_accepted:bool=m.try_wide_outlet(passer,-1.0)
	for frame in range(4): m.advance_kick_windup()
	check(outlet_accepted and m.intended_receiver==wide,"real safe central pressure selects wide outlet")
	check(m.diagnostic_counts.wide_outlets[0]==1 and m.restart=="","outlet launches physical pass, not preassigned restart")
	for i in range(25): await physics_frame
	check(m.ball.position.x>4.0 and m.ball.position.x<24.0,"outlet really travels toward flank")
	arrange(m)
	var near_back=m.players[9]
	var far_back=m.players[6]
	passer.position=Vector3(5,0.02,15)
	near_back.position=Vector3(25,0.02,25)
	far_back.position=Vector3(-25,0.02,26)
	m.reset_ball(Vector3(5,0.12,14.4))
	m.carrier=passer
	m.cooldown=1.0
	m.team_step(1.0/60.0)
	var near_target:Vector3=m.ai_targets[9]
	var far_target:Vector3=m.ai_targets[6]
	check(near_target.x>27.0 and near_target.z>16.0 and near_target.z<22.0 and far_target.z>24.0,"near fullback offers lateral safety outlet while far defender retains depth")
	arrange(m)
	var back=m.players[9]
	back.position=Vector3(26,0.02,17)
	wide.position=Vector3(18,0.02,12)
	defender.position=Vector3(27.8,0.02,17)
	m.reset_ball(Vector3(26,0.12,16.4))
	m.carrier=back
	m.cooldown=0
	m.held_time=1.1
	check(not m.try_touchline_clearance(back,-1.0),"safe short exit avoids gifting a throw when pressure is manageable")
	# Genuine glancing defender contact while a low pass travels down the line.
	arrange(m)
	defender.position=Vector3(32.2,0.02,-3.0)
	m.reset_ball(Vector3(32.55,0.12,-1.7))
	m.restart=""
	m.ball.freeze=false
	m.release_player=passer
	m.last_touch=0
	m.touch_delay=0.26
	m.ball.strike(Vector3.FORWARD,15.0,0.0)
	for i in range(80):
		await physics_frame
		m.update_carrier(1.0/60.0)
		m.boundary()
		if m.restart!="": break
	check(m.diagnostic_counts.boundary_blocks[1]==1,"live defender can block a just-kicked pass at actual swept path")
	check(m.restart=="Taç" and m.diagnostic_counts.throw_awarded[0]==1,"physical deflection actually crosses touchline and throw is awarded correctly")
	# Near the byline a genuine lateral cross catches the defending boot.
	arrange(m)
	defender.position=Vector3(14.0,0.02,-51.15)
	m.reset_ball(Vector3(15.5,0.12,-51.50))
	m.restart=""
	m.ball.freeze=false
	m.last_touch=0
	m.release_player=passer
	m.ball.strike(Vector3.LEFT,16.0,0.0)
	for i in range(80):
		await physics_frame
		m.update_carrier(1.0/60.0)
		m.boundary()
		if m.restart!="": break
	check(m.diagnostic_counts.boundary_blocks[1]==2,"byline block requires actual second physical contact")
	check(m.restart=="Korner" and m.diagnostic_counts.corner_awarded[0]==1,"deflected cross physically passes goal line outside posts, correct corner")
	check(m.score==[0,0],"no false goal or fabricated event")
	m.queue_free()
	await process_frame
	print("BOUNDARY_BALANCE ",checks-failures,"/",checks)
	quit(1 if failures else 0)
