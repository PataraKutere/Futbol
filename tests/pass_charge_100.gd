extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Pref=preload("res://scripts/control_preferences.gd")
var m
var near_runner:CharacterBody3D
var far_runner:CharacterBody3D
var total:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	total+=1
	if ok: print("PASS CHARGE_100 ",label)
	else:
		failed+=1
		push_error("CHARGE_100 "+label)
func setup()->void:
	m.reset_ball(Vector3(0,0.12,0))
	m.restart=""
	m.finished=false
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.on_field=true
	for p in m.players:
		p.position=Vector3(28.0 if p.team==0 else -28.0,0.02,40.0 if p.team==0 else -40.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.stamina=1.0
	m.user.position=Vector3(0,0.02,0.60)
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0
	m.user.identity["pass"]=60
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=0.75
	m.controls.clear_input()
	near_runner=m.players[3]
	far_runner=m.players[4]
	near_runner.position=Vector3(1.35,0.02,-8)
	far_runner.position=Vector3(0,0.02,-27)
	near_runner.facing=Vector3.BACK
	far_runner.facing=Vector3.BACK
func delivery(power:float,expected:CharacterBody3D)->Dictionary:
	var attempts:int=m.match_passes[0]
	var contacts:int=m.user.anim_bridge.contacts
	m.queue_user_kick("PAS",Vector3.FORWARD,power)
	check(not m.pending_kick.is_empty() and m.pending_kick.receiver==expected,"charge %.2f chooses expected actual runner"%power)
	for i in 4: m.advance_kick_windup()
	await physics_frame
	var speed:float=m.flat(m.ball.linear_velocity).length()
	check(m.carrier==null and m.intended_receiver==expected and m.match_passes[0]==attempts+1 and m.user.anim_bridge.contacts==contacts+1,"one boot contact and receiver at charge %.2f"%power)
	check(m.ball.linear_velocity.normalized().dot(Vector3.FORWARD)>cos(deg_to_rad(12.0)),"same manual world ray at charge %.2f"%power)
	var best:=INF
	var completions:int=m.match_pass_completed[0]
	var receiving_contacts:int=expected.anim_bridge.contacts
	var incoming:=0.0
	for i in range(250):
		await physics_frame
		var gap:float=m.flat(m.ball.position-expected.position).length()
		best=minf(best,gap)
		incoming=m.flat(m.ball.linear_velocity).length()
		m.update_carrier(1.0/60.0)
		if is_instance_valid(m.carrier): break
	check(m.carrier==expected and best<0.85 and m.match_pass_completed[0]==completions+1 and expected.anim_bridge.contacts==receiving_contacts+1,"real controlled first touch by selected runner: charge %.2f gap %.3f"%[power,best])
	await physics_frame
	var residual:float=m.flat(m.ball.linear_velocity).length()
	check(residual<incoming and residual>0.1 and m.flat(m.ball.position-expected.position).length()<1.0,"first touch absorbs speed by physical impulse")
	return {"speed":speed,"gap":best,"arrival":incoming,"residual":residual}
func run()->void:
	var old:=Pref.get_assist("pass")
	Pref.set_assist("pass",Pref.ASSIST_OFF)
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for j in 3: await physics_frame
	m.set_physics_process(false)
	setup()
	await physics_frame
	var short:=await delivery(0.08,near_runner)
	setup()
	await physics_frame
	var long:=await delivery(1.0,far_runner)
	check(long.speed>short.speed+2.5,"strong long delivery has physically higher speed")
	print("PASS_CHARGE_SPEED short=",short.speed," long=",long.speed," gaps=",short.gap,",",long.gap," arrivals=",short.arrival,",",long.arrival," residual=",short.residual,",",long.residual)
	setup()
	# Defender on the path between the two teammates: the distant option
	# should no longer outrank a real open short outlet just from power.
	for x in [-0.15,0.15]:
		var rival:CharacterBody3D=m.players[12 if x<0.0 else 13]
		rival.position=Vector3(x,0.02,-17.0)
		rival.facing=Vector3.BACK
	await physics_frame
	var target:CharacterBody3D=m.select_pass_receiver(m.user,false,Vector3.FORWARD,false,false,{"level":0,"power":1.0})
	check(target==near_runner,"even maximum charge does not substitute a blocked long lane for the open short runner")
	check(m.passing_risk(m.user,m.pass_intercept_plan(m.user,far_runner,false,false,1.0).point)>m.passing_risk(m.user,m.pass_intercept_plan(m.user,near_runner,false,false,1.0).point),"actual defender distinguishes lane risk")
	Pref.set_assist("pass",old)
	m.queue_free()
	await process_frame
	print("PASS_CHARGE_100 ",total-failed,"/",total)
	quit(1 if failed else 0)
