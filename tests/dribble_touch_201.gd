extends SceneTree
## Exercises actual viewport touch, ordinary career match and rigid-body update.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
const DT:=1.0/60.0
var m
var h
var checks:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("DRIBBLE_TOUCH_201 "+label)
func touch(id:int,pos:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=pressed
	root.push_input(e,true)
func drag(id:int,pos:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=pos
	root.push_input(e,true)
func configure(pressure:bool=false,pace:float=0.0)->void:
	m.reset_match_discipline()
	for p in m.players:
		p.position=Vector3(25 if p.team==0 else -25,0.02,30 if p.team==0 else -30)
		p.velocity=Vector3.ZERO
		p.stamina=1
		p.clear_tackle()
		p.anim_bridge.clear()
		p.tackle_cooldown=0
		p.header_time=0
	m.user.position=Vector3(0,0.02,0)
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0
	m.user.velocity=Vector3.FORWARD*pace
	m.user.identity["dribble"]=70
	m.user.stamina=0.85
	m.reset_ball(Vector3(0,0.12,-0.52))
	m.restart=""
	m.carrier=m.user
	m.last_touch=m.user.team
	m.ball.freeze=false
	m.ball.linear_velocity=Vector3.FORWARD*pace
	m.on_field=true
	m.finished=false
	m.clock=10
	m.half=false
	m.period_attack_side=-1
	m.held_by=m.user
	m.held_time=0
	m.claim_lock=0
	m.cooldown=0
	m.touch_delay=0
	m.skill_move_cooldown=0
	m.feint_cooldown=0
	m.feint_time=0
	m.previous_manual=Vector3.ZERO
	m.skill_move_last.clear()
	m.queued_action=""
	h.clear_input()
	h.sync_input_mode()
	h.layout()
	if pressure:
		var rival=m.players[13]
		rival.position=Vector3(-0.8,0.02,-1.35)
		rival.velocity=Vector3.ZERO
func tick()->void:
	await physics_frame
	m._physics_process(DT)
func tap_skill()->void:
	var b:Vector2=h.skill_button.get_center()
	touch(44,b,true)
	touch(44,b,false)
func run_case(press:bool,pressure:bool)->Dictionary:
	configure(pressure)
	await physics_frame
	var start:Vector3=m.user.position
	var ball_start:Vector3=m.ball.position
	var rival_start:Vector3=m.players[13].position
	var contacts:int=m.user.anim_bridge.contacts
	var passes:int=m.match_passes[m.user.team]
	var shots:int=m.match_shots[m.user.team]
	if press:
		check(h.action_at(h.skill_button.get_center())=="ÇALIM","real hitbox resolves skill")
		tap_skill()
		check(h.actions==["ÇALIM"],"touch press and release enqueue exactly once")
	var max_ball_escape:=0.0
	var max_actor_escape:=0.0
	for i in range(31):
		await tick()
		max_ball_escape=maxf(max_ball_escape,m.ball.position.x-ball_start.x)
		max_actor_escape=maxf(max_actor_escape,m.user.position.x-start.x)
	var result:Dictionary={"ball_x":max_ball_escape,"actor_x":max_actor_escape,"contacts":m.user.anim_bridge.contacts-contacts,"result":m.skill_move_last.get("result","none"),"possession":m.carrier==m.user,"rival_movement":m.players[13].position.distance_to(rival_start)}
	print("DRIBBLE_TOUCH_CASE ",press," pressure=",pressure," ",result)
	check(m.match_passes[m.user.team]==passes and m.match_shots[m.user.team]==shots,"skill does not manufacture actions")
	return result
func run()->void:
	Profile.current=Profile.defaults()
	Career.current=Career.fresh()
	var club:Dictionary=Career.academy_clubs()[0]
	Career.current.club=club.id
	Career.session={"kind":"academy","club":club.id,"serial":1}
	root.size=Vector2i(1280,576)
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	h=m.controls
	h.size=Vector2(1280,576)
	h.layout()
	check(m.career_match,"ordinary career match entry point")
	var baseline:=await run_case(false,false)
	var neutral:=await run_case(true,false)
	check(neutral.result=="controlled" and neutral.contacts==1,"neutral real touch has one physical impact")
	check(neutral.ball_x>baseline.ball_x+0.40 and neutral.actor_x>baseline.actor_x+0.25,"neutral cut moves athlete and ball laterally, unlike idle")
	check(neutral.possession,"open-space cut stays controllable")
	var pressured:=await run_case(true,true)
	check(pressured.result in ["controlled","contested"],"neutral pressured move reaches physical contact")
	check(pressured.rival_movement>0.02,"real rival keeps moving during skill")
	configure()
	await physics_frame
	var analog:Vector2=h.analog_center()
	var axis:Vector2=Vector2(Vector3.LEFT.dot(h.camera_pitch_axis(Vector2.RIGHT)),Vector3.LEFT.dot(h.camera_pitch_axis(Vector2.DOWN)))
	touch(45,analog,true)
	drag(45,analog+axis*70)
	tap_skill()
	check(h.kick_heading(0).dot(Vector3.LEFT)>0.75,"held analog and real touch preserve camera-relative direction")
	var origin:Vector3=m.ball.position
	for i in range(18): await tick()
	check(m.skill_move_last.get("result")=="controlled" and m.ball.position.x<origin.x-0.30,"held-stick lateral cut physically moves ball")
	touch(45,analog,false)
	configure()
	await physics_frame
	tap_skill()
	for i in range(7): await tick()
	check(not m.skill_exit.is_empty(),"contact begins bounded physical exit")
	touch(48,analog,true)
	drag(48,analog+axis*70)
	await tick()
	check(m.skill_exit.is_empty(),"opposing stick immediately cancels residual exit")
	touch(48,analog,false)
	configure()
	await physics_frame
	var button:Vector2=h.skill_button.get_center()
	touch(46,button,true)
	await tick()
	var pass_button:Vector2=h.btns["PAS"]*h.size
	touch(47,pass_button,true)
	touch(47,pass_button,false)
	check(h.actions.has("PAS"),"held skill finger does not block deliberate pass")
	await tick()
	check(m.skill_move.is_empty() and m.skill_exit.is_empty(),"pass can cancel preparation/exit")
	touch(46,button,false)
	print("DRIBBLE_TOUCH_201 ",checks-failures,"/",checks)
	m.queue_free()
	await process_frame
	quit(failures)
