extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const DT:=1.0/60.0
var m
var p
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS TOUCH_020 ",label)
	else:
		failures+=1
		push_error("TOUCH_020 "+label)
func setup(ball_center:Vector3,incoming:Vector3,press:bool=false,ground:bool=true)->void:
	m.cancel_kick_windup()
	m.controls.clear_input()
	m.restart=""
	m.finished=false
	m.on_field=true
	for i in m.players.size():
		var q=m.players[i]
		q.position=Vector3(-29.0+float(i%11)*5.2,0.02,38.0 if i<11 else 47.0)
		q.velocity=Vector3.ZERO
		q.clear_tackle()
	p.position=Vector3.ZERO
	p.facing=Vector3.FORWARD
	p.rig.rotation.y=0.0
	p.stamina=1.0
	p.kick_leg=1
	p.clear_tackle()
	if press: m.players[11].position=Vector3(-0.90,0.02,0.17)
	m.reset_ball(ball_center)
	m.ball.freeze=false
	m.ball.linear_velocity=incoming
	m.intended_receiver=p
	m.release_player=m.players[2] if m.players[2]!=p else m.players[3]
	m.last_pass_side=p.team
	m.pass_awaited=true
	m.ground_pass_active=ground
	m.receive_window=1.0
	m.touch_delay=0.0
	m.cooldown=0.0
	m.claim_lock=0.0
	m.flagged.clear()
	m.last_pass_distance=15.0
func aerial_case(rating:int,height:float,speed:float,pressure:bool,manual:bool)->Vector3:
	setup(Vector3(0,height,-0.35),Vector3(0,-2,speed),pressure,false)
	p.identity["dribble"]=rating
	m.controls.mode=2
	m.camera_step(0.0)
	if manual: m.controls.axis=Vector2.RIGHT
	var incoming:Vector3=m.ball.linear_velocity
	var start:Vector3=m.ball.position
	var contacts:int=p.anim_bridge.contacts
	var completed:int=m.match_pass_completed[p.team]
	check(m.try_aerial_cushion(), "actual descending contact rating %d height %.2f"%[rating,height])
	check(p.anim_bridge.impact_frame==0 and p.anim_bridge.contacts==contacts+1,"one physical contact registered")
	check(m.carrier==null and m.ball.position==start and m.match_pass_completed[p.team]==completed,"aerial absorption does not relocate/award possession")
	check(not m.try_aerial_cushion() and p.anim_bridge.contacts==contacts+1,"aerial contact cannot repeat")
	await physics_frame
	var actual:Vector3=m.ball.linear_velocity
	check(actual.y<0.0 and actual.length()<incoming.length(),"actual rigid-body absorption")
	print("AERIAL_TOUCH rating=",rating," height=",height," incoming=",speed," pressure=",pressure," manual=",manual," actual=",actual)
	return actual

func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	p=m.user
	for height in [0.85,1.30]:
		var low:=await aerial_case(35,height,19.0,true,false)
		var mid:=await aerial_case(60,height,19.0,true,false)
		var high:=await aerial_case(99,height,19.0,true,false)
		check(low.z>mid.z and mid.z>high.z,"trained touch retains progressively less forward momentum")
		var open:=await aerial_case(60,height,19.0,false,false)
		check(mid.z>open.z,"same incoming ball retains extra momentum with actual opponent nearby")
		var slow:=await aerial_case(60,height,7.0,false,false)
		check(open.z/19.0>slow.z/7.0,"faster arrival retains greater fraction of momentum")
		var directed:=await aerial_case(60,height,19.0,false,true)
		check(directed.x>0.25 and directed.z<open.z,"actual camera intent partially redirects incoming momentum")
	# Same incoming magnitude, different legal approach angle. A
	# glancing side-on body contact retains greater momentum.
	var straight:=await aerial_case(60,1.30,19.0,false,false)
	setup(Vector3(0.32,1.30,-0.20),Vector3(-19,-2,0),false,false)
	p.identity["dribble"]=60
	check(m.try_aerial_cushion(),"genuine side-on descending body contact")
	await physics_frame
	check(m.flat(m.ball.linear_velocity).length()>m.flat(straight).length(),"glancing body angle leaves more actual residual than frontal control")
	# Let the engine actually integrate a controlled chest drop into a
	# second grounded contact. Only the swept boot can complete it.
	for rating_speed in [[99,7.0],[35,19.0]]:
		setup(Vector3(0,1.30,-0.35),Vector3(0,-2,rating_speed[1]),false,false)
		p.identity["dribble"]=rating_speed[0]
		var count_before:int=p.anim_bridge.contacts
		var completed_before:int=m.match_pass_completed[p.team]
		var start_drop:Vector3=m.ball.position
		check(m.try_aerial_cushion(),"body impact begins real descent")
		var claimed:=false
		for tick in 36:
			await physics_frame
			var before:Vector3=m.ball.position
			var playable:bool=before.y<0.48 and m.GroundPass.boot_contact(p.position,p.facing,p.velocity,before,m.ball.linear_velocity,DT)
			m.update_carrier(DT)
			if m.carrier==p:
				check(playable and m.ball.position==before and m.touch_settle_owner==p,"second contact requires actual swept receiving boot")
				check(p.anim_bridge.contacts==count_before+2 and m.match_pass_completed[p.team]==completed_before+1,"two visible impulses, one completed pass")
				claimed=true
				break
		check(claimed==(rating_speed[0]==99),"slow trained cushion is recoverable; difficult open touch remains loose")
		check(m.ball.position.distance_to(start_drop)>0.5,"physical trajectory advances without snap")
		if not claimed: check(m.match_pass_completed[p.team]==completed_before and p.anim_bridge.contacts==count_before+1,"unrecovered aerial drop never fabricates possession/completion")
	# Actual aerial miss outside body reach, above height window, and
	# noninterruptible shooting pose. No extra motion/contact/counter.
	for ball_at in [Vector3(0,1.30,-0.90),Vector3(0,1.80,-0.35),Vector3(0,1.30,0.35)]:
		setup(ball_at,Vector3(0,-2,12),false,false)
		var before:Vector3=m.ball.position
		var v:Vector3=m.ball.linear_velocity
		var count:int=p.anim_bridge.contacts
		check(not m.try_aerial_cushion() and m.ball.position==before and m.ball.linear_velocity==v and p.anim_bridge.contacts==count,"unreachable/wrong side aerial pass remains untouched")
	setup(Vector3(0,1.30,-0.35),Vector3(0,-2,12),false,false)
	p.anim_bridge.trigger(p.AnimBridge.Action.SHOOT,0.4,0.8)
	var count:int=p.anim_bridge.contacts
	var old_v:Vector3=m.ball.linear_velocity
	check(not m.try_aerial_cushion() and p.anim_bridge.contacts==count and m.ball.linear_velocity==old_v,"locked kick cannot generate hidden receive impulse")
	p.anim_bridge.update(0.18,0.0,0.0)
	check(p.anim_bridge.interruptible() and m.try_aerial_cushion() and p.anim_bridge.contacts==count+1,"after interruptible window actual reachable body contact accepted")
	# Lost possession/restart cancels ground delayed kick before impact.
	setup(Vector3(0,0.12,-0.42),Vector3(0,0,8),false,true)
	m.update_carrier(DT)
	check(m.carrier==p and m.touch_settle_owner==p,"genuine grounded reception starts settle")
	var prior:int=p.anim_bridge.contacts
	var shots:int=m.match_shots[p.team]
	check(m.schedule_kick(p,Vector3(0,0,-20),20,1,0,"shot"),"real action queued after receive")
	m.carrier=null
	m.advance_kick_windup()
	check(m.pending_kick.is_empty() and p.anim_bridge.contacts==prior and m.match_shots[p.team]==shots,"lost possession cancels physical action before impact")
	p.lost_control()
	check(p.anim_bridge.active==p.AnimBridge.Action.LOCOMOTION,"possession loss clears receive/windup visual")
	print("TOUCH_020 ",checks-failures,"/",checks)
	m.queue_free()
	quit(1 if failures else 0)
