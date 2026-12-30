extends SceneTree
var m
var checks:=0
var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("ACTUAL_REAR_IMPACT "+label)
func setup(team:int,actor_origin:Vector3,ball_offset:Vector3,heading:Vector3,drive_axis:Vector3)->Array:
	m.reset_match_discipline()
	for p in m.players:
		p.position=Vector3(25 if p.team==0 else -25,0.02,30)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.clear_tackle()
		p.duel_body_contacts.clear()
		p.duel_motion_frame=-1
	var actor=m.players[2 if team==0 else 13]
	var victim=m.players[13 if team==0 else 2]
	victim.position=Vector3(0,0.02,0)
	victim.facing=heading
	actor.position=actor_origin+Vector3.UP*0.02
	actor.facing=drive_axis
	actor.velocity=drive_axis*6.5
	m.reset_ball(ball_offset+Vector3.UP*0.12)
	m.restart=""
	m.ball.freeze=false
	m.carrier=victim
	m.last_touch=victim.team
	m.held_time=1.0
	return [actor,victim]
func run()->void:
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	for team in [0,1]:
		var heading:=Vector3(0,0,-1 if team==0 else 1)
		var pair:=setup(team,-heading*1.1+Vector3.RIGHT*0.18,heading*0.6,heading,heading)
		var actor=pair[0]
		var victim=pair[1]
		var foul_before:int=m.diagnostic_counts.foul_actual_impact[team]
		check(not m.resolve_actual_rear_impact(),"no actual collision, no whistle")
		var saw_contact:=false
		var dropped:=false
		for tick in range(15):
			await physics_frame
			actor.drive(heading,true,1.0/60)
			for impact in actor.duel_body_contacts:
				if impact.victim!=victim: continue
				saw_contact=true
				dropped=m.flat(actor.duel_pre_velocity).length()>5.6 and m.flat(actor.velocity).length()<5.6
			if m.resolve_actual_rear_impact(): break
		check(saw_contact and dropped,"real collision removes incoming speed team="+str(team))
		check(m.restart=="Serbest vuruş" and m.diagnostic_counts.foul_actual_impact[team]==foul_before+1,"one actual preimpact rear foul")
		check(not m.resolve_actual_rear_impact(),"same stopped contact does not double whistle")
		var rows:Array=m.referee_report().events
		var found:=false
		for row in rows:
			if row.get("event")=="foul" and row.get("actual_preimpact",false) and row.offender_team==team:
				found=float(row.offender_speed_mps)>5.6 and float(row.ball_gap_m)>0.82
		check(found,"discipline log records real preimpact not stopped speed")
		pair=setup(team,Vector3.LEFT*1.1,heading*0.6,heading,Vector3.RIGHT)
		actor=pair[0]
		victim=pair[1]
		foul_before=m.diagnostic_counts.foul_actual_impact[team]
		saw_contact=false
		for tick in range(15):
			await physics_frame
			actor.drive(Vector3.RIGHT,true,1.0/60)
			for impact in actor.duel_body_contacts:
				if impact.victim==victim: saw_contact=true
			m.resolve_actual_rear_impact()
		check(saw_contact and m.restart=="" and m.diagnostic_counts.foul_actual_impact[team]==foul_before,"real side/shoulder contact not rear foul")
		pair=setup(team,-heading*1.1+Vector3.RIGHT*0.18,-heading*0.35,heading,heading)
		actor=pair[0]
		victim=pair[1]
		saw_contact=false
		for tick in range(15):
			await physics_frame
			actor.drive(heading,true,1.0/60)
			for impact in actor.duel_body_contacts:
				if impact.victim==victim: saw_contact=true
			m.resolve_actual_rear_impact()
		check(saw_contact and m.restart=="" and m.diagnostic_counts.foul_actual_impact[team]==foul_before,"ball-first/near-ball rear contact not reclassified")
		# Real glancing rear approach: force is aligned with the capsule normal
		# but not the victim's heading. The old facing projection misses it.
		var rear_axis:=Vector3(0.8,0,-heading.z*0.6)
		var lateral:=Vector3(-0.6,0,-heading.z*0.8)
		var attack_axis:=-rear_axis
		pair=setup(team,rear_axis*1.1+lateral*0.20,heading*0.6,heading,attack_axis)
		actor=pair[0]
		victim=pair[1]
		foul_before=m.diagnostic_counts.foul_actual_impact[team]
		var projection_missed:=false
		for tick in range(15):
			await physics_frame
			actor.drive(attack_axis,true,1.0/60)
			for impact in actor.duel_body_contacts:
				if impact.victim!=victim: continue
				var incoming:Vector3=m.flat(Vector3(impact.actor_velocity))
				if incoming.normalized().dot(heading)<0.65 and m.actual_rear_impact(actor,victim,m.ball.position,impact): projection_missed=true
			if m.resolve_actual_rear_impact(): break
		check(projection_missed and m.restart=="Serbest vuruş" and m.diagnostic_counts.foul_actual_impact[team]==foul_before+1,"real rear collision normal qualifies despite victim-facing angle team="+str(team))
	m.queue_free()
	await process_frame
	print("ACTUAL_REAR_IMPACT ",checks-failures,"/",checks)
	quit(failures)
