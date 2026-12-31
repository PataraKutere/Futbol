extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Preferences=preload("res://scripts/control_preferences.gd")
const Assist=preload("res://scripts/pass_assist_020.gd")
const Ground=preload("res://scripts/ground_pass_profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PASS_ASSIST_020 ",label)
	else:
		failures+=1
		push_error("PASS_ASSIST_020 "+label)

func fixture(heading:Vector3=Vector3.FORWARD)->void:
	m.reset_match_discipline()
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-28.0 if p.team==0 else 27.0,0.02,20.0+float(i%11)*2.0)
		p.velocity=Vector3.ZERO
		p.facing=heading
		p.anim_bridge.clear()
		p.clear_tackle()
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.header_time=0.0
		p.stamina=1.0
		p.identity["pass"]=60
		p.identity["dribble"]=60
		p.identity["speed"]=60
		p.identity["physical"]=60
		p.tackle_cooldown=4.0
	# Legal receiver positions even for forwards in the opponent half.
	m.players[11].position=Vector3(-25,0.02,-45)
	m.players[12].position=Vector3(25,0.02,-45)
	m.user.position=-heading*0.60+Vector3.UP*0.02
	m.user.facing=heading
	m.user.rig.rotation.y=atan2(-heading.x,-heading.z)
	m.controls.clear_input()
	m.restart=""
	m.finished=false
	m.on_field=true
	m.half=false
	m.clock=10.0
	m.reset_ball(Vector3(0,0.12,0))
	m.ball.freeze=false
	m.carrier=m.user
	m.last_touch=m.user.team
	m.held_by=m.user
	m.held_time=0.9
	m.claim_lock=0.0
	m.cooldown=0.0
	m.touch_delay=0.0
	m.flagged.clear()
	m.ai_targets.clear()
	m.ai_previous_carrier=null
	m.redirect_ready=false

func mate_at(i:int,heading:Vector3,d:float,angle:float,velocity:Vector3=Vector3.ZERO)->CharacterBody3D:
	var p:CharacterBody3D=m.players[i]
	p.position=heading.rotated(Vector3.UP,deg_to_rad(angle))*d+Vector3.UP*0.02
	p.velocity=velocity
	p.facing=velocity.normalized() if velocity.length()>0.1 else heading
	return p

func camera_yaw(yaw:float)->void:
	m.camera.position=Vector3(0,13,18).rotated(Vector3.UP,yaw)
	m.camera.look_at(Vector3.ZERO)

func touch(action:String,axis:Vector2)->void:
	var h=m.controls
	h.axis=axis
	var event:=InputEventScreenTouch.new()
	event.index=25
	event.position=h.btns[action]*h.size
	event.pressed=true
	h._input(event)
	event.pressed=false
	h._input(event)

func launch(action:String,aim:Vector3,power:float=0.5)->Dictionary:
	var before:Vector3=m.ball.position
	var attempts:int=m.match_passes[m.user.team]
	m.queue_user_kick(action,aim,power)
	check(not m.pending_kick.is_empty() and m.carrier==m.user and m.match_passes[m.user.team]==attempts,"pass waits for actual boot contact")
	var selected:CharacterBody3D=m.pending_kick.get("receiver")
	var reason:=str(m.pending_kick.get("pass_intent",{}).get("reason",""))
	for tick in 4: m.advance_kick_windup()
	check(m.carrier==null and m.match_passes[m.user.team]==attempts+1 and m.ball.position==before,"one physical release, no position correction")
	await physics_frame
	var velocity:Vector3=m.flat(m.ball.linear_velocity)
	return {"selected":selected,"receiver":m.intended_receiver,"reason":m.last_pass_intent.override_reason,"plan_reason":reason,"intent":m.last_pass_intent.duplicate(true),"velocity":velocity}

func comparison_fixture()->void:
	fixture()
	# Both viable targets occupy the indicated cone. The older scoring
	# favors the short outlet; the optional lane/ray recommendation can
	# choose the much more precisely aligned teammate of similar range.
	mate_at(3,Vector3.FORWARD,8.0,8.0)
	mate_at(4,Vector3.FORWARD,10.6,0.0)

func choice_comparison(level:int,aim:Vector3,power:float=0.5,action:String="PAS")->Dictionary:
	comparison_fixture()
	Preferences.set_assist("pass",level)
	await physics_frame
	var result:=await launch(action,aim,power)
	print("PASS_ASSIST_CHOICE level=",level," aim=",aim," power=",power," action=",action," chosen=",m.players.find(result.receiver)," reason=",result.reason," outgoing=",result.velocity)
	return result

func lone_candidate(level:int,angle:float)->Dictionary:
	fixture()
	Preferences.set_assist("pass",level)
	mate_at(3,Vector3.FORWARD,14.0,angle)
	await physics_frame
	return await launch("PAS",Vector3.FORWARD*0.45)

func physical_camera_case(yaw:float,level:int,action:String)->void:
	var wanted:=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	fixture(wanted)
	Preferences.set_assist("pass",level)
	var candidate:=mate_at(3,wanted,16.0,7.0)
	camera_yaw(yaw)
	await physics_frame
	touch(action,Vector2.UP*0.58)
	var captured:Vector3=m.controls.kick_heading(0)
	check(captured.length()>0.12 and captured.length()<0.78 and captured.normalized().dot(wanted)>0.999,"weak touch world direction captured in active camera")
	# A camera change and an unrelated later touch do not rotate an
	# already buffered action.
	camera_yaw(yaw+PI/2)
	m.controls.axis=Vector2.RIGHT
	check(m.controls.kick_heading(0).is_equal_approx(captured),"camera and joystick change preserve captured world vector")
	var result:=await launch(action,captured,m.controls.pass_power)
	m.controls.clear_actions()
	check(result.receiver==candidate and int(result.intent.get("assist_level",0))==level,"real camera-projected assisted receiver at contact")
	var angle:=Assist.angle_of(Vector3(result.velocity).normalized().dot(wanted))
	check(angle<=Assist.angle_cap(level)+0.05 and Vector3(result.velocity).length()<=23.0,"actual launch stays within captured cone and locked pace")
	print("PASS_ASSIST_CAMERA yaw=",yaw," level=",level," action=",action," angle=",angle)

func buffer_and_windup()->void:
	fixture()
	Preferences.set_assist("pass",1)
	var candidate:=mate_at(3,Vector3.FORWARD,14.0,3.0)
	var alternate:=mate_at(4,Vector3.FORWARD,14.0,40.0)
	camera_yaw(0.0)
	await physics_frame
	touch("PAS",Vector2.UP*0.58)
	var captured:Vector3=m.controls.kick_heading(0)
	# Keep the action queued until the real kick cooldown is released.
	m.cooldown=0.08
	m.queue_user_kick("PAS",captured,0.5)
	check(m.pending_kick.is_empty() and m.queued_action=="PAS" and m.queued_pass_assist==1,"assist mode snapshot held through input buffer")
	Preferences.set_assist("pass",2)
	camera_yaw(PI/2)
	m.controls.axis=Vector2.RIGHT
	m.controls.clear_actions()
	m.cooldown=0.0
	m.try_queued_kick(DT)
	check(m.pending_kick.get("receiver")==candidate and int(m.pending_kick.pass_intent.assist_level)==1,"buffer preserves original weak-input mode and fixed recipient")
	# The old cone (32 degrees) would still accept this moving player.
	# The 12-degree opted-in bound must replan to the original free ray,
	# even if a different teammate enters that ray during the windup.
	candidate.position=Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(18.0))*14+Vector3.UP*0.02
	alternate.position=Vector3.FORWARD*12.0+Vector3.UP*0.02
	for tick in 4: m.advance_kick_windup()
	await physics_frame
	check(m.carrier==null and m.intended_receiver==null and m.last_pass_intent.override_reason=="assist_cone_replan","assisted windup never substitutes a different teammate")
	check(m.flat(m.ball.linear_velocity).normalized().dot(captured.normalized())>0.999 and int(m.last_pass_intent.assist_level)==1,"actual replan follows original camera ray and captured allowance")
	m.reset_ball(Vector3(0,0.12,0))
	check(m.queued_pass_assist==0 and m.queued_action.is_empty() and m.pending_kick.is_empty(),"restart clears stale assist snapshot")

func moving_receive(level:int,action:String)->void:
	fixture()
	Preferences.set_assist("pass",level)
	var candidate:=mate_at(3,Vector3.FORWARD,20.0,0.0,Vector3.RIGHT*2.50)
	candidate.position.x=-3.2
	candidate.facing=Vector3.RIGHT
	await physics_frame
	m.queue_user_kick(action,Vector3.FORWARD*0.45,0.5)
	check(m.pending_kick.get("receiver")==candidate,"actual moving pass lead chooses runner")
	for tick in 4: m.advance_kick_windup()
	check(m.intended_receiver==candidate and int(m.last_pass_intent.get("assist_level",0))==level and m.route_receive_target.is_finite(),"moving receiver retains real lead and assisted angle")
	var got:=false
	for tick in range(180):
		await physics_frame
		var before:Vector3=m.ball.position
		var gap:float=m.flat(before-candidate.position).length()
		m.update_carrier(DT)
		if m.carrier!=null:
			got=m.carrier==candidate
			check(gap<=1.18 and m.ball.position==before,"real swept receiving contact no magnet/teleport")
			print("PASS_ASSIST_MOVING level=",level," action=",action," gap=",gap," got=",got)
			break
		candidate.drive(Vector3.RIGHT*0.50,false,DT)
	check(got,"actual moving receiver reaches rolling assisted pass")

func pressure_choice(level:int)->Dictionary:
	fixture()
	Preferences.set_assist("pass",level)
	m.user.identity.pass=35
	var aligned:=mate_at(3,Vector3.FORWARD,12.0,0.0)
	var safer:=mate_at(4,Vector3.FORWARD,13.0,5.0)
	m.players[13].position=Vector3(0.90,0.02,0.60)
	var defender:CharacterBody3D=m.players[14]
	defender.position=Vector3(1.50,0.02,-3.0)
	defender.velocity=Vector3.LEFT*2.0
	defender.facing=Vector3.LEFT
	await physics_frame
	m.queue_user_kick("PAS",Vector3.FORWARD*0.45,0.5)
	var recipient:CharacterBody3D=m.pending_kick.receiver
	check(recipient in [aligned,safer],"pressure comparison selects actual intended candidate only")
	var plan:Dictionary=m.pass_intercept_plan(m.user,recipient,false,false)
	var risk:float=m.passing_risk(m.user,plan.point,false,false,false,plan.speed)
	for tick in 4: m.advance_kick_windup()
	check(m.intended_receiver==recipient and m.carrier==null,"pressured actual pass retains chosen receiver")
	var got:=false
	var intercepted:=false
	var contact_gap:=INF
	for tick in 150:
		await physics_frame
		defender.drive(Vector3.LEFT*0.4,false,DT)
		var before:Vector3=m.ball.position
		m.update_carrier(DT)
		if m.carrier!=null:
			got=m.carrier==recipient
			intercepted=m.carrier==defender
			contact_gap=m.flat(m.carrier.position-before).length()
			check(m.ball.position==before and contact_gap<=1.18,"pressure comparison resolves actual boot contact")
			break
	check(got or intercepted,"actual passing lane resolves naturally")
	print("PASS_ASSIST_PRESSURE level=",level," chosen=",m.players.find(recipient)," risk=",risk," received=",got," intercepted=",intercepted," contact_gap=",contact_gap)
	return {"recipient":m.players.find(recipient),"risk":risk,"received":got,"intercepted":intercepted,"reason":m.last_pass_intent.override_reason}

func blocked_lane()->void:
	fixture()
	Preferences.set_assist("pass",2)
	var candidate:=mate_at(3,Vector3.FORWARD,20.0,0.0)
	var defender:CharacterBody3D=m.players[13]
	defender.position=Vector3(0,0.02,-10.0)
	await physics_frame
	m.queue_user_kick("PAS",Vector3.FORWARD*0.45,0.5)
	for tick in 4: m.advance_kick_windup()
	check(m.intended_receiver==candidate and m.last_pass_intent.override_reason=="manual_cone" and not m.last_pass_intent.has("assist_level"),"blocked lane does not get fake safe assist or new nearest target")
	var intercepted:=false
	for tick in range(150):
		await physics_frame
		var before:Vector3=m.ball.position
		m.update_carrier(DT)
		if m.carrier!=null:
			intercepted=m.carrier==defender
			check(m.ball.position==before and m.flat(defender.position-before).length()<=1.18,"real defender interception retains rigid body and contact gap")
			break
	check(intercepted,"assistance does not make a blocked pass immune to interception")

func run()->void:
	Career.session={}
	Profile.current={}
	Preferences.set_assist("pass",0)
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for tick in 3: await physics_frame
	m.set_physics_process(false)
	check(Assist.angle_cap(1)==12.0 and Assist.angle_cap(2)==22.0 and Assist.min_alignment(2)>m.MANUAL_PASS_CONE,"assisted bounds nested inside existing manual cone")
	check(not Assist.active(2,Vector3.ZERO,0.5,false,false,false) and not Assist.active(2,Vector3.FORWARD,0.5,false,false,false) and not Assist.active(2,Vector3.FORWARD*0.45,0.8,false,false,false) and not Assist.active(2,Vector3.FORWARD*0.45,0.5,false,false,true),"neutral, full axis, high power and held passes retain original input")
	var off:=await choice_comparison(0,Vector3.FORWARD*0.45)
	var low:=await choice_comparison(1,Vector3.FORWARD*0.45)
	var normal:=await choice_comparison(2,Vector3.FORWARD*0.45)
	check(off.reason=="manual_cone" and not off.intent.has("assist_level"),"off uses the legacy selector and log exactly")
	check(low.reason=="assist_low" and normal.reason=="assist_normal","both opt-in levels actually select viable lead")
	check(off.receiver!=low.receiver and low.receiver==normal.receiver,"assistant improves alignment among same-range safe recipients, not nearest override")
	check(Assist.angle_of(Vector3(low.velocity).normalized().dot(Vector3.FORWARD))<Assist.angle_of(Vector3(off.velocity).normalized().dot(Vector3.FORWARD)),"physical outgoing vector is more aligned with original weak ray")
	for setting in [1,2]:
		var strong_off:=await choice_comparison(0,Vector3.FORWARD)
		var strong_on:=await choice_comparison(setting,Vector3.FORWARD)
		check(strong_on.receiver==strong_off.receiver and strong_on.reason==strong_off.reason and Vector3(strong_on.velocity).distance_to(strong_off.velocity)<0.001,"strong joystick exactly preserves old receiver and impulse")
		var power_off:=await choice_comparison(0,Vector3.FORWARD*0.45,0.9)
		var power_on:=await choice_comparison(setting,Vector3.FORWARD*0.45,0.9)
		check(power_on.receiver==power_off.receiver and power_on.reason==power_off.reason and Vector3(power_on.velocity).distance_to(power_off.velocity)<0.001,"strong charge preserves previous target and pace")
		var held_off:=await choice_comparison(0,Vector3.FORWARD*0.45,0.6,"SERT PAS")
		var held_on:=await choice_comparison(setting,Vector3.FORWARD*0.45,0.6,"SERT PAS")
		check(held_on.receiver==held_off.receiver and held_on.reason==held_off.reason and Vector3(held_on.velocity).distance_to(held_off.velocity)<0.001,"held pass exact original firm speed and recipient")
	var low_lone:=await lone_candidate(1,17.0)
	var normal_lone:=await lone_candidate(2,17.0)
	check(low_lone.reason=="manual_cone" and normal_lone.reason=="assist_normal" and int(normal_lone.intent.assist_cap_deg)==22,"normal has wider opt-in allowance without replacing legacy or widening manual cone")
	for setting in [0,1,2]:
		fixture()
		Preferences.set_assist("pass",setting)
		mate_at(3,Vector3.FORWARD,10.0,43.0)
		await physics_frame
		var free:=await launch("ARA PAS",Vector3.FORWARD*0.45)
		check(free.receiver==null and Vector3(free.velocity).normalized().dot(Vector3.FORWARD)>0.999 and not free.intent.has("assist_level"),"no on-cone candidate: deliberate free-space ray never changed")
	for yaw in [0.0,PI/2.0,PI,0.42]:
		await physical_camera_case(yaw,1,"PAS")
		await physical_camera_case(yaw,2,"ARA PAS")
	await buffer_and_windup()
	await moving_receive(1,"PAS")
	await moving_receive(2,"ARA PAS")
	var pressure_off:=await pressure_choice(0)
	var pressure_on:=await pressure_choice(2)
	check(pressure_off.recipient==3 and pressure_on.recipient==4 and pressure_on.reason=="assist_normal" and float(pressure_on.risk)+0.12<float(pressure_off.risk),"optional pressure assist chooses materially safer real actor flight within same ray and range")
	await blocked_lane()
	Preferences.set_assist("pass",0)
	m.queue_free()
	await process_frame
	print("PASS_ASSIST_020 ",checks-failures,"/",checks)
	quit(failures)
