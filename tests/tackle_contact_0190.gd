extends SceneTree
const G=preload("res://scripts/ai_challenge_geometry.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
var m
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("TACKLE_CONTACT_0190 "+label)
func setup(offset:Vector3,incoming:Vector3)->CharacterBody3D:
	for p in m.players:
		p.position=Vector3(25.0 if p.team==0 else -25.0,0.02,25.0)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.clear_tackle()
	var user=m.user
	user.position=Vector3(0,0.02,0)
	user.rig.rotation.y=0
	user.facing=Vector3.FORWARD
	var victim=m.players[13]
	victim.position=Vector3(0,0.02,-1.35)
	victim.facing=Vector3.BACK
	m.reset_ball(offset+Vector3.UP*0.12)
	m.restart=""
	m.ball.freeze=false
	m.ball.linear_velocity=incoming
	m.carrier=victim
	m.last_touch=victim.team
	m.held_time=1.0
	m.claim_lock=0.0
	return victim
func run()->void:
	check(G.boot_contact_now(Vector3.FORWARD*0.65,Vector3.FORWARD,1.0,false),"real close frontal boot contact")
	check(not G.boot_contact_now(Vector3(0.72,0,-0.39),Vector3.FORWARD,1.0,false),"wide body-radius false claim rejected")
	check(not G.boot_contact_now(Vector3.BACK*0.3,Vector3.FORWARD,1.0,true),"rear ball not a front boot touch")
	check(not G.standing_response(Vector3.FORWARD*17,Vector3.ZERO,Vector3.FORWARD).secured,"fast departing ball is not magnetically acquired")
	check(G.standing_response(Vector3.FORWARD*3,Vector3.ZERO,Vector3.FORWARD).secured,"manageable actual standing contact can win")
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	var user=m.user
	var victim:=setup(Vector3(0.72,0,-0.39),Vector3.ZERO)
	var before:int=user.anim_bridge.contacts
	check(m.begin_user_tackle(false,Vector3.FORWARD) and m.carrier==victim and user.anim_bridge.contacts==before,"wide manual lunge starts but no phantom boot contact")
	check(m.restart=="","legal whiff is not a foul")
	for incoming in [Vector3.FORWARD*16.0,Vector3.BACK*16.0]:
		victim=setup(Vector3.FORWARD*0.65,incoming)
		var origin:Vector3=m.ball.position
		before=user.anim_bridge.contacts
		var count:int=m.diagnostic_counts.user_challenge_contested[user.team]
		check(m.begin_user_tackle(false,Vector3.FORWARD) and user.anim_bridge.contacts==before+1,"fast manual standing contact is accepted exactly once")
		check(m.carrier==null and m.last_touch==user.team and m.diagnostic_counts.user_challenge_contested[user.team]==count+1,"contested fast ball stays genuinely loose")
		check(m.ball.position==origin,"toe response never teleports ball")
		await physics_frame
		var actual:Vector3=m.ball.linear_velocity
		print("TACKLE_VELOCITY in=",incoming," out=",actual)
		check(actual.length()>0.5 and actual.length()<incoming.length() and actual.z<0.0,"actual rebound sheds energy and separates forward")
	victim=setup(Vector3.FORWARD*0.65,Vector3.ZERO)
	before=user.anim_bridge.contacts
	check(m.begin_user_tackle(false,Vector3.FORWARD) and m.carrier==user and user.anim_bridge.contacts==before+1,"ordinary ball-first standing tackle retains control")
	# AI actual previous-to-current sweep still determines when contact
	# happened. A high relative ball does not magnetically attach.
	victim=setup(Vector3.FORWARD*1.30,Vector3.BACK*14.0)
	var actor=m.players[2]
	actor.position=Vector3(0,0.02,0)
	actor.facing=Vector3.FORWARD
	user.position=Vector3(20,0.02,20)
	victim.position=Vector3(1.9,0.02,-1.4)
	m.last_touch=victim.team
	before=actor.anim_bridge.contacts
	var count:int=m.diagnostic_counts.ai_challenge_contested[actor.team]
	check(m.begin_ai_challenge(actor,victim,false),"AI real standing sweep begins")
	for i in 15:
		await physics_frame
		actor.drive(Vector3.FORWARD*0.58,false,DT)
		if m.advance_ai_challenge(DT): break
	check(actor.anim_bridge.contacts==before+1 and m.diagnostic_counts.ai_challenge_contested[actor.team]==count+1 and m.carrier==null,"fast swept AI boot contact deflects without automatic control")
	m.queue_free()
	await process_frame
	print("TACKLE_CONTACT_0190 ",checks-failures,"/",checks)
	quit(failures)
