extends SceneTree

const Pref=preload("res://scripts/control_preferences.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
const SOFT:=0.50
var m
var runner:CharacterBody3D
var checks:=0
var failures:=0
var original_pref:=PackedByteArray()
var original_exists:=false

func _initialize()->void: run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("CROSS_ASSIST_0200 "+label)

func setup(origin:Vector3,heading:Vector3)->void:
	m.reset_ball(origin)
	m.restart=""
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.on_field=true
	m.clock=12.0
	m.held_time=0.9
	m.finished=false
	for player in m.players:
		player.position=Vector3(31.0 if player.team==0 else -31.0,0.02,45.0 if player.team==0 else -51.0)
		player.velocity=Vector3.ZERO
		player.clear_tackle()
		player.stamina=1.0
	m.user.position=Vector3(origin.x,0.02,origin.z)-heading*0.6
	m.user.facing=heading
	m.user.rig.rotation.y=atan2(-heading.x,-heading.z)
	m.user.kick_leg=1
	m.carrier=m.user
	m.held_by=m.user
	m.controls.clear_input()
	runner=m.players[3]

func base_flight(plan:Dictionary)->Dictionary:
	var origin:Vector3=m.flat(m.ball.position)
	var heading:Vector3=(Vector3(plan.aim)-origin).normalized()
	return m.cross_assist_flight(heading,plan.power,plan.lift,plan.spin,origin.distance_to(Vector3(plan.target)))

func place_runner(heading:Vector3,angle_deg:float,style:String="",velocity:Vector3=Vector3.ZERO)->Dictionary:
	var base:Dictionary=m.cross_plan(m.user,heading*SOFT,0.50,style)
	var flight:=base_flight(base)
	var origin:Vector3=m.flat(m.ball.position)
	var predicted:=origin+(Vector3(flight.point)-origin).rotated(Vector3.UP,deg_to_rad(angle_deg))
	runner.velocity=velocity
	runner.position=predicted-m.flat(velocity)*float(flight.seconds)*0.90+Vector3.UP*0.02
	runner.facing=velocity.normalized() if velocity.length_squared()>0.01 else heading
	return {"goal":predicted,"base":base,"seconds":flight.seconds}

func check_energy(a:Dictionary,b:Dictionary,label:String)->void:
	check(float(a.power)==float(b.power) and float(a.lift)==float(b.lift) and float(a.spin)==float(b.spin),label+" identical speed, loft and spin")

func direction(plan:Dictionary)->Vector3:
	return m.flat(Vector3(plan.aim)-m.ball.position).normalized()

func release()->void:
	for i in 5:
		m.advance_kick_windup()
	await physics_frame

func real_flight_to_mate(move:bool)->void:
	var heading:=Vector3.LEFT
	setup(Vector3(18,0.12,-18),heading)
	var fixture:=place_runner(heading,9.0,"KAVİS",Vector3.FORWARD*2.5 if move else Vector3.ZERO)
	var base:Dictionary=m.cross_plan(m.user,heading*SOFT,0.50,"KAVİS",Pref.ASSIST_OFF)
	var plan:Dictionary=m.cross_plan(m.user,heading*SOFT,0.50,"KAVİS",Pref.ASSIST_NORMAL)
	check(plan.has("cross_assist") and plan.receiver==runner,"moving/static teammate in selected camera corridor has assisted plan")
	check_energy(base,plan,"curved assisted cross")
	Pref.set_assist("cross",Pref.ASSIST_NORMAL)
	m.controls.style="KAVİS"
	m.queue_user_kick("ORTA",heading*SOFT,0.50)
	check(not m.pending_kick.is_empty() and m.pending_kick.has("cross_assist") and m.pending_kick.receiver==runner,"actual input queues same recipient and assistance snapshot")
	var launch:Vector3=m.pending_kick.cross_assist.direction
	var origin:Vector3=m.ball.position
	var before:int=m.match_passes[0]
	var aimed:Vector3=plan.target
	await release()
	check(m.carrier==null and m.match_passes[0]==before+1 and m.intended_receiver==runner and m.aerial_route_active,"one physical assisted cross, not automatic possession")
	check(m.flat(m.ball.linear_velocity).normalized().dot(launch)>0.995 and m.last_pass_intent.override_reason=="cross_assist","actual launch follows captured correction")
	check(m.route_receive_target.distance_to(aimed)<0.20,"real receiver routes to forecast landing")
	var peak:=0.0
	var closest:=INF
	var received:=false
	for i in range(200):
		await physics_frame
		peak=maxf(peak,m.ball.position.y)
		closest=minf(closest,m.flat(m.ball.position-aimed).length())
		if move:
			var target:Vector3=m.route_receive_target if m.aerial_route_active else aimed
			var delta:Vector3=m.flat(target-runner.position)
			runner.drive((delta*1.5).limit_length(0.62),false,DT)
		else:
			# In the Az/Normal assist band a static mate need only make
			# a natural short step, not warp to the flight endpoint.
			var delta:Vector3=m.flat(aimed-runner.position)
			runner.drive((delta*1.4).limit_length(0.45),false,DT)
		m.update_carrier(DT)
		if m.carrier!=null:
			received=m.carrier==runner
			break
		if m.restart!="": break
	print("CROSS_REAL_FLIGHT moving=",move," peak=",peak," endpoint_gap=",closest," received=",received," physical_travel=",m.ball.position.distance_to(origin))
	check(peak>2.0 and closest<1.7,"real curved flight arrives around chosen landing")
	check(received,"normal physical contact, not assigned possession, completes cross")
	check(m.score==[0,0] and m.restart=="","assistance does not award goal or restart")

func rival_intercept()->void:
	var heading:=Vector3.LEFT
	setup(Vector3(18,0.12,-18),heading)
	place_runner(heading,10.0)
	var p:Dictionary=m.cross_plan(m.user,heading*SOFT,0.5,"",Pref.ASSIST_NORMAL)
	check(p.has("cross_assist"),"rival contest uses actually assisted delivery")
	Pref.set_assist("cross",Pref.ASSIST_NORMAL)
	m.queue_user_kick("ORTA",heading*SOFT,0.50)
	var rival=m.players[13]
	rival.position=Vector3(p.target.x,0.02,p.target.z)
	rival.facing=Vector3.RIGHT
	await release()
	check(m.carrier==null,"interception remains open after assisted release")
	var caught:=false
	for i in range(200):
		await physics_frame
		m.update_carrier(DT)
		if m.carrier!=null:
			caught=m.carrier==rival
			break
		if m.restart!="": break
	print("CROSS_RIVAL caught=",caught," ball=",m.ball.position)
	check(caught and m.last_touch==rival.team,"opponent's actual physical contact can intercept assisted cross")

func keeper_intercept()->void:
	var heading:=Vector3.FORWARD
	setup(Vector3(1.5,0.12,-24.0),heading)
	place_runner(heading,8.0)
	var plan:Dictionary=m.cross_plan(m.user,heading*SOFT,0.5,"",Pref.ASSIST_NORMAL)
	check(plan.has("cross_assist"),"keeper contest uses assisted forward delivery")
	Pref.set_assist("cross",Pref.ASSIST_NORMAL)
	m.queue_user_kick("ORTA",heading*SOFT,0.50)
	var keeper=m.team_keeper(1)
	keeper.position=Vector3(plan.target.x,0.02,plan.target.z-0.28)
	keeper.velocity=Vector3.ZERO
	keeper.save_time=0.0
	keeper.dive_time=0.0
	var saves:int=m.saves
	# Consistent successful high contact roll without changing the reach.
	for seed in range(1,10000):
		if m.KeeperBalance.contact_roll(seed,1,m.keeper_contact_index[1]+1)>0.98:
			m.match_rng.seed=seed
			break
	await release()
	var caught:=false
	for i in range(200):
		await physics_frame
		# Live goalkeeper movement and actual swept body/glove contacts.
		m.keeper_step(keeper,1.0,DT)
		if m.saves>saves or m.carrier==keeper:
			caught=true
			break
		m.update_carrier(DT)
		if m.carrier!=null or m.restart!="": break
	print("CROSS_KEEPER caught=",caught," saves=",m.saves-saves," position=",m.ball.position)
	check(caught and m.last_touch==1,"keeper can physically stop assisted cross")

func mode_release(mode:int)->void:
	var heading:=Vector3.LEFT
	setup(Vector3(18,0.12,-18),heading)
	place_runner(heading,10.0)
	var expected:Dictionary=m.cross_plan(m.user,heading*SOFT,0.50,"",mode)
	Pref.set_assist("cross",mode)
	m.queue_user_kick("ORTA",heading*SOFT,0.50)
	check(not m.pending_kick.is_empty() and m.pending_kick.has("cross_assist")==bool(mode!=Pref.ASSIST_OFF),"mode "+str(mode)+" actual queued route")
	check(float(m.pending_kick.strength)==float(expected.power) and float(m.pending_kick.loft)==float(expected.lift) and float(m.pending_kick.curl)==float(expected.spin),"mode "+str(mode)+" exact planned physical impulse")
	var launch:=direction(expected)
	await release()
	check(m.flat(m.ball.linear_velocity).normalized().dot(launch)>0.995 and absf(m.flat(m.ball.linear_velocity).length()-float(expected.power))<0.9 and absf(m.ball.linear_velocity.y-float(expected.lift))<0.5,"mode "+str(mode)+" real matching launch and loft")
	check(m.carrier==null and m.aerial_route_active==bool(mode!=Pref.ASSIST_OFF),"mode "+str(mode)+" no automatic possession")

func run()->void:
	original_exists=FileAccess.file_exists(Pref.FILE)
	if original_exists: original_pref=FileAccess.get_file_as_bytes(Pref.FILE)
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	var heading:=Vector3.LEFT
	setup(Vector3(18,0.12,-18),heading)
	var fixture:=place_runner(heading,10.0)
	var off:Dictionary=m.cross_plan(m.user,heading*SOFT,0.50,"",Pref.ASSIST_OFF)
	var low:Dictionary=m.cross_plan(m.user,heading*SOFT,0.50,"",Pref.ASSIST_LOW)
	var normal:Dictionary=m.cross_plan(m.user,heading*SOFT,0.50,"",Pref.ASSIST_NORMAL)
	check(off==m.cross_plan(m.user,heading*SOFT,0.50,"") and not off.has("cross_assist"),"off path exactly equals legacy four-argument plan")
	check(low.has("cross_assist") and normal.has("cross_assist") and low.receiver==runner and normal.receiver==runner,"both assist levels select a real in-corridor teammate")
	check_energy(off,low,"Az")
	check_energy(off,normal,"Normal")
	var low_angle:=rad_to_deg(direction(off).angle_to(direction(low)))
	var normal_angle:=rad_to_deg(direction(off).angle_to(direction(normal)))
	print("CROSS_ASSIST_ANGLES low=",low_angle," normal=",normal_angle," gaps=",Vector3(off.target).distance_to(fixture.goal),",",Vector3(low.target).distance_to(fixture.goal),",",Vector3(normal.target).distance_to(fixture.goal))
	check(low_angle>0.5 and low_angle<=4.01 and normal_angle>low_angle and normal_angle<=8.01,"Az max4 and Normal max8 degrees distinct")
	check(Vector3(normal.target).distance_to(fixture.goal)<Vector3(low.target).distance_to(fixture.goal) and Vector3(low.target).distance_to(fixture.goal)<Vector3(off.target).distance_to(fixture.goal),"both assists improve actual landing gap")
	check(m.cross_assist_inside(low.target,heading,m.flat(m.ball.position),Pref.ASSIST_LOW) and m.cross_assist_inside(normal.target,heading,m.flat(m.ball.position),Pref.ASSIST_NORMAL),"corrected landing stays in captured camera corridor")
	check(m.cross_plan(m.user,heading,0.50,"",Pref.ASSIST_NORMAL)==m.cross_plan(m.user,heading,0.50,""),"strong deliberate manual heading unchanged")
	check(m.cross_plan(m.user,Vector3.ZERO,0.50,"",Pref.ASSIST_NORMAL)==m.cross_plan(m.user,Vector3.ZERO,0.50,""),"neutral already-auto behavior retained")
	runner.position=Vector3(30,0.02,35)
	check(m.cross_plan(m.user,heading*SOFT,0.50,"",Pref.ASSIST_NORMAL)==m.cross_plan(m.user,heading*SOFT,0.50,""),"empty free-space corridor remains exactly manual")
	place_runner(heading,10.0)
	runner.slide_time=0.25
	check(not m.cross_plan(m.user,heading*SOFT,0.50,"",Pref.ASSIST_NORMAL).has("cross_assist"),"unavailable sliding recipient excluded")
	runner.slide_time=0
	runner.discipline_dismissed=true
	check(not m.cross_plan(m.user,heading*SOFT,0.50,"",Pref.ASSIST_NORMAL).has("cross_assist"),"dismissed teammate excluded")
	runner.discipline_dismissed=false
	setup(Vector3(1.5,0.12,-24.0),Vector3.FORWARD)
	place_runner(Vector3.FORWARD,8.0)
	for defender in m.players:
		if defender.team==1: defender.position.z=-36.0
	check(m.likely_offside(runner,0) and not m.cross_plan(m.user,Vector3.FORWARD*SOFT,0.50,"",Pref.ASSIST_NORMAL).has("cross_assist"),"offside teammate not assisted")
	for style in ["SERT","YÜKSEK","KAVİS"]:
		setup(Vector3(18,0.12,-18),heading)
		place_runner(heading,8.0,style)
		var unassisted:Dictionary=m.cross_plan(m.user,heading*SOFT,0.5,style)
		var assisted:Dictionary=m.cross_plan(m.user,heading*SOFT,0.5,style,Pref.ASSIST_NORMAL)
		check(assisted.has("cross_assist"),style+" retains assistance within its physical flight")
		check_energy(unassisted,assisted,style)
	# Explicit input captured on a side-on camera. During the user's queued
	# action both the camera and the preference can change; neither may
	# silently alter that already committed ORTA.
	setup(Vector3(18,0.12,-18),heading)
	place_runner(heading,9.0)
	m.camera.position=Vector3(18,14,0)+m.ball.position
	m.camera.look_at(m.ball.position)
	m.controls.axis=Vector2.UP*SOFT
	var expected_touch_magnitude:float=m.controls.movement().length()
	var touch:=InputEventScreenTouch.new()
	touch.index=25
	touch.position=m.controls.btns["ORTA"]*m.controls.size
	touch.pressed=true
	m.controls._input(touch)
	touch.pressed=false
	m.controls._input(touch)
	check(m.controls.actions.has("ORTA"),"real touch emits ORTA")
	m.camera.position=Vector3(0,14,18)+m.ball.position
	m.camera.look_at(m.ball.position)
	var captured:Vector3=m.controls.kick_heading(0)
	check(captured.normalized().dot(heading)>0.999 and is_equal_approx(captured.length(),expected_touch_magnitude) and captured.length()>0.12 and captured.length()<0.82,"real side-on camera touch retains world heading and magnitude after camera change")
	Pref.set_assist("cross",Pref.ASSIST_NORMAL)
	m.cooldown=0.1
	m.queue_user_kick("ORTA",captured,0.50)
	m.controls.clear_actions()
	check(m.pending_kick.is_empty() and m.queued_cross_assist==Pref.ASSIST_NORMAL,"buffered input captures assistance before eligibility")
	Pref.set_assist("cross",Pref.ASSIST_OFF)
	m.camera.position=Vector3(18,13,0)+m.ball.position
	m.camera.look_at(m.ball.position)
	m.cooldown=0.0
	m.try_queued_kick(0.0)
	check(m.pending_kick.has("cross_assist") and m.pending_kick.cross_assist.mode==Pref.ASSIST_NORMAL,"buffer uses original assist level and camera heading")
	var captured_launch:Vector3=m.pending_kick.cross_assist.direction
	await release()
	check(m.flat(m.ball.linear_velocity).normalized().dot(captured_launch)>0.995 and m.intended_receiver==runner,"buffered assist releases same world direction and receiver")
	# Target crosses the original corridor during the five-tick windup.
	setup(Vector3(18,0.12,-18),heading)
	place_runner(heading,9.0)
	Pref.set_assist("cross",Pref.ASSIST_NORMAL)
	m.queue_user_kick("ORTA",heading*SOFT,0.50)
	var base_launch:Vector3=m.pending_kick.cross_assist.base_direction
	runner.position=Vector3(30,0.02,30)
	await release()
	check(m.flat(m.ball.linear_velocity).normalized().dot(base_launch)>0.995 and m.intended_receiver==null and m.last_pass_intent.override_reason=="cross_manual_fallback","receiver leaving corridor restores selected manual ray, no new recipient")
	# Cross has three supported assistance modes; full automatic guidance
	# belongs exclusively to shot settings. Verify rejection rather than
	# accidentally reusing the previous valid preference as a fourth mode.
	for mode in [Pref.ASSIST_OFF,Pref.ASSIST_LOW,Pref.ASSIST_NORMAL]: await mode_release(mode)
	var previous_cross:=Pref.get_assist("cross")
	check(Pref.set_assist("cross",Pref.ASSIST_AUTO)==ERR_INVALID_PARAMETER and Pref.get_assist("cross")==previous_cross,"unsupported automatic cross mode leaves preference unchanged")
	setup(Vector3(18,0.12,-18),heading)
	place_runner(heading,10.0)
	var rejected:Dictionary=m.cross_plan(m.user,heading*SOFT,0.50,"",Pref.ASSIST_AUTO)
	check(rejected==m.cross_plan(m.user,heading*SOFT,0.50,"",Pref.ASSIST_OFF),"unsupported cross plan is not silently automatic")
	var retained:Dictionary=m.cross_plan(m.user,heading*SOFT,0.50,"",previous_cross)
	m.queue_user_kick("ORTA",heading*SOFT,0.50)
	check(not m.pending_kick.is_empty() and m.pending_kick.cross_assist.mode==previous_cross,"real release retains the last valid cross selection")
	await release()
	check(m.flat(m.ball.linear_velocity).normalized().dot(direction(retained))>0.995 and m.carrier==null,"invalid setting does not corrupt the next physical cross")
	# Off at queue, then changing the preference while waiting cannot
	# enable assistance retroactively.
	setup(Vector3(18,0.12,-18),heading)
	place_runner(heading,9.0)
	Pref.set_assist("cross",Pref.ASSIST_OFF)
	m.cooldown=0.1
	m.queue_user_kick("ORTA",heading*SOFT,0.50)
	Pref.set_assist("cross",Pref.ASSIST_NORMAL)
	m.cooldown=0.0
	m.try_queued_kick(0.0)
	check(not m.pending_kick.is_empty() and not m.pending_kick.has("cross_assist"),"off queue never re-reads changed preference during windup")
	await release()
	await real_flight_to_mate(false)
	await real_flight_to_mate(true)
	await rival_intercept()
	await keeper_intercept()
	if original_exists:
		var original:=FileAccess.open(Pref.FILE,FileAccess.WRITE)
		original.store_buffer(original_pref)
		original.close()
	else: DirAccess.remove_absolute(Pref.FILE)
	m.queue_free()
	await process_frame
	print("CROSS_ASSIST_0200 ",checks-failures,"/",checks)
	quit(failures)
