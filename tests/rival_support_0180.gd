extends SceneTree
# Actual 11v11 bodies. No synthetic counter increments or changed physics.
const AI=preload("res://scripts/team_tactical_ai.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS RIVAL_SUPPORT_0180 ",label)
	else:
		failures+=1
		push_error("RIVAL_SUPPORT_0180 "+label)

func fixture(rival:String,pressure:float,late_margin:int=0)->void:
	m.reset_ball(Vector3(0,0.12,-10.65))
	m.restart=""
	m.ball.freeze=true
	m.tactic_profiles.assign(["SHORT_PASS",rival])
	m.score.assign([maxi(0,late_margin),maxi(0,-late_margin)])
	m.half=late_margin!=0
	m.clock=float(m.match_duration_seconds)*(0.91 if late_margin!=0 else 0.25)
	m.cooldown=10.0
	m.request=0.0
	m.ai_targets.clear()
	m.tactical_plan_tick=-100
	m.goal_side_plan.clear()
	m.tactical_help.clear()
	m.tactical_help_tick=-100
	for p in m.players:
		p.position=Vector3(29.0 if p.team==0 else -29.0,0.02,31.0 if p.team==0 else -42.0)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.slide_time=0.0
		p.slide_recovery=0.0
	m.user.position=Vector3(0,0.02,-10)
	m.user.facing=Vector3.FORWARD
	m.players[3].position=Vector3(-5,0.02,-6)
	m.players[4].position=Vector3(3.5,0.02,-8)
	m.players[6].position=Vector3(-6,0.02,-5)
	m.players[7].position=Vector3(1,0.02,8)
	m.players[12].position=Vector3(0,0.02,-10-pressure)
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=0.7
	m.refresh_tactical_fitness(true)

func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	# Same current defender position; sprinting toward the far outlet
	# should reduce its actual arrival-time safety before the pass is made.
	fixture("PRESS",3.0)
	var runner:CharacterBody3D=m.players[3]
	var defender:CharacterBody3D=m.players[12]
	var outlet:=Vector3(0,0,-24)
	defender.position=outlet+Vector3(7,0.02,0)
	defender.velocity=Vector3.RIGHT*7
	var departing:=AI.lane_score(outlet,runner,m.user,m.active_roster)
	defender.velocity=Vector3.LEFT*7
	check(AI.lane_score(outlet,runner,m.user,m.active_roster)<departing,"support detects defender closing at delivery arrival")
	var base:Dictionary=m.TACTICS.SHORT_PASS
	var normal:=AI.rival_policy(base,"SHORT_PASS","BALANCED",0,0.25,1.0)
	var press:=AI.rival_policy(base,"SHORT_PASS","PRESS",0,0.25,1.0)
	var block:=AI.rival_policy(base,"SHORT_PASS","LOW_BLOCK",0,0.25,1.0)
	var counter:=AI.rival_policy(base,"SHORT_PASS","COUNTER",0,0.25,1.0)
	var wide:=AI.rival_policy(base,"SHORT_PASS","WIDE",0,0.25,1.0)
	check(press.support_radius>normal.support_radius and press.connect>normal.connect,"pressing opponent triggers earlier connected outlets")
	check(block.width>normal.width and block.wing_spread>0.0,"low block changes attacking width")
	check(counter.rest_defence>normal.rest_defence,"counter opponent retains rest defence")
	check(wide.defensive_width>normal.defensive_width and base.width==0.94,"wide opponent changes defensive anchor without mutating team identity")
	var chase:=AI.rival_policy(base,"SHORT_PASS","PRESS",-1,0.96,1.0)
	var protect:=AI.rival_policy(base,"SHORT_PASS","PRESS",1,0.96,1.0)
	check(chase.outlet_forward>protect.outlet_forward+2.0,"score changes planned second-run depth")
	fixture("BALANCED",4.5)
	await physics_frame
	m.team_step(DT)
	check(m.tactical_help.is_empty(),"ordinary opponent does not pull helpers into an unpressured ball")
	fixture("PRESS",4.5)
	await physics_frame
	var manual_position:Vector3=m.user.position
	var ball_position:Vector3=m.ball.position
	m.team_step(DT)
	var plan:Dictionary=m.tactical_help.duplicate()
	check(plan.size()==2,"same actual carrier geometry against pressing rival produces two helper assignments")
	var before:Dictionary={}
	var targets:Array[Vector3]=[]
	var legal:float=maxf(0.0,maxf(-m.ball.position.z,m.offside_line(0)))-0.55
	for p in plan:
		before[p]=p.position
		var target:Vector3=plan[p]
		targets.append(target)
		check(p!=m.user and not p.is_keeper and not p.discipline_dismissed and absf(p.home.z)<27.0,"assigned actual attacking teammate, not manual user or rest defence")
		check(target.x>=-32.6 and target.x<=32.6 and -target.z<=legal+0.001,"planned outlet inside pitch and behind offside line")
		check(Vector3(m.ai_targets[m.players.find(p)]).distance_to(target)<0.05,"production team_step follows planned support point")
	if targets.size()==2:
		var first:=targets[0]-AI.flat(m.user.position)
		var second:=targets[1]-AI.flat(m.user.position)
		check(targets[0].distance_to(targets[1])>=5.0 and first.normalized().dot(second.normalized())<=0.62,"helpers create two independent passing angles")
	var stable_tick:int=m.tactical_help_tick
	m.team_step(DT)
	check(m.tactical_help_tick==stable_tick,"support assignment cached instead of rescanning each frame")
	for i in range(16):
		await physics_frame
		m.team_step(DT)
	var moved:=0
	for p in before:
		if Vector3(p.position).distance_to(before[p])>0.15: moved+=1
	check(moved==2,"both helpers physically run under production drive")
	check(m.user.position==manual_position and m.ball.position.distance_to(ball_position)<0.001 and m.carrier==m.user,"support policy cannot move manual footballer or ball ownership")
	m.reset_tactical_play()
	check(m.tactical_help.is_empty() and m.tactical_help_tick==-100,"restart clears transient helper assignments")
	fixture("BALANCED",20.0)
	await physics_frame
	m.team_step(DT)
	var wing:CharacterBody3D=m.players[2]
	var back:CharacterBody3D=m.players[7]
	var baseline_wing:Vector3=m.ai_targets[m.players.find(wing)]
	var baseline_back:Vector3=m.ai_targets[m.players.find(back)]
	fixture("LOW_BLOCK",20.0)
	await physics_frame
	m.team_step(DT)
	var block_wing:Vector3=m.ai_targets[m.players.find(wing)]
	check(absf(block_wing.x)>absf(baseline_wing.x)+0.25,"against low block real winger target spreads wider")
	fixture("COUNTER",20.0)
	await physics_frame
	m.team_step(DT)
	var counter_back:Vector3=m.ai_targets[m.players.find(back)]
	check(counter_back.z>baseline_back.z+1.0,"against counter real centre-back target retains more depth")
	m.queue_free()
	await process_frame
	print("RIVAL_SUPPORT_0180 ",checks-failures,"/",checks)
	quit(failures)
