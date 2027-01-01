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
	if ok: print("PASS SHOT_ASSIST_0200 ",label)
	else:
		failures+=1
		push_error("SHOT_ASSIST_0200 "+label)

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

func run()->void:
	var previous:=Pref.get_assist("shot")
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	setup(0)
	await physics_frame
	for d in [aim(4.12),aim(-3.8),Vector3.RIGHT,Vector3.BACK,Vector3.ZERO]:
		check(m.shot_direction(d,0).is_equal_approx(legacy(d)) and m.shot_direction(d).is_equal_approx(legacy(d)),"disabled historical shot vector "+str(d))
	var before:int=m.match_shots[0]
	var d:=aim(4.12)
	m.queue_user_kick("ŞUT",d,0.55)
	check(not m.pending_kick.is_empty() and not m.pending_kick.has("shot_world_direction") and m.match_shots[0]==before,"off uses legacy windup with no new direction hook")
	var off_vector:Vector3=m.flat(Vector3(m.pending_kick.target)-m.ball.position).normalized()
	var live:=await release_shot()
	check(live.dot(off_vector)>0.999 and m.match_shots[0]==before+1,"disabled real impulse matches scheduled legacy ray")
	setup(1)
	await physics_frame
	var low:Dictionary=m.shot_assist_plan(d,1)
	var normal:Dictionary=m.shot_assist_plan(d,2)
	check(low.reason=="near_post" and normal.reason=="near_post","both opted-in levels recognize actual near-post intent")
	check(low.adjust_degrees>0 and low.adjust_degrees<=2.21 and normal.adjust_degrees>low.adjust_degrees and normal.adjust_degrees<=4.81,"two levels have bounded, genuinely different nudges")
	check(absf(normal.goal_x)<absf(low.goal_x) and normal.direction.dot(d.normalized())>cos(deg_to_rad(4.81)),"nearest same post pocket, no target switching")
	var strong:Dictionary=m.shot_assist_plan(aim(4.12,1.0),2)
	check(strong.reason=="strong_manual" and strong.direction.is_equal_approx(aim(4.12,1.0)),"full stick near post remains deliberate manual direction")
	var wide:Dictionary=m.shot_assist_plan(aim(7.0),2)
	check(wide.direction.is_equal_approx(aim(7.0).normalized()),"deliberately outside goal area unchanged")
	var already:Dictionary=m.shot_assist_plan(aim(-2.5),2)
	check(already.reason=="already_in_goal_area" and already.direction.is_equal_approx(aim(-2.5).normalized()),"already selected opposite corner never redirected to centre")
	var keeper:CharacterBody3D=m.team_keeper(1)
	keeper.position=Vector3(3.2,0.02,-51.0)
	var with_keeper:Dictionary=m.shot_assist_plan(d,2)
	check(with_keeper.direction.is_equal_approx(normal.direction),"keeper position cannot trigger automated search for an open corner")
	keeper.position=Vector3(-3.2,0.02,-51.0)
	check(m.shot_assist_plan(d,2).direction.is_equal_approx(normal.direction),"same intent even if keeper guards the opposite post")
	check(m.shot_assist_plan(Vector3.RIGHT*0.45,2).direction==Vector3.RIGHT and m.shot_assist_plan(Vector3.BACK*0.45,2).direction==Vector3.BACK,"sideways and backward intent is not a goal attempt")
	# Each style keeps its selected power/lift/spin values across assistance
	# levels, including imperfect career contact skill.
	for technique in ["","PLASE","GÜÇ","DIŞ","AŞIRT"]:
		var saved:Dictionary={}
		for level in [1,2]:
			setup(level)
			m.user.identity["shot"]=42
			m.user.stamina=0.65
			await physics_frame
			m.controls.style=technique
			before=m.match_shots[0]
			var score_before:Array=m.score.duplicate()
			var power:=0.63
			m.queue_user_kick("ŞUT",d,power)
			check(not m.pending_kick.is_empty() and m.pending_kick.kind=="shot" and m.pending_kick.style==technique and m.pending_kick.receiver==null and m.match_shots[0]==before,technique+" retains requested shot action/style before contact L"+str(level))
			var plan:Dictionary=m.pending_kick.duplicate()
			if level==1: saved=plan
			else:
				check(is_equal_approx(plan.strength,saved.strength) and is_equal_approx(plan.loft,saved.loft) and is_equal_approx(plan.curl,saved.curl),technique+" direction-only; power/loft/spin unchanged including skill effects")
			live=await release_shot()
			check(m.match_shots[0]==before+1 and m.intended_receiver==null and not m.active_shot.is_empty() and m.score==score_before,technique+" one actual shot, no fabricated goal/pass/reception L"+str(level))
			check(live.dot(Vector3(plan.shot_world_direction))>0.98 and m.ball.linear_velocity.length()>6.0,technique+" actual impulse follows captured direction L"+str(level))
	# Lower skill error remains on both sides; assistant is not perfect aim.
	setup(2)
	await physics_frame
	var blocked_at:Vector3=ORIGIN+d.normalized()*7.0
	blocked_at.y=0.02
	m.players[12].position=blocked_at
	var blocked:Dictionary=m.shot_assist_plan(d,2)
	check(blocked.reason=="blocked_manual" and blocked.direction.is_equal_approx(d.normalized()),"physical defender in manual corridor vetoes assistance; no lane shopping")
	m.queue_user_kick("ŞUT",d,0.52)
	var blocked_plan:Dictionary=m.pending_kick.duplicate()
	live=await release_shot()
	check(live.dot(d.normalized())>0.99 and blocked_plan.kind=="shot","blocked lane actual shot travels requested direction, may naturally hit defender")
	setup(2)
	await physics_frame
	m.queue_user_kick("ŞUT",aim(7.5),0.52)
	live=await release_shot()
	check(live.dot(aim(7.5).normalized())>0.99,"deliberate off-target actual shot unchanged")
	# Snapshot mode during a real buffered action, then change preference.
	setup(2)
	await physics_frame
	m.cooldown=0.15
	m.queue_user_kick("ŞUT",d,0.54)
	check(m.pending_kick.is_empty() and m.queued_action=="ŞUT" and m.queued_shot_assist==2,"temporarily unavailable contact buffers chosen level")
	Pref.set_assist("shot",0)
	m.cooldown=0
	m.try_queued_kick(0.01)
	check(m.pending_kick.has("shot_world_direction") and m.last_shot_assist.reason=="near_post","buffer retains opt-in level after preference changes")
	var accepted:Vector3=m.pending_kick.shot_world_direction
	m.ball.position+=Vector3(0.25,0,0)
	m.user.position+=Vector3(0.25,0,0)
	await physics_frame
	live=await release_shot()
	check(live.dot(accepted)>0.999,"moving contact point cannot rotate buffered shot ray")
	# Production two-finger shot release with side camera. Camera is changed
	# between input and dispatch, as is the order of finger lifts.
	setup(2)
	await physics_frame
	var h=m.controls
	h.size=Vector2(1280,576)
	h.layout()
	m.camera.position=Vector3(18,14,0)
	m.camera.look_at(Vector3.ZERO)
	var raw_world:=aim(4.12,1.0)
	var screen:=Vector2(raw_world.dot(h.camera_pitch_axis(Vector2.RIGHT)),raw_world.dot(h.camera_pitch_axis(Vector2.DOWN)))
	var analog:Vector2=h.analog_center()
	var shot:Vector2=h.btns["ŞUT"]*h.size
	pointer(31,analog,true)
	drag(31,analog+screen*h.analog_travel())
	pointer(32,shot,true)
	pointer(31,analog+screen*h.analog_travel(),false)
	# A camera change between the fingers lifting must also preserve the
	# old actual world sample rather than rotating the stored screen axis.
	m.camera.position=Vector3(0,14,18)
	m.camera.look_at(Vector3.ZERO)
	pointer(32,shot,false)
	check(h.actions==["ŞUT"] and h.kick_heading(0).normalized().dot(raw_world)>0.999,"actual touch releases both fingers without losing camera-plane intent")
	m.camera.position=Vector3(-18,14,0)
	m.camera.look_at(Vector3.ZERO)
	before=m.match_shots[0]
	m._physics_process(1.0/60.0)
	check(m.pending_kick.has("shot_world_direction") and m.pending_kick.shot_world_direction.dot(raw_world)>0.99 and m.match_shots[0]==before,"production action dispatch respects frozen camera heading after camera rotates")
	live=await release_shot()
	check(live.dot(raw_world)>0.99 and m.match_shots[0]==before+1,"actual physical release from buffered camera ray")
	# Revoke the kick before contact: no artificial score or count.
	setup(2)
	await physics_frame
	before=m.match_shots[0]
	m.queue_user_kick("ŞUT",d,0.60)
	m.carrier=m.players[12]
	m.advance_kick_windup()
	check(m.pending_kick.is_empty() and m.match_shots[0]==before,"interception cancels assisted windup without phantom shot")
	setup(3)
	await physics_frame
	for heading in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.ZERO]:
		var guided:Dictionary=m.shot_assist_plan(heading,3)
		check(guided.reason=="goal_guidance" and absf(guided.goal_x)<=2.65 and guided.direction.z<0,"automatic goal guidance "+str(heading))
	m.queue_user_kick("ŞUT",Vector3.RIGHT,0.65)
	live=await release_shot()
	check(live.z< -0.9,"automatic full-stick shot physically travels toward goal")
	# Actual rigid-body travel, not a forecast or a velocity-only assertion.
	# Disable match logic as in setup(), but keep the pitch and physics live.
	for wing in [-12.0,12.0]:
		var wing_origin:=Vector3(wing,0.12,GOAL_Z+16.0)
		setup(3,wing_origin)
		await physics_frame
		var bearing:=Vector3(-wing,0,-16.0).normalized()
		var aim_plan:Dictionary=m.shot_assist_plan(bearing,3)
		check(absf(aim_plan.goal_x)<0.01,"off-axis aim at centre stays centred")
		m.queue_user_kick("ŞUT",bearing,0.85)
		live=await release_shot()
		var before_ball:Vector3=m.ball.position
		var cross_x:=INF
		for tick in 180:
			await physics_frame
			var next_ball:Vector3=m.ball.position
			if before_ball.z>GOAL_Z and next_ball.z<=GOAL_Z:
				cross_x=before_ball.lerp(next_ball,(GOAL_Z-before_ball.z)/(next_ball.z-before_ball.z)).x
				break
			before_ball=next_ball
		check(absf(cross_x)<0.5,"physical diagonal shot crosses within half a metre of centre: "+str(cross_x))
	for distance in [5.0,10.0,20.0,30.0,40.0]:
		var start:=Vector3(0,0.12,GOAL_Z+distance)
		setup(3,start)
		await physics_frame
		var attempts:int=m.match_shots[0]
		var contacts:int=m.user.anim_bridge.contacts
		m.queue_user_kick("ŞUT",Vector3.ZERO,0.85)
		check(not m.pending_kick.is_empty() and m.carrier==m.user,"legal charged shot queued at "+str(distance)+"m")
		live=await release_shot()
		check(live.length()>0.98 and m.match_shots[0]==attempts+1 and m.user.anim_bridge.contacts==contacts+1 and m.carrier==null,"one physical shot and boot contact at "+str(distance)+"m")
		print("SHOT_FLIGHT launch range=",distance," actual=",m.ball.linear_velocity)
		var crossed:=false
		var crossing:=Vector3.INF
		var last:Vector3=m.ball.position
		for tick in range(360):
			await physics_frame
			var now:Vector3=m.ball.position
			if last.z>GOAL_Z and now.z<=GOAL_Z:
				crossing=last.lerp(now,(GOAL_Z-last.z)/(now.z-last.z))
				crossed=true
				break
			last=now
		check(crossed and absf(crossing.x)<3.66 and crossing.y<2.44,"physical goal-mouth crossing from "+str(distance)+"m: "+str(crossing))
	# Deliberately choosing a valid far corner must not be compressed
	# back toward the goalkeeper by automatic guidance.
	var goal_point:=Vector3(2.4,0.0,-52.5)
	var shot_origin:=Vector3(0.0,0.12,-40.8)
	var precise:Dictionary=m.ShotAssist.plan(shot_origin,(goal_point-shot_origin).normalized(),Vector3.FORWARD,-1.0,3,func(_point:Vector3)->bool: return true)
	check(absf(precise.goal_x-2.4)<0.015,"automatic assistance retains a valid far-corner stick ray")
	# Full automation is directional guidance, not maximum power, guaranteed
	# accuracy, immunity to pressure or a replacement for career attributes.
	var launches:Dictionary={}
	for scenario in ["tap","charged","weak_clean","weak_press"]:
		var start:=Vector3(0,0.12,GOAL_Z+40.0)
		setup(3,start)
		var weak:bool=str(scenario).begins_with("weak")
		m.user.identity["shot"]=35 if weak else 60
		m.user.stamina=0.55 if scenario=="weak_press" else 1.0
		if scenario=="weak_press":
			m.players[13].position=m.user.position+Vector3(0.85,0,0.10)
		await physics_frame
		var attempts:int=m.match_shots[0]
		var contacts:int=m.user.anim_bridge.contacts
		m.queue_user_kick("ŞUT",Vector3.ZERO,0.20 if scenario=="tap" else 0.85)
		check(not m.pending_kick.is_empty(),"automatic "+scenario+" valid physical windup")
		var proposed:Vector3=m.pending_kick.shot_world_direction
		live=await release_shot()
		launches[scenario]={"speed":m.flat(m.ball.linear_velocity).length(),"loft":m.ball.linear_velocity.y,"heading":live}
		check(m.match_shots[0]==attempts+1 and m.user.anim_bridge.contacts==contacts+1 and live.dot(proposed)>0.995,"automatic "+scenario+" makes exactly one real aimed shot")
	var tap:Dictionary=launches.tap
	var full:Dictionary=launches.charged
	var weak_clean:Dictionary=launches.weak_clean
	var weak_press:Dictionary=launches.weak_press
	check(full.speed>tap.speed+4.0 and full.loft>tap.loft+2.0,"auto shot preserves actual charge power and loft")
	check(weak_clean.speed<full.speed-3.0 and weak_press.speed<weak_clean.speed-0.30,"auto long-range floor preserves skill progression and real nearby pressure")
	print("AUTO_SHOT_ENERGY ",launches)
	Pref.set_assist("shot",previous)
	m.queue_free()
	await process_frame
	print("SHOT_ASSIST_0200 ",checks-failures,"/",checks)
	quit(failures)
