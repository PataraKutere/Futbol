extends SceneTree
const Keeper=preload("res://scripts/keeper_balance.gd")
const Player=preload("res://scripts/player.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const DT:=1.0/60.0
var count:=0
var fails:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	count+=1
	if ok: print("PASS KEEPER_CHEST_290 ",label)
	else:
		fails+=1
		push_error("KEEPER_CHEST_290 "+label)
func run()->void:
	for side in [-1.0,1.0]:
		var p:=Vector3(0,0,-side*48.0)
		var point:=p+Vector3(0.14,1.12,side*0.54)
		var v:=Vector3(0.0,0.0,-side*8.0)
		var goal:=Vector3(0.14,1.12,-side*52.5)
		var r:=Keeper.save_response(point,v,goal,side,p,Vector3.ZERO,0.40,true)
		check(r.secured and r.kind=="chest_catch" and Vector3(r.velocity).length()<v.length(),"aligned chest arrival absorbed, both goals")
		check(not Keeper.save_response(point,v*2.4,goal,side,p,Vector3.ZERO,0.4,true).secured,"fast chest shot remains rebound")
		check(not Keeper.save_response(point,v,goal,side,p,Vector3.ZERO,0.8,true).secured,"edge contact cannot catch")
		check(not Keeper.save_response(point,v,goal,side,p,Vector3.ZERO,0.4,false).secured,"no body contact cannot catch")
		check(not Keeper.save_response(point+Vector3.UP*0.4,v,goal,side,p,Vector3.ZERO,0.4,true).secured,"high arrival cannot catch")
	Career.session={}
	Profile.current=Profile.defaults()
	Profile.current.role="GK"
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.restart=""
	m.on_field=true
	m.finished=false
	m.touch_delay=0.0
	m.claim_lock=0.0
	var g:CharacterBody3D=m.user
	g.position=Vector3(0,0.02,48.0)
	g.velocity=Vector3.ZERO
	g.facing=Vector3.FORWARD
	g.rig.rotation.y=0.0
	for p in m.players:
		if p!=g: p.position=Vector3(22,0.02,float(p.jersey_number)*2)
	m.reset_ball(Vector3(0.07,1.12,47.48))
	m.ball.freeze=false
	m.ball.linear_velocity=Vector3(0,0,8)
	m.last_touch=1
	var start:Vector3=m.ball.position
	var prior:int=m.saves
	check(m.request_manual_keeper_save(0.0),"manual save arms on real incoming ball")
	check(m.advance_manual_keeper_save(DT),"real swept chest contact resolves")
	check(m.ball.position==start and m.carrier==g and g.keeper_hands and g.save_form=="chest_catch" and m.saves==prior+1,"actual contact catches once without relocation and selects upright pose")
	check(g.glove_impact_weights==[true,true],"both weighted glove chains solve")
	check(not m.advance_manual_keeper_save(DT) and m.saves==prior+1,"no repeat save")
	var peak:=0.0
	for tick in 24:
		await physics_frame
		var old:Vector3=m.ball.position
		m.update_carrier(DT)
		await physics_frame
		peak=maxf(peak,m.ball.position.distance_to(old))
	check(m.carrier==g and g.keeper_hands and m.ball.position.distance_to(g.position+Vector3(0,0.77,-0.48))<0.30 and peak<0.24,"rigid-body grip holds after the catch, no teleport")
	check(g.athlete_mesh.get_instance_shader_parameter("keeper_kit")==true or DisplayServer.get_name()=="headless","goalkeeper glove skin enabled")
	check(g.set_close_detail(true),"actual detailed keeper mesh")
	var npc:CharacterBody3D=m.players[1]
	check(npc.npc_visual_build>=0 and npc.set_close_detail(true),"NPC detailed face and body geometry created")
	check(npc.detail_rig.mesh_node.mesh.resource_name.begins_with("AthleteFace_"),"close NPC gets real sculpted face")
	check(npc.athlete_mesh.mesh.get_surface_count()==5 and npc.detail_rig.mesh_node.mesh.get_surface_count()==5,"existing five surface budget retained")
	m.queue_free()
	await process_frame
	print("KEEPER_CHEST_290 ",count-fails,"/",count," peak=",peak)
	quit(fails)
