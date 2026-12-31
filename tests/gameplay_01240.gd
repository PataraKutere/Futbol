extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Keeper=preload("res://scripts/keeper_balance.gd")
var m
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("GAMEPLAY_01240 "+label)

func _initialize()->void:
	run.call_deferred()

func setup()->void:
	m.restart=""
	m.ball.freeze=false
	m.controls.clear_input()
	m.reset_ball(Vector3(0,0.12,0))
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.flagged.clear()
	m.on_field=true
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-31.0+float(i%11)*5.8,0.02,42.0 if i<11 else 49.0)
		p.velocity=Vector3.ZERO
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.stamina=1.0
		p.save_time=0.0
		p.dive_time=0.0
		p.keeper_hands=false
		p.identity["pass"]=60
		p.identity["dribble"]=60
		p.identity["speed"]=60
		p.identity["physical"]=60
	m.user.position=Vector3(0,0.02,0.60)
	m.user.facing=Vector3.FORWARD
	m.carrier=m.user

func pass_case(d:float,moving:bool,action:String)->void:
	setup()
	var receiver:CharacterBody3D=m.players[3]
	# The pass matrix measures legal, uncontested physical reception.
	# Keep two wide defenders goal-side rather than flag every runner offside.
	m.players[11].position=Vector3(28,0.02,-45)
	m.players[21].position=Vector3(-28,0.02,-49)
	receiver.position=Vector3(0,0.02,-d)
	receiver.facing=Vector3.FORWARD
	if moving: receiver.velocity=Vector3(3.0,0,0)
	await physics_frame
	m.queue_user_kick(action,Vector3.FORWARD,0.5)
	for i in range(4): m.advance_kick_windup()
	check(m.carrier==null and m.intended_receiver==receiver and m.ground_pass_active,"release "+str([d,moving,action]))
	var got:=false
	var launch:=0.0
	for tick in range(1,240):
		await physics_frame
		if tick==1: launch=m.flat(m.ball.linear_velocity).length()
		var before:Vector3=m.ball.position
		var gap:float=m.flat(before-receiver.position).length()
		m.update_carrier(1.0/60.0)
		if m.carrier!=null:
			got=m.carrier==receiver
			check(m.ball.position.is_equal_approx(before) and gap<=1.18,"physical first touch "+str([d,moving,action]))
			print("PASS_MATRIX ",JSON.stringify({"distance":d,"moving":moving,"action":action,"received":got,"launch":launch,"time":tick/60.0,"gap":gap}))
			break
		if moving or action=="ARA PAS":
			var target:Vector3=m.receive_target(receiver)
			var offset:Vector3=m.flat(target-receiver.position)
			receiver.drive(offset.limit_length(),false,1.0/60.0)
	check(got,"physical reception "+str([d,moving,action]))
	check(launch>=6.0 and launch<=23.05,"bounded pass velocity")

func kickoff_case(axis:Vector2,power:float)->void:
	m.stop_play("Santra",0,Vector3.ZERO)
	m.taker=m.user
	m.arrange_restart("Santra",0)
	var before:int=m.match_passes[0]
	m.resume_play(9.0)
	check(m.restart=="Santra" and m.ball.freeze and m.match_passes[0]==before,"user no automatic restart")
	m.controls.axis=axis
	m.controls.pass_power=power
	m.controls.actions.append("PAS")
	var plan:Dictionary=m.kickoff_plan(true)
	m.resume_play(0.016)
	await physics_frame
	check(m.restart=="" and not m.ball.freeze and m.match_passes[0]==before+1,"one commanded restart")
	var direction:=Vector3(axis.x,0,axis.y).normalized()
	check(m.flat(m.ball.linear_velocity).normalized().dot(direction)>0.98,"kickoff direction "+str(axis))
	check(m.flat(m.ball.linear_velocity).length()>5.0,"kickoff real impulse")
	print("KICKOFF ",JSON.stringify({"axis":str(axis),"power":power,"range":m.flat(plan.aim).length(),"launch":m.flat(m.ball.linear_velocity).length()}))

func cross_case(flank:float,heading:Vector3,power:float,style:String)->void:
	setup()
	m.user.position=Vector3(flank*25,0.02,-35)
	m.ball.position=m.user.position+Vector3(0,0.10,-0.6)
	m.user.facing=Vector3.FORWARD
	await physics_frame
	var plan:Dictionary=m.cross_plan(m.user,heading,power,style)
	var start:Vector3=m.ball.position
	m.controls.style=style
	m.queue_user_kick("ORTA",heading,power)
	for i in range(5): m.advance_kick_windup()
	await physics_frame
	check(m.carrier==null and (m.ball.linear_velocity.y>1.1 if style!="SERT" else m.ball.linear_velocity.y<0.8),"real technique release "+style)
	check(m.flat(m.ball.linear_velocity).normalized().dot(heading)>0.80,"cross preserves directional sector")
	var peak:float=m.ball.position.y
	var end:Vector3=m.ball.position
	for tick in range(1,210):
		await physics_frame
		peak=maxf(peak,m.ball.position.y)
		end=m.ball.position
		if style!="SERT" and end.y<0.17 and tick>6 and m.ball.linear_velocity.y<=0.3: break
		if style=="SERT" and m.flat(end-start).length()>=start.distance_to(Vector3(plan.target)): break
		if absf(end.x)>34.2 or absf(end.z)>52.7: break
	var traveled:Vector3=m.flat(end-start)
	check(traveled.dot(heading)>3.0,"cross follows commanded direction")
	check(peak>0.35 if style!="SERT" else peak<0.45,"cross has technique-specific flight")
	print("CROSS ",JSON.stringify({"flank":flank,"style":style,"power":power,"range":traveled.length(),"peak":peak,"endpoint":str(end),"target":str(plan.target)}))

func keeper_case(i:int)->void:
	setup()
	m.carrier=null
	var goalie:CharacterBody3D=m.players[21]
	var offsets:=[0.0,0.23,0.62,1.0,-0.65]
	var heights:=[0.18,0.72,1.16,1.52]
	var x:float=offsets[i%5]
	var height:float=heights[i/5]
	goalie.position=Vector3(0,0.02,-50.5)
	var start:=Vector3(x,height,-50.20)
	var velocity:=Vector3(0.0,0.0,-(10.0+float(i%5)*3.0))
	m.reset_ball(start)
	m.ball.freeze=false
	m.ball.linear_velocity=velocity
	m.last_touch=0
	var response:=Keeper.save_response(start,velocity,Vector3(x,height,-52.5),1.0,goalie.position,Vector3.ZERO,absf(x)*0.65,absf(x)<0.85)
	check(Vector3(response.velocity).length()<velocity.length(),"keeper loses energy")
	var saves:int=m.saves
	m.keeper_step(goalie,1.0,1.0/60.0)
	check(m.ball.position.is_equal_approx(start),"keeper contact never relocates")
	check(m.saves==saves+1,"actual controlled keeper contact "+str(i))
	if m.saves>saves:
		await physics_frame
		check(m.ball.linear_velocity.length()<velocity.length(),"actual keeper save impulse loses energy")
	print("KEEPER_MATRIX ",JSON.stringify({"i":i,"height":height,"x":x,"response":response.kind,"saved":m.saves>saves,"speed":m.ball.linear_velocity.length()}))

func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	for d in [5.0,10.0,15.0,20.0,30.0]:
		for moving in [false,true]:
			for action in ["PAS","SERT PAS","ARA PAS"]:
				await pass_case(d,moving,action)
	for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		for power in [0.20,1.0]:
			await kickoff_case(dir,power)
	m.stop_play("Santra",0,Vector3.ZERO)
	m.taker=m.players[3]
	m.arrange_restart("Santra",0)
	m.controls.actions.append("İSTE")
	m.resume_play(2.0)
	check(m.restart=="" and m.intended_receiver==m.user,"teammate kickoff request selects user")
	for side in [-1.0,1.0]:
		for style in ["SERT","YÜKSEK","KAVİS"]:
			await cross_case(side,Vector3(-side,0,-0.24).normalized(),0.78,style)
		await cross_case(side,Vector3(-side,0,0.62).normalized(),0.35,"")
	for i in range(20):
		await keeper_case(i)
	setup()
	var h=m.controls
	m.carrier=null
	m.user.position=Vector3(0,0.02,0)
	m.ball.position=Vector3(0,0.12,-5)
	m.ball.linear_velocity=Vector3(0,0,-3)
	check(h.chase_available() and h.action_at(h.chase_button.get_center())=="TOPA KOŞ" and not h.circle_button_enabled("ORTA"),"loose attack has separate chase button and no duplicate ORTA chase")
	h.touch(42,h.chase_button.get_center(),true)
	check(h.chasing_ball() and h.actions.is_empty(),"held chase never queues a kick")
	check(m.chase_direction(Vector3.ZERO).z< -0.9,"chase predicts interception")
	check(m.chase_direction(Vector3.RIGHT)==Vector3.RIGHT,"manual input wins")
	h.touch(42,h.chase_button.get_center(),false)
	check(not h.chasing_ball() and h.actions.is_empty(),"release cancels chase without cross")
	m.carrier=m.user
	check(h.action_for("ORTA")=="ORTA","owner restores cross")
	m.carrier=m.players[3]
	check(h.action_for("ORTA")=="ORTA İSTE","team owner shows distinct cross request")
	# A real held input brings the user into normal boot contact: no fake claim.
	setup()
	m.carrier=null
	m.user.position=Vector3(0,0.02,0)
	m.ball.position=Vector3(0,0.12,-5)
	m.ball.linear_velocity=Vector3.ZERO
	h.touch(43,h.chase_button.get_center(),true)
	var initial:Vector3=m.user.position
	var acquired:=false
	for i in range(120):
		await physics_frame
		m.user.drive(m.chase_direction(Vector3.ZERO),h.chasing_ball(),1.0/60.0)
		var prior:Vector3=m.ball.position
		var gap:float=m.flat(prior-m.user.position).length()
		m.update_carrier(1.0/60.0)
		if m.carrier==m.user:
			acquired=true
			check(gap<=1.15 and m.ball.position.is_equal_approx(prior),"held chase reaches actual contact without moving ball")
			break
	check(acquired and m.user.position.distance_to(initial)>3.0,"actual player reaches loose ball")
	h.touch(43,h.chase_button.get_center(),false)
	check(h.actions.is_empty() and not h.chasing_ball(),"ownership transition cannot release unwanted cross")
	check(m.player_marker.pixel_size>=0.000245 and m.player_marker.pixel_size<=0.000263,"head star reduced 25-30 percent")
	m.queue_free()
	await process_frame
	print("GAMEPLAY_01240 ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
