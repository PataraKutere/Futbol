extends SceneTree

const Bridge=preload("res://scripts/player_anim_bridge.gd")
const Player=preload("res://scripts/player.gd")
var failures:=0

func check(condition:bool, label:String) -> void:
	if condition:
		print("PASS ANIM ",label)
	else:
		failures+=1
		push_error("FAIL ANIM "+label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	p.begin_receive(Vector3(12,0,0),0.8)
	check(p.anim_bridge.active==Bridge.Action.RECEIVE,"physical reception enters receive pose")
	p.begin_kick(0.7,0.7,"pass")
	check(p.anim_bridge.active==Bridge.Action.PASS,"pass priority overrides receive")
	var pass_duration:float=p.kick_duration
	p.animate(0.08,0.0)
	var pass_ankle:float=p.ankles[p.kick_leg].rotation.y
	p.clear_tackle()
	p.begin_kick(0.7,0.7,"shot","PLASE")
	check(p.anim_bridge.active==Bridge.Action.SHOOT and p.kick_duration>pass_duration,"shot has different timing")
	p.animate(0.08,0.0)
	check(absf(pass_ankle-p.ankles[p.kick_leg].rotation.y)>0.05,"pass and finesse shot drive different bone rotations")
	p.begin_receive(Vector3(1,0,0),0.8)
	check(p.anim_bridge.active==Bridge.Action.SHOOT,"receive cannot override shot")
	p.anim_bridge.update(1.0,6.5,1.0)
	check(p.anim_bridge.active==Bridge.Action.LOCOMOTION and p.anim_bridge.sprint>0.5,"returns to locomotion")
	p.clear_tackle()
	p.begin_feint(Vector3.RIGHT)
	check(p.anim_bridge.active==Bridge.Action.FEINT,"feint enters lateral pose")
	p.begin_tackle(Vector3.FORWARD,true)
	check(p.anim_bridge.active==Bridge.Action.TACKLE,"tackle overrides feint")
	p.begin_save(1.0)
	check(p.anim_bridge.active==Bridge.Action.SAVE,"keeper reaction enters save pose")
	var bridge=Bridge.new()
	for action in [Bridge.Action.RECEIVE,Bridge.Action.PASS,Bridge.Action.SHOOT,Bridge.Action.TACKLE,Bridge.Action.FEINT,Bridge.Action.SAVE,Bridge.Action.HEADER]:
		bridge.clear()
		bridge.trigger(action,0.4)
		check(not bridge.interruptible(),"protected initial frames "+str(action))
		bridge.update(0.32,0,0)
		check(bridge.interruptible(),"open recovery window "+str(action))
	p.clear_tackle()
	p.begin_kick(0.9,0.7,"pass","YÜKSEK",true)
	check(p.anim_bridge.cross and p.anim_bridge.impact_frame==0 and not p.anim_bridge.contact(),"single cross contact")
	p.animate(0.16,2.0)
	p.begin_receive(Vector3.FORWARD,0.5)
	check(p.anim_bridge.active==Bridge.Action.RECEIVE,"reception interrupts late cross")
	p.lost_control()
	check(p.anim_bridge.active==Bridge.Action.LOCOMOTION,"turnover ends receive")
	p.begin_feint(Vector3.RIGHT)
	p.lost_control()
	check(p.anim_bridge.active==Bridge.Action.LOCOMOTION,"turnover ends feint")
	p.begin_kick(0.8)
	p.charge_pose=0.7
	p.clear_tackle()
	check(p.kick_time==0 and p.charge_pose==0 and p.anim_bridge.impact_frame==-1,"whistle clears kick and windup")
	var rival=Player.new()
	root.add_child(rival)
	rival.setup(1,Vector3.ZERO,false)
	rival.position=p.position-p.facing
	p.protect_from(rival)
	check(p.shield_weight>0 and p.shield_axis.is_equal_approx(p.facing),"back to defender protects ball")
	p.lost_control()
	check(p.shield_axis==Vector3.ZERO,"turnover releases shield")
	for kind in ["body_feint","step_over","chop_cut"]:
		p.velocity=p.facing*(6 if kind=="step_over" else 4)
		p.begin_feint(-p.facing if kind=="chop_cut" else p.facing.cross(Vector3.UP))
		p.animate(0.08,4)
		check(p.anim_bridge.technique==kind,kind)
		p.lost_control()
	p.ask_ball(true)
	p.animate(0.34,0)
	check(p.arms[1].rotation.x>1.4,"point_run")
	p.ask_ball(false)
	p.animate(0.34,0)
	check(p.arms[1].rotation.z>1,"call_short")
	p.rest_pose()
	check(p.upper_balance.x< -0.5,"fatigue pose")
	p.clear_tackle()
	p.velocity=p.facing*3
	for form in ["dive","glance","jump_fwd"]:
		p.header_lock=0
		var high:=1.75 if form=="dive" else 2.4
		var incoming:Vector3=p.facing.cross(Vector3.UP)*11 if form=="glance" else -p.facing*9
		check(p.begin_header(p.facing,p.position+p.facing+Vector3.UP*high,incoming) and p.header_form==form,form)
		p.header_time=p.HEADER_DURATION*0.5
		p.animate(0.1,3)
		check((p.header_reach()>0.5)==(form=="dive"),form+" contact reach")
		p.clear_tackle()
	p.piece_step(0,Vector2.ZERO)
	check(p.rig.position.z>0.4,"run up")
	p.piece_step(1,Vector2.RIGHT)
	check(is_zero_approx(p.rig.position.z),"plant before impact")
	p.begin_kick(0.6,0.7,"shot","AŞIRT")
	p.animate(0.06,1)
	check(p.ankles[p.kick_leg].rotation.x>0.3,"chip toe lift")
	p.clear_tackle()
	p.wall_time=0.46
	p.animate(0.23,0)
	check(p.rig.position.y>0.15,"wall rises")
	p.animate(0.23,0)
	check(p.wall_time==0 and p.rig.position.y<0.1,"wall lands")
	p.clear_tackle()
	p.stamina=1
	p.begin_tackle(Vector3.FORWARD,true)
	check(p.slide_phase()==p.SlidePhase.ENTRY,"slide entry")
	p.drive(Vector3.ZERO,false,0.16)
	check(p.slide_phase()==p.SlidePhase.SCRAPE and p.rig.position.y< -0.45,"slide scrape")
	p.drive(Vector3.ZERO,false,0.31)
	check(p.slide_phase()==p.SlidePhase.GETUP and p.rig.position.y< -0.4,"getup starts low")
	p.drive(Vector3.ZERO,false,0.41)
	check(p.slide_phase()==p.SlidePhase.NONE and p.rig.position.y> -0.15,"getup finishes")
	p.block_contact(p.position+p.facing.cross(Vector3.UP))
	check(p.block_leg==1 and p.legs[1].rotation.z>0.4,"block uses near foot")
	p.clear_tackle()
	check(p.block_time==0 and p.slide_phase()==p.SlidePhase.NONE,"whistle clears defensive poses")
	var goalie=Player.new()
	root.add_child(goalie)
	goalie.setup(1,Vector3.ZERO,true)
	for sample in [["dive_low",0.4,16,2.2],["dive_high",1.46,17,1.9],["punch",1.6,26,0.5],["high_one_hand_tip",2.1,25,2.7],["smother_1v1",0.2,12,0.2]]:
		goalie.save_height=sample[1]
		var count:int=goalie.anim_bridge.contacts
		goalie.begin_save(1,sample[2],sample[3],sample[0]=="smother_1v1")
		goalie.animate(0.06,0)
		check(goalie.anim_bridge.technique==sample[0] and goalie.anim_bridge.contacts==count+1 and goalie.rig.transform.is_finite(),sample[0])
	var before_miss:int=goalie.anim_bridge.contacts
	goalie.begin_save(-1,25,2.4,false,false)
	check(goalie.anim_bridge.contacts==before_miss and not goalie.keeper_hands,"miss never registers glove contact")
	goalie.queue_free()
	rival.queue_free()
	p.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
