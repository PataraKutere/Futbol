extends SceneTree
## Real contact/rigid body regressions for directional carry and weak-foot control.
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Feel=preload("res://scripts/player_contact_feel.gd")
const DT:=1.0/60.0
var m
var h
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS GROUND_CONTROL_250 ",label)
	else:
		failures+=1
		push_error("FAIL GROUND_CONTROL_250 "+label)
func touch(id:int,at:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id; e.position=at; e.pressed=pressed
	root.push_input(e,true)
func drag(id:int,at:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id; e.position=at
	root.push_input(e,true)
func stick(direction:Vector3)->void:
	var at:Vector2=h.analog_center()
	touch(43,at,true)
	var axis:=Vector2(direction.dot(h.camera_pitch_axis(Vector2.RIGHT)),direction.dot(h.camera_pitch_axis(Vector2.DOWN)))
	drag(43,at+axis*70.0)
func clear()->void:
	m.reset_match_discipline()
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(20.0 if p.team==0 else -20.0,0.02,8.0+float(i%11)*3.0)
		p.velocity=Vector3.ZERO; p.stamina=1.0; p.facing=Vector3.FORWARD
		p.clear_tackle(); p.anim_bridge.clear()
		p.header_time=0.0; p.tackle_cooldown=3.0
		p.shield_weight=0.0; p.shield_axis=Vector3.ZERO; p.charge_pose=0.0
	m.user.position=Vector3(0,0.02,0)
	m.user.rig.rotation.y=0.0
	m.user.facing=Vector3.FORWARD
	m.user.kick_leg=1
	m.user.identity.erase("dominant_foot")
	m.user.identity["foot"]="Sağ"
	m.user.identity["dribble"]=75
	m.restart=""; m.finished=false; m.on_field=true; m.clock=8.0
	m.flagged.clear(); m.half=false
	m.cooldown=0.0; m.claim_lock=0.0; m.touch_delay=0.0
	m.skill_move.clear(); m.skill_move_cooldown=0.0; m.skill_move_last.clear()
	m.skill_exit.clear(); m.pending_kick.clear(); m.queued_action=""
	m.feint_time=0.0; m.previous_manual=Vector3.ZERO
	m.touch_settle_owner=null; m.touch_settle_left=0.0
	m.pass_awaited=false; m.ground_pass_active=false
	h.clear_input(); h.down_touch_ids.clear(); h.blocked_touch_ids.clear(); h.sync_input_mode()
	h.mode=2; m.camera_step(0.0); h.layout()
func receive_case(stars:int,side:float)->Dictionary:
	clear()
	m.user.identity["weak_foot"]=stars
	m.reset_ball(Vector3(side*0.30,0.12,-0.58))
	m.ball.freeze=false
	m.ball.linear_velocity=Vector3.BACK*10.8
	m.carrier=null
	m.last_touch=0; m.last_pass_side=0
	m.release_player=m.players[1] if m.players[1]!=m.user else m.players[2]
	m.intended_receiver=m.user
	m.receive_window=1.0; m.ground_pass_active=true; m.pass_awaited=true
	m.last_pass_intent={}
	m.players[13].position=Vector3(side*1.25,0.02,0.2)
	await physics_frame
	m.ball.linear_velocity=Vector3.BACK*10.8
	h.sync_input_mode(); h.layout()
	stick(Vector3.LEFT)
	check(m.manual_carry_intent(m.user).dot(Vector3.LEFT)>0.80,"real touch is camera-projected into chosen direction")
	var before:Vector3=m.ball.position
	var count:int=m.match_pass_completed[0]
	m.update_carrier(DT)
	check(m.carrier==m.user and m.match_pass_completed[0]==count+1 and m.ball.position==before,"reachable pass claims once without teleport")
	var foot:int=m.user.receive_leg_override
	await physics_frame
	var result:Dictionary={"foot":foot,"v":m.flat(m.ball.linear_velocity)}
	print("GROUND_RECEIVE stars=",stars," side=",side," ",result)
	touch(43,h.analog_center(),false)
	return result

func skill_case(stars:int,side:float)->Dictionary:
	clear()
	m.user.identity["weak_foot"]=stars
	m.reset_ball(Vector3(side*0.36,0.12,-0.48))
	m.ball.freeze=false
	m.carrier=m.user
	m.last_touch=m.user.team; m.held_by=m.user; m.held_time=0.0
	await physics_frame
	h.sync_input_mode(); h.layout()
	stick(Vector3.LEFT)
	var hit:Vector2=h.skill_button.get_center()
	touch(44,hit,true); touch(44,hit,false)
	check(h.actions==["ÇALIM"],"same actual touch button queues exactly one skill")
	var dir:Vector3=h.kick_heading(0)
	var count:int=m.user.anim_bridge.contacts
	check(m.begin_skill_move(dir),"queued directional action opens actual physical contact window")
	for i in 15:
		await physics_frame
		var before:Vector3=m.ball.position
		m.advance_skill_move(DT)
		if m.skill_move_last.get("result") in ["controlled","contested"]:
			check(m.user.anim_bridge.contacts==count+1 and m.ball.position==before,"skill contact is one real impulse, no relocation")
			await physics_frame
			var result:Dictionary=m.skill_move_last.duplicate(true)
			result["actual"]=m.flat(m.ball.linear_velocity)
			print("GROUND_SKILL stars=",stars," side=",side," ",result)
			touch(43,h.analog_center(),false)
			return result
	check(false,"reachable skill contact occurred")
	return {}

func carry_case(rival:bool)->Vector3:
	clear()
	m.user.identity.erase("weak_foot")
	m.user.velocity=Vector3.FORWARD*4.0
	m.reset_ball(Vector3(0,0.12,-0.68))
	m.ball.freeze=false
	m.ball.linear_velocity=Vector3.FORWARD*4.0
	m.carrier=m.user; m.held_by=m.user; m.held_time=0.0
	if rival: m.players[13].position=Vector3(0.98,0.02,0.18)
	await physics_frame
	h.sync_input_mode(); h.layout()
	stick(Vector3.RIGHT)
	var before:Vector3=m.ball.position
	var count:int=m.user.anim_bridge.contacts
	m.update_carrier(DT)
	check(m.carrier==m.user and before==m.ball.position and m.user.anim_bridge.contacts==count,"ordinary turn adds no forged skill/possession/position change")
	await physics_frame
	var actual:Vector3=m.flat(m.ball.linear_velocity)
	touch(43,h.analog_center(),false)
	return actual

func run()->void:
	Profile.current=Profile.defaults(); Career.session={}
	root.size=Vector2i(1280,576)
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	h=m.controls
	h.size=Vector2(1280,576)
	h.layout()
	var initial:=Vector3.FORWARD*0.65
	var straight:=Feel.carry_response(initial,Vector3.FORWARD*5,Vector3.FORWARD,initial,Vector3.FORWARD*5,Vector3.FORWARD,1.1,1.0,Vector3.INF,1.0)
	check(straight.offset.is_equal_approx(initial) and straight.guide==1.0,"unpressured straight carry is exact baseline")
	var full_turn:=Feel.carry_response(initial,Vector3.FORWARD*7,Vector3.FORWARD,initial,Vector3.FORWARD*7,Vector3.BACK,1.1,1.0,Vector3.INF,1.0)
	check(full_turn.guide<0.87 and Vector3(full_turn.offset).length()<=initial.length()+0.01,"sharp sprint turn brakes physical guide and never extends reach")
	var tired:=Feel.carry_response(initial,Vector3.FORWARD*6,Vector3.FORWARD,initial,Vector3.FORWARD*7,Vector3.RIGHT,0.70,0.25,Vector3.RIGHT,0.86)
	var rested:=Feel.carry_response(initial,Vector3.FORWARD*6,Vector3.FORWARD,initial,Vector3.FORWARD*7,Vector3.RIGHT,1.30,1.0,Vector3.RIGHT,1.0)
	check(tired.guide<rested.guide and tired.guide<=1.0 and rested.guide<=1.0,"fatigue, pressure and foot-quality never increase magnetic force")
	var weak:=await receive_case(1,-1.0)
	var strong:=await receive_case(5,-1.0)
	check(weak.foot==0 and strong.foot==0,"visible receiving boot equals actual left contact")
	check(Vector3(weak.v).z>Vector3(strong.v).z+0.15,"weak receiving boot retains measurably more incoming momentum")
	var natural_one:=await receive_case(1,1.0)
	var natural_five:=await receive_case(5,1.0)
	check(natural_one.foot==1 and natural_five.foot==1 and Vector3(natural_one.v).distance_to(natural_five.v)<0.18,"preferred receiving boot unaffected by weak-foot stars")
	var low:=await skill_case(1,-1.0)
	var high:=await skill_case(5,-1.0)
	if not low.is_empty() and not high.is_empty():
		check(low.foot==0 and high.foot==0 and low.foot_factor<high.foot_factor,"actual weak-foot dribble geometry selects matching boot factor")
		check(low.quality<high.quality and Vector3(high.actual).dot(Vector3.LEFT)>Vector3(low.actual).dot(Vector3.LEFT)+0.05,"five-star contact produces stronger real directional ball correction")
	var open:=await carry_case(false)
	var crowded:=await carry_case(true)
	print("GROUND_CARRY open=",open," pressured=",crowded)
	check(open.is_finite() and crowded.is_finite() and open.distance_to(crowded)>0.05,"actual opposing pressure changes the rigid-body turn response")
	m.queue_free()
	await process_frame
	print("GROUND_CONTROL_250 %d/%d"%[checks-failures,checks])
	quit(failures)
