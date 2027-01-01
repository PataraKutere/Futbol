extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
var m
func _initialize()->void: run.call_deferred()
func check(ok:bool,message:String)->void:
	checks+=1
	if ok: print("PASS TIMED_KICK ",message)
	else:
		failures+=1
		push_error("FAIL TIMED_KICK "+message)
func setup()->void:
	m.set_physics_process(false)
	m.cancel_kick_windup()
	for i in range(m.players.size()):
		var p=m.players[i]
		p.position=Vector3(28 if i%2 else -28,0.02,35)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.user.position=Vector3(0,0.02,0.6)
	m.user.rig.rotation.y=0
	m.user.facing=Vector3.FORWARD
	m.players[3].position=Vector3(0,0.02,-12)
	# Two actual defenders goal-side keep the timed-pass fixture legal
	# under default automatic targeting; the contact/assertions stay exact.
	m.players[17].position=Vector3(-25,0.02,-29)
	m.players[21].position=Vector3(25,0.02,-49)
	m.restart=""
	m.finished=false
	m.ball.freeze=false
	m.reset_ball(Vector3(0,0.12,0))
	m.carrier=m.user
	m.cooldown=0
	m.touch_delay=0
	m.claim_lock=0
	m.flagged.clear()
	m.controls.clear_input()
	m.queued_action=""
func live_tick()->void:
	await physics_frame
	await process_frame
func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	setup()
	await physics_frame
	var passes:int=m.match_passes[0]
	var serial:int=m.user.anim_bridge.contacts
	m.queue_user_kick("PAS",Vector3.FORWARD,0.5)
	check(not m.pending_kick.is_empty() and m.carrier==m.user and m.match_passes[0]==passes and m.user.anim_bridge.impact_frame==-1,"press starts preparation with no invented pass or release")
	var release_frame:=0
	m.set_physics_process(true)
	for i in range(1,9):
		await live_tick()
		if m.match_passes[0]>passes:
			release_frame=i
			break
		check(m.carrier==m.user and m.user.anim_bridge.contacts==serial,"pre-contact frame keeps possession and no impact")
	m.set_physics_process(false)
	print("PASS actual release observer frame=",release_frame," authoritative ticks=",m.windup_last_ticks," bridge frame=",m.user.anim_bridge.impact_frame)
	check(release_frame>=3 and release_frame<=5 and m.windup_last_ticks==4 and m.user.anim_bridge.impact_frame==4,"production physics pass releases at fourth contact tick")
	check(m.match_passes[0]==passes+1 and m.user.anim_bridge.contacts==serial+1 and m.carrier==null,"one physical release, one counted pass")
	await physics_frame
	check(m.ball.linear_velocity.length()>5.0 and m.intended_receiver==m.players[3],"actual rolling impulse aimed at selected teammate")
	setup()
	await physics_frame
	var shots:int=m.match_shots[0]
	m.queue_user_kick("ŞUT",Vector3.FORWARD,0.7)
	check(not m.pending_kick.is_empty() and m.match_shots[0]==shots,"shot anticipation no premature shot count")
	m.set_physics_process(true)
	for i in range(8):
		await live_tick()
		if m.match_shots[0]>shots: break
	m.set_physics_process(false)
	check(m.match_shots[0]==shots+1 and m.windup_last_ticks==6 and m.user.anim_bridge.impact_frame==6,"production shot exactly six ticks to one impact")
	setup()
	var cancels:int=m.windup_cancels
	passes=m.match_passes[0]
	m.queue_user_kick("PAS",Vector3.FORWARD,0.5)
	m.carrier=m.players[11]
	m.advance_kick_windup()
	check(m.pending_kick.is_empty() and m.windup_cancels==cancels+1 and m.match_passes[0]==passes,"lost possession cancels without phantom pass")
	setup()
	m.queue_user_kick("PAS",Vector3.FORWARD,0.5)
	m.stop_play("Serbest vuruş",1,Vector3.ZERO)
	check(m.pending_kick.is_empty() and m.match_passes[0]==passes and m.user.anim_bridge.impact_frame==-1,"whistle removes pending release")
	setup()
	m.queue_user_kick("PAS",Vector3.FORWARD,0.5)
	m.ball.position=Vector3(10,0.12,0)
	m.advance_kick_windup()
	check(m.pending_kick.is_empty() and m.match_passes[0]==passes,"invalid reach cancels before physical impulse")
	setup()
	var passer=m.players[3]
	passer.position=Vector3(0,0.02,0.6)
	passer.facing=Vector3.FORWARD
	m.user.position=Vector3(0,0.02,-12)
	m.players[11].position=Vector3(25,0.02,-50)
	m.players[12].position=Vector3(-25,0.02,-46)
	m.carrier=passer
	m.request=1.25
	m.held_time=0.9
	m.through_request=false
	await physics_frame
	var ai_passes:int=m.passes
	m.distribute(passer,-1.0)
	check(not m.pending_kick.is_empty() and m.match_passes[0]==passes and m.passes==ai_passes,"AI distribution real windup before attempt or diagnostic counter")
	m.controls.actions.append("PAS")
	m._physics_process(1.0/60)
	check(m.queued_action=="PAS" and m.queued_time<=0.34 and not m.pending_kick.is_empty() and m.pending_kick.actor==passer,"production user buffer survives teammate windup without stealing contact")
	for i in range(3): m.advance_kick_windup()
	check(m.match_passes[0]==passes+1 and m.passes==ai_passes+1 and m.intended_receiver==m.user and passer.anim_bridge.impact_frame==4,"AI impact owns pass count, receiver and timing")
	m.queue_free()
	await process_frame
	print("TIMED_KICK %d/%d" % [checks-failures,checks])
	quit(1 if failures else 0)
