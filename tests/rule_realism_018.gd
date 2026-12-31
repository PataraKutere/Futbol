extends SceneTree

const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Football=preload("res://scripts/football.gd")
const Boundary=preload("res://scripts/boundary_balance.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS RULE_REALISM_018 ",label)
	else:
		failures+=1
		push_error("FAIL RULE_REALISM_018 "+label)

func clear_field(m:Node3D)->void:
	m.restart=""
	m.ball.freeze=false
	m.flagged.clear()
	m.controls.clear_input()
	m.controls.clear_actions()
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-20.0+float(i%5)*7.0,0.02,9.0+float(i/5)*3.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()

func corner_fixture(m:Node3D,sx:float,sz:float,touchline_first:bool)->void:
	clear_field(m)
	var initial:=Vector3(sx*(34.06 if touchline_first else 34.00),0.12,sz*(52.50 if touchline_first else 52.56))
	m.reset_ball(initial)
	m.last_touch=1 if sz<0.0 else 0 # defending team
	m.boundary()
	var before_throw:int=m.diagnostic_counts.throw_awarded[1-m.last_touch]
	var before_corner:int=m.diagnostic_counts.corner_awarded[1-m.last_touch]
	var kick:=Vector3(sx,0.0,sz).normalized()
	m.ball.strike(kick,19.0,0.0)
	for f in range(6):
		await physics_frame
		if absf(m.ball.position.x)>34.0+Football.RADIUS and absf(m.ball.position.z)>52.5+Football.RADIUS: break
	var endpoint:Vector3=m.ball.position
	check(absf(endpoint.x)>34.0+Football.RADIUS and absf(endpoint.z)>52.5+Football.RADIUS,"physical ball crosses both planes at "+str(Vector2(sx,sz)))
	m.boundary()
	check(m.restart==("Taç" if touchline_first else "Korner") and m.taker.team==1-m.last_touch,"first whole-ball plane decides "+str(Vector2(sx,sz)))
	check(m.diagnostic_counts.throw_awarded[1-m.last_touch]==before_throw+(1 if touchline_first else 0) and m.diagnostic_counts.corner_awarded[1-m.last_touch]==before_corner+(0 if touchline_first else 1),"exactly one real restart counted")
	if touchline_first: check(absf(m.spot.x)==34.0 and signf(m.spot.x)==sx,"throw still placed on actual side")
	else: check(absf(m.spot.z)>52.0 and signf(m.spot.z)==sz,"corner still placed on actual goal line")

func aerial_fixture(m:Node3D,team:int,chest:bool,exempt:bool=false)->void:
	clear_field(m)
	var forward:float=-1.0 if team==0 else 1.0
	var passer:CharacterBody3D=m.players[1 if team==0 else 12]
	var receiver:CharacterBody3D=m.players[2 if team==0 else 13]
	var defenders:Array=[]
	for p in m.players:
		if p.team!=team: defenders.append(p)
	defenders[0].position=Vector3(0,0.02,forward*49.0)
	defenders[1].position=Vector3(-10,0.02,forward*35.0)
	passer.position=Vector3(21.0,0.02,forward*30.0)
	passer.facing=Vector3(0,0,forward)
	receiver.position=Vector3(21.0,0.02,forward*39.0)
	receiver.facing=Vector3(0,0,-forward)
	m.reset_ball(Vector3(21,0.12,forward*30.65))
	m.restart="Korner" if exempt else ""
	m.cooldown=0.0
	m.carrier=passer
	var before_completed:int=m.match_pass_completed[team]
	var before_calls:int=m.diagnostic_counts.offside_calls[team]
	var before_events:int=m.referee_events.size()
	# The same physical pass follows real ball gravity after the boot impulse.
	var accepted:bool=m.kick(passer,receiver.position,12.0,5.4 if chest else 4.75,0.0,"pass",receiver)
	m.restart=""
	check(accepted and (not m.flagged.has(receiver) if exempt else m.flagged.has(receiver)),"release-time offside snapshot or direct restart exemption")
	check(not m.try_aerial_cushion(),"no whistle or cushion before actual aerial contact")
	var arrived:=false
	var gap_at_contact:=INF
	var height_at_contact:=0.0
	for i in range(100):
		await physics_frame
		m.touch_delay=maxf(0.0,m.touch_delay-DT)
		var actual_gap:float=m.flat(m.ball.position-receiver.position).length()
		var actual_height:float=m.ball.position.y-receiver.position.y
		if m.try_aerial_cushion():
			arrived=true
			gap_at_contact=actual_gap
			height_at_contact=actual_height
			break
	check(arrived and gap_at_contact<=0.53 and height_at_contact>=0.62 and height_at_contact<=1.53,"descending real aerial contact team "+str(team)+" h="+str(height_at_contact))
	if exempt:
		check(m.restart=="" and m.aerial_cushioned and m.diagnostic_counts.offside_calls[team]==before_calls,"direct corner reception is legal")
	else:
		check(m.restart=="Ofsayt" and m.taker.team==1-team and m.carrier==null and m.diagnostic_counts.offside_calls[team]==before_calls+1,"aerial offside whistles before cushion")
		check(m.match_pass_completed[team]==before_completed,"no successful pass credited for offside")
		var source:=""
		for i in range(before_events,m.referee_events.size()):
			var event:Dictionary=m.referee_events[i]
			if event.get("event")=="offside": source=str(event.get("contact_source",""))
		check(source==("chest" if height_at_contact>=1.06 else "thigh"),"exact contact source logged")
		check(source==("chest" if chest else "thigh"),"distinct chest or thigh physical fixture")

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for f in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	for sx in [-1.0,1.0]:
		for sz in [-1.0,1.0]:
			await corner_fixture(m,sx,sz,true)
			await corner_fixture(m,sx,sz,false)
	check(Boundary.first_corner_exit(Vector3.ZERO,Vector3(34.3,0.12,52.8),34.11,52.61,0.8).is_empty(),"no fabricated swept path for teleport")
	check(Boundary.first_corner_exit(Vector3.INF,Vector3(34.3,0.12,52.8),34.11,52.61,0.8).is_empty(),"no fabricated swept path for missing sample")
	await aerial_fixture(m,0,true)
	await aerial_fixture(m,1,false)
	await aerial_fixture(m,0,true,true)
	m.queue_free()
	await process_frame
	print("RULE_REALISM_018 %d/%d"%[checks-failures,checks])
	quit(0 if failures==0 else 1)
