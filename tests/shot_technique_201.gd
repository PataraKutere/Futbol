extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Pref=preload("res://scripts/control_preferences.gd")
const Tuning=preload("res://scripts/match_tuning.gd")
var m
var checks:=0
var failures:=0
const ORIGIN:=Vector3(0,0.12,-37.5)
const GOAL_Z:=-52.5
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS SHOT_TECHNIQUE_201 ",label)
	else:
		failures+=1
		push_error("SHOT_TECHNIQUE_201 "+label)

func aim(x:float,weight:float=0.45)->Vector3:
	return Vector3(x-ORIGIN.x,0,GOAL_Z-ORIGIN.z).normalized()*weight

func legacy(heading:Vector3)->Vector3:
	var raw:Vector3=m.flat(heading if heading.length()>0.12 else m.user.facing).normalized()
	var goal:Vector3=m.flat(Vector3(0,0,-52.5)-m.ball.position)
	if raw.z>=-0.01 or raw.dot(goal.normalized())<cos(deg_to_rad(Tuning.SHOT_ASSIST_ANGLE_DEG)): return raw
	var x:float=m.ball.position.x+raw.x*goal.z/raw.z
	var assisted:=Vector3(clampf(x,-3.25,3.25)-m.ball.position.x,0,goal.z).normalized()
	return raw.lerp(assisted,Tuning.SHOT_ASSIST_BLEND).normalized()

func setup(level:int,origin:Vector3=ORIGIN)->void:
	Pref.set_assist("shot",level)
	m.set_physics_process(false)
	m.cancel_kick_windup()
	m.reset_ball(origin)
	m.restart=""
	m.finished=false
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.queued_action=""
	m.queued_direction=Vector3.ZERO
	m.redirect_ready=false
	m.on_field=true
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-30 if i%2==0 else 30,0.02,40 if p.team==0 else -10)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.slide_time=0.0
		p.slide_recovery=0.0
	m.user.position=origin+Vector3(0,-0.10,0.58)
	m.user.facing=Vector3.FORWARD
	m.user.identity["shot"]=60
	m.user.stamina=1.0
	m.user.turn_lean=0.0
	m.user.rig.rotation.y=0
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=0.75
	m.flagged.clear()
	m.clock=33.0
	m.controls.clear_input()

func release_shot()->Vector3:
	# Real timed kick function, one ordinary release with actual ball impulse.
	for i in range(6):
		m.advance_kick_windup()
	await physics_frame
	return m.flat(m.ball.linear_velocity).normalized()

func pointer(id:int,at:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=at
	e.pressed=pressed
	m.controls._input(e)

func drag(id:int,at:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=at
	m.controls._input(e)


func flight(style:String,foot:int,distance:float=15.0,rating:int=60,charge:float=0.92)->Dictionary:
	var origin:=Vector3(0,0.12,GOAL_Z+distance)
	setup(0,origin)
	m.user.identity["dominant_foot"]="right" if foot==1 else "left"
	m.user.identity["weak_foot"]=5
	m.user.kick_leg=foot
	m.user.identity["shot"]=rating
	await physics_frame
	var before:int=m.match_shots[0]
	m.queue_user_kick("ŞUT",Vector3.FORWARD,charge,style)
	check(not m.pending_kick.is_empty(),style+" accepted")
	if m.pending_kick.is_empty(): return {}
	var plan:Dictionary=m.pending_kick.duplicate()
	var ticks:int=plan.ticks
	for i in range(ticks-1): m.advance_kick_windup()
	check(m.match_shots[0]==before and m.carrier==m.user,style+" no early impulse")
	m.advance_kick_windup()
	await physics_frame
	var launch:Vector3=m.ball.linear_velocity
	check(m.match_shots[0]==before+1 and m.active_shot.style==(style if style!="" else "NORMAL"),style+" one recorded physical kick")
	var peak:float=m.ball.position.y
	var mid_x:=0.0
	var crossed:=false
	var descending:=0.0
	var endpoint:=Vector3.INF
	var last:Vector3=m.ball.position
	for i in range(200):
		await physics_frame
		var pos:Vector3=m.ball.position
		peak=maxf(peak,pos.y)
		if last.z>origin.z-distance*0.5 and pos.z<=origin.z-distance*0.5: mid_x=pos.x
		if last.z>GOAL_Z and pos.z<=GOAL_Z:
			endpoint=last.lerp(pos,(GOAL_Z-last.z)/(pos.z-last.z))
			descending=m.ball.linear_velocity.y
			crossed=true
			break
		last=pos
		if pos.z>origin.z+2 or absf(pos.x)>33: break
	var info:Dictionary={"launch":launch,"middle":mid_x,"endpoint":endpoint,"peak":peak,"descending":descending,"crossed":crossed,"ticks":ticks,"spin":plan.curl}
	print("SHOT_TRAJECTORY ",style," foot=",foot," dist=",distance," rating=",rating," charge=",charge," ",info)
	return info

func run()->void:
	var previous:=Pref.get_assist("shot")
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	for f in [1,0]:
		var inside:=await flight("PLASE",f)
		var outside:=await flight("DIŞ",f)
		var sign_foot:=1 if f==1 else -1
		check(inside.spin*sign_foot>0 and outside.spin*sign_foot<0,"inside/outside opposite spin on foot "+str(f))
		check(inside.crossed and outside.crossed,"both curved launches physically cross goal")
		check(inside.middle*sign_foot>0.25 and outside.middle*sign_foot< -0.25,"opposing bow directions at midpoint")
		check(absf(inside.endpoint.x)<1.8 and absf(outside.endpoint.x)<1.8,"curves return toward selected ray")
	for distance in [8.0,15.0,24.0]:
		var chip:=await flight("AŞIRT",1,distance)
		check(chip.crossed and chip.peak>2.0 and chip.descending< -2.0 and chip.endpoint.y<2.3,"chip rises then descends at "+str(distance)+"m")
	var normal:=await flight("",1)
	var power:=await flight("POWER",1)
	check(power.ticks==24 and normal.ticks==6,"power shot quadruple preparation time")
	check(m.flat(power.launch).length()>m.flat(normal.launch).length()+2.0 and absf(power.spin)<0.001 and absf(power.middle)<0.25,"power shot faster and straight")
	# The same physical match contact at progressively trained shot ratings.
	var speeds:Array[float]=[]
	for rating in [35,45,60,80,90,99]:
		var shot:=await flight("POWER",1,15.0,rating,0.92)
		var actual:float=m.flat(shot.launch).length()
		speeds.append(actual)
		check(shot.crossed and shot.ticks==24 and absf(shot.spin)<0.001,"rating "+str(rating)+" retains physical power technique")
	for i in range(1,speeds.size()):
		check(speeds[i]>speeds[i-1]+0.10,"career progression raises measured shot pace "+str(i))
	check(speeds[0]>=24.5 and speeds[0]<=26.0,"novice strong but not elite")
	check(speeds[-1]<=31.0 and speeds[-1]>speeds[0]+4.5,"elite faster within existing engine budget")
	var low_charge:=await flight("POWER",1,15.0,45,0.82)
	var high_charge:=await flight("POWER",1,15.0,45,1.0)
	check(m.flat(high_charge.launch).length()>m.flat(low_charge.launch).length()+0.25,"same rating manual power still matters")
	print("POWER_PROGRESSION_SPEEDS ",speeds)
	setup(0)
	await physics_frame
	var h=m.controls
	h.size=Vector2(1280,576)
	h.layout()
	var at:Vector2=h.btns["ŞUT"]*h.size
	pointer(90,at,true)
	h._process(0.76)
	drag(90,at+Vector2(0,-75))
	check(h.live_charge().style=="POWER","long upward swipe selects power shot in HUD")
	pointer(90,at+Vector2(0,-75),false)
	check(h.actions==["ŞUT"] and h.kick_style(0)=="POWER","one immutable power shot touch release")
	var before:int=m.match_shots[0]
	m.queue_user_kick("ŞUT",Vector3.FORWARD,h.kick_power(0,"ŞUT"),h.kick_style(0))
	for i in range(10): m.advance_kick_windup()
	m.carrier=m.players[12]
	m.advance_kick_windup()
	check(m.pending_kick.is_empty() and m.match_shots[0]==before,"opponent can interrupt powerful shot before contact")
	Pref.set_assist("shot",previous)
	m.queue_free()
	await process_frame
	print("SHOT_TECHNIQUE_201 ",checks-failures,"/",checks)
	quit(failures)
