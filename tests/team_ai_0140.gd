extends SceneTree
const AI=preload("res://scripts/team_tactical_ai.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failed:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS TEAM_AI ",label)
	else:
		failed+=1
		push_error(label)
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.restart=""
	var carrier:CharacterBody3D=m.players[1]
	var runner:CharacterBody3D=m.players[2]
	var defender:CharacterBody3D=m.players[12]
	for p in m.players:
		p.position=Vector3(31 if p.team==0 else -31,0.02,42 if p.team==0 else -42)
		p.velocity=Vector3.ZERO
	carrier.position=Vector3(0,0.02,-10)
	runner.position=Vector3(21,0.02,-20)
	var base:=Vector3(21,0,-24)
	defender.position=base+Vector3(0,0.02,0)
	var chosen:=AI.support_target(base,runner,carrier,m.players,35,-1.0)
	check(chosen.distance_to(base)>0.5 and chosen.distance_to(base)<=2.05,"runner moves into better corridor without large displacement")
	check(AI.lane_score(chosen,runner,carrier,m.players)>AI.lane_score(base,runner,carrier,m.players),"physical opponent clearance improves")
	var recovery:=AI.support_target(Vector3(21,0,-39),runner,carrier,m.players,35,-1.0)
	check(recovery.z>=-34.65-0.001,"onside target behind legal line")
	var shape:Dictionary=m.TACTICS.BALANCED
	check(AI.policy(shape,-1,0.3)==shape,"early match retains base tactics")
	var chase:=AI.policy(shape,-1,0.95)
	var protect:=AI.policy(shape,1,0.95)
	check(chase.depth>shape.depth and chase.tempo<shape.tempo and protect.depth<shape.depth and protect.screen>shape.screen,"late score adjusts depth tempo and cover")
	check(shape.depth==0.0 and shape.tempo==1.0,"base profile not mutated")
	var b:=Vector3(0,0,-20)
	var d1:CharacterBody3D=m.players[17]
	var d2:CharacterBody3D=m.players[18]
	var a1:CharacterBody3D=m.players[3]
	var a2:CharacterBody3D=m.players[4]
	var anchor1:=AI.defensive_anchor(d1,b,1.0,shape)
	var anchor2:=AI.defensive_anchor(d2,b,1.0,shape)
	a1.position=anchor1+Vector3(0,0.02,0)
	a2.position=anchor2+Vector3(0,0.02,0)
	var marks:=AI.mark_assignments(m.players,1,carrier,m.user,m.players[11],m.players[13],b,shape)
	check(marks.has(d1) and marks.has(d2) and marks[d1]!=marks[d2],"distinct defenders assigned to distinct threats")
	check(not marks.has(m.players[11]) and not marks.has(m.players[13]) and not marks.has(m.user),"presser screen and manual user excluded")
	d1.position=Vector3(0,0.02,-22)
	d2.position=d1.position+Vector3(0.1,0,0)
	d1.stamina=0.1
	d2.stamina=0.9
	check(AI.pressing_score(d2,b,1)<AI.pressing_score(d1,b,1),"fresh defender preferred at comparable distance")
	m.reset_ball(Vector3(0,0.12,-10.5))
	m.carrier=carrier
	m.cooldown=10.0
	var user_pos:Vector3=m.user.position
	var user_vel:Vector3=m.user.velocity
	m.team_step(1.0/60.0)
	check(m.user.position==user_pos and m.user.velocity==user_vel,"actual team_step leaves manual footballer untouched")
	check(m.ai_targets.has(m.players.find(runner)) and m.tactical_plan_tick==m.ai_tick,"actual team_step integrates tactical coordinator")
	m.queue_free()
	await process_frame
	print("TEAM_AI ",checks-failed,"/",checks)
	quit(0 if failed==0 else 1)
