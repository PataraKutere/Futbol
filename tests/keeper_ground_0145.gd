extends SceneTree
const Balance=preload("res://scripts/keeper_balance.gd")
var checks:=0
var failures:=0
func _initialize()->void:
	call_deferred("run")

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("GROUND_KEEPER "+label)

func run()->void:
	check(Balance.ground_contact_risk(0.5,Vector3(0,0.12,0),Vector3(0,0,20),0.1,true)<0.3,"aligned rolling shot risk")
	check(Balance.ground_contact_risk(0.5,Vector3(0,0.12,0),Vector3(0,0,20),1.0,true)==0.5,"marginal lateral reach unchanged")
	check(Balance.ground_contact_risk(0.5,Vector3(0,1.12,0),Vector3(0,0,20),0.1,true)==0.5,"high contact unchanged")
	check(Balance.ground_contact_risk(0.5,Vector3(0,0.12,0),Vector3(0,0,20),0.1,false)==0.5,"glove-only contact unchanged")
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	for p in m.players:
		p.position=Vector3(25 if p.team==0 else -25,0.02,0)
	var groups:Dictionary={}
	for team in [0,1]:
		var p=m.team_keeper(team)
		var side:=1.0 if team==1 else -1.0
		for s in [-1.0,1.0]:
			for shot in [[0.0,43.5,23.0,3.25],[6.0,42.0,23.0,3.25],[6.0,42.0,23.0,-3.25],[3.0,47.5,25.0,-3.25],[0.0,38.0,20.0,3.25],[0.0,43.5,23.0,0.0]]:
				var row:String=str(shot)
				if not groups.has(row): groups[row]=[0,0,0]
				for trial in range(4):
					var start:=Vector3(s*shot[0],0.112,-side*shot[1])
					var end:=Vector3(s*shot[3],0.112,-side*52.5)
					m.reset_ball(start)
					m.restart=""
					m.ball.freeze=false
					m.last_touch=1-team
					m.touch_delay=0.0
					p.position=Vector3(clampf(start.x*0.38,-2.45,2.45),0.02,-side*m.keeper_depth(start,side))
					p.velocity=Vector3.ZERO
					p.save_time=0.0
					p.dive_time=0.0
					p.jump_height=0.0
					m.match_rng.seed=100+trial
					m.keeper_contact_index[team]=0
					var attempt:int=m.diagnostic_counts.keeper_attempts[team]
					var saves:int=m.saves
					var goals:int=m.score[1-team]
					m.ball.strike((end-start).normalized(),shot[2],0.0)
					var minimum:=99.0
					for i in range(100):
						await physics_frame
						m.keeper_step(p,side,1.0/60)
						minimum=minf(minimum,m.glove_distance(p,m.ball.position,m.ball.linear_velocity,1.0/60))
						if m.saves>saves:
							# Observe the actual rebound through its goal-line outcome,
							# not simply the save counter at contact.
							for j in range(60):
								await physics_frame
								m.boundary()
								if m.restart!="": break
							break
						m.boundary()
						if m.restart!="": break
					check(m.saves-saves+m.score[1-team]-goals==1,"one physical save or goal, never both")
					check(m.diagnostic_counts.keeper_attempts[team]-attempt==1,"single real contact")
					groups[row][0]+=m.saves-saves
					groups[row][1]+=m.score[1-team]-goals
					groups[row][2]+=m.diagnostic_counts.keeper_attempts[team]-attempt
					if trial==0: print("GROUND_SAMPLE ",team," ",s," ",row," saves=",m.saves-saves," goals=",m.score[1-team]-goals," attempt=",m.diagnostic_counts.keeper_attempts[team]-attempt," gap=",minimum)
	print("GROUND_GROUPS ",JSON.stringify(groups))
	var corner_saves:=0
	var corner_goals:=0
	for row in groups:
		if row=="[0.0, 43.5, 23.0, 0.0]":
			check(groups[row][0]==16,"aligned central shots reliably saved")
		else:
			corner_saves+=int(groups[row][0])
			corner_goals+=int(groups[row][1])
	check(corner_saves>=48 and corner_goals>=8,"placed low shots remain competitive")
	print("GROUND_KEEPER ",checks-failures,"/",checks," passed")
	m.queue_free()
	await process_frame
	quit(failures)
