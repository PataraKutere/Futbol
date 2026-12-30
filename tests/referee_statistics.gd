extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS REFEREE_STATS ",label)
	else:
		failures+=1
		push_error("FAIL REFEREE_STATS "+label)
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
	var offender=m.players[12]
	holder.position=Vector3(0,0.02,-12)
	holder.facing=Vector3.FORWARD
	holder.velocity=Vector3(0,0,-2)
	offender.position=Vector3(0,0.02,-11.45)
	offender.velocity=Vector3(0,0,-6.5)
	m.reset_ball(Vector3(0,0.12,-12.65))
	m.carrier=holder
	check(m.reckless_rear_contact(offender,holder,m.ball.position),"actual hard rear contact meets original foul criterion")
	m._physics_process(1.0/60.0)
	check(m.restart=="Serbest vuruş" and m.diagnostic_counts.foul_awarded[0]==1 and m.diagnostic_counts.foul_offender[1]==1,"actual referee whistle and correct team attribution")
	var row:Dictionary=m.referee_events[-2]
	check(row.cause=="reckless_rear" and row.offender==offender.jersey_number and row.offender_team==1 and row.body_gap_m<0.64 and row.ball_gap_m>0.82,"physical offender identity and contact measured before reset")
	check(row.closing_speed_mps>1.4 and row.rear_dot< -0.55 and row.offender_speed_mps>5.6,"measured closing speed, rear angle, running speed")
	arrange(m)
	offender=m.players[13]
	holder.position=Vector3(0,0.02,-40)
	holder.facing=Vector3.FORWARD
	holder.velocity=Vector3(0,0,-2)
	offender.position=Vector3(0,0.02,-39.45)
	offender.velocity=Vector3(0,0,-6.5)
	m.reset_ball(Vector3(0,0.12,-40.65))
	m.carrier=holder
	m._physics_process(1.0/60.0)
	check(m.restart=="Penaltı" and m.referee_events[-2].restart=="Penaltı","same physical foul inside box produces existing penalty rule")
	check(m.diagnostic_counts.foul_awarded[0]==2 and m.diagnostic_counts.foul_reckless_rear[1]==2,"actual foul counts include penalty, not double-counted")
	arrange(m)
	holder.position=Vector3(0,0.02,-12)
	holder.facing=Vector3.FORWARD
	holder.velocity=Vector3(0,0,-4)
	offender.position=Vector3(0,0.02,-11.45)
	offender.velocity=Vector3(0,0,-4)
	m.reset_ball(Vector3(0,0.12,-12.65))
	m.carrier=holder
	var before:int=m.referee_events.size()
	m._physics_process(1.0/60.0)
	check(m.referee_events.size()==before and m.restart=="","parallel low-relative contact not a foul or card")
	var report:Dictionary=m.referee_report()
	check(report.cards_supported and report.yellow_cards==[0,2] and report.red_cards==[0,0],"actual distinct cautions counted with no invented dismissal")
	arrange(m)
	holder.position=Vector3(0,0.02,-12)
	m.reset_ball(Vector3(0,0.12,-12.65))
	m.foul(holder)
	check(m.referee_events[-1].offender==null and m.referee_events[-1].cause=="unclassified","legacy direct foul call does not invent offender")
	check(m.diagnostic_counts.foul_unclassified[1]==1,"unclassified source counted separately")
	m.queue_free()
	await process_frame
	print("REFEREE_STATS ",checks-failures,"/",checks)
	quit(1 if failures else 0)
