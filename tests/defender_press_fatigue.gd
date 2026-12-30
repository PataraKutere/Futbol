extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PRESS_FATIGUE ",label)
	else:
		failures+=1
		push_error("FAIL PRESS_FATIGUE "+label)
func arrange(m:Node3D)->void:
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-29 if i%2==0 else 29,0.02,25)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.cooldown=0.0
	m.touch_delay=0.0
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	arrange(m)
	var holder=m.players[3]
	var defender=m.players[12]
	holder.position=Vector3(0,0.02,0)
	holder.facing=Vector3.FORWARD
	defender.position=Vector3(6,0.02,0)
	defender.stamina=0.30
	m.reset_ball(Vector3(0,0.12,-0.6))
	m.carrier=holder
	m.cooldown=2.0
	m.ball.freeze=false
	check(not m.defensive_press_sprint(defender,holder,true),"fatigued distant low-danger pursuit conserves stamina")
	check(m.press_resting.get(defender,false),"actual rest hysteresis entered")
	defender.stamina=0.40
	check(not m.defensive_press_sprint(defender,holder,true),"hysteresis does not flap between sprint and rest")
	defender.stamina=0.48
	check(m.defensive_press_sprint(defender,holder,true) and not m.press_resting.get(defender,false),"recovered defender returns to ordinary sprint")
	defender.stamina=0.30
	defender.position=Vector3(2,0.02,-0.6)
	check(m.defensive_press_sprint(defender,holder,true),"near physical challenge never suppressed")
	defender.position=Vector3(4,0.02,-1.2)
	m.ball.position=Vector3(0,0.12,-1.2)
	check(m.defensive_press_sprint(defender,holder,true),"exposed touch and short gap preserve sprint")
	holder.position=Vector3(0,0.02,-33)
	m.ball.position=Vector3(0,0.12,-33.6)
	defender.position=Vector3(7,0.02,-33)
	check(m.defensive_press_sprint(defender,holder,true),"defensive third emergency sprint never suppressed")
	holder.position=Vector3.ZERO
	m.reset_ball(Vector3(0,0.12,-0.6))
	m.carrier=holder
	m.cooldown=2.0
	defender.position=Vector3(6,0.02,0)
	defender.stamina=0.30
	var before:float=defender.stamina
	m.team_step(1.0/60.0)
	check(defender.stamina>before and m.diagnostic_counts.press_conserve_frames[1]>0,"real team AI uses recovery in actual player drive")
	check(m.flat(defender.velocity).length()>0.0,"resting defender still moves and contains rather than freezing")
	var old_user_stamina:float=m.user.stamina
	check(m.defensive_press_sprint(m.user,defender,true) and m.user.stamina==old_user_stamina,"manual player sprint unaffected")
	check(not m.defensive_press_sprint(defender,holder,false),"ordinary no-sprint decision not overridden")
	check(m.restart=="" and m.score==[0,0],"fatigue policy fabricates no rules events")
	m.queue_free()
	await process_frame
	print("PRESS_FATIGUE ",checks-failures,"/",checks)
	quit(1 if failures else 0)
