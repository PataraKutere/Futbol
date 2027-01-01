extends SceneTree

const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const Competitions=preload("res://scripts/competitions.gd")
const Profile=preload("res://scripts/profile.gd")
const Visual=preload("res://scripts/athlete_visuals.gd")
const Athlete=preload("res://assets/athlete.glb")
var failures := 0

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ",label)
	else:
		failures += 1
		push_error("FAIL "+label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var match_scene = load("res://main.tscn").instantiate()
	root.add_child(match_scene)
	await physics_frame
	match_scene.set_physics_process(false)
	check(match_scene.players.size()==22,"11v11 roster")
	check(match_scene.user.team==0,"single controlled player")
	check(match_scene.ball.mass==0.43 or absf(match_scene.ball.mass-0.43)<0.001,"ball mass")
	check(match_scene.camera.current,"follow camera")
	check(is_equal_approx(match_scene.ball.get_child(0).shape.radius,0.11),"regulation ball radius")
	check(match_scene.user.knees.size()==2 and match_scene.user.ankles.size()==2 and match_scene.user.elbows.size()==2,"articulated rig")
	for athlete in match_scene.players:
		var correct:=false
		for surface in athlete.athlete_mesh.mesh.get_surface_count():
			var fabric=athlete.athlete_mesh.get_surface_override_material(surface)
			if fabric is ShaderMaterial and fabric.get_shader_parameter("shirt_no")==athlete.jersey_number:
				correct=true
		check(correct and athlete.rig.find_children("*","Label3D",true,false).is_empty(),"shirt surface number "+str(athlete.jersey_number))
	var other = match_scene.players[1]
	# The old single resource equality no longer describes the intended
	# 3-build roster. Stronger invariant: every NPC is exactly the cached
	# imported/weighted variant for its build, all repeats share identity,
	# and user-selected geometry still resolves to its original face mesh.
	var source:=Athlete.instantiate()
	var imported:Mesh=source.find_children("*","MeshInstance3D",true,false)[0].mesh
	var variants:Dictionary={}
	var shared:=true
	var repeats:=0
	for athlete in match_scene.players:
		if athlete==match_scene.user: continue
		var build:=Visual.npc_build(athlete.jersey_number,athlete.team)
		var body:Mesh=athlete.athlete_mesh.mesh
		shared=shared and body==Visual.npc_body(imported,build)
		if variants.has(build):
			repeats+=1
			shared=shared and variants[build]==body
		else:
			variants[build]=body
	check(shared and variants.size()==3 and repeats==18 and Visual.body_mesh_cache.size()==2 and variants[0]==imported,"21 NPCs share exactly 3 reusable weighted bodies; neutral remains imported")
	var controlled=match_scene.user
	var expected_user:Mesh=Visual.npc_body(imported,Visual.npc_build(controlled.jersey_number,controlled.team)) if controlled.identity.is_empty() else Visual.face_mesh(imported,clampi(int(controlled.identity.get("face",Visual.ai_face(controlled.jersey_number,controlled.team))),0,7))
	check(controlled.athlete_mesh.mesh==expected_user,"controlled imported/body profile stays authoritative")
	source.free()
	var skeleton:Skeleton3D=match_scene.user.athlete_skeleton
	check(skeleton.get_bone_count()==14 and match_scene.user.athlete_mesh.skin.get_bind_count()==14,"real imported Skin and Skeleton3D")
	var mesh_arrays:Array=match_scene.user.athlete_mesh.mesh.surface_get_arrays(0)
	check(mesh_arrays[Mesh.ARRAY_BONES].size()>0 and mesh_arrays[Mesh.ARRAY_WEIGHTS].size()>0,"actual weighted vertices, not rigid shell")
	check(match_scene.user.rig.find_children("*","MeshInstance3D",true,false).size()<10,"one skinned body with no legacy rigid limb meshes")
	match_scene.user.pose_leg(0,0.22,0.08)
	check(match_scene.user.knees[0].rotation.x<0,"knee flexion")
	match_scene.user.animate(0.1,0)
	check(match_scene.user.gait==0,"idle pose")
	var left_bone:int=skeleton.find_bone("thigh_L")
	var right_bone:int=skeleton.find_bone("thigh_R")
	var first_pose:=skeleton.get_bone_pose_rotation(left_bone)
	var diverse:=false
	for i in range(30):
		match_scene.user.animate(1.0/60.0,6.0)
		if not skeleton.get_bone_pose_rotation(left_bone).is_equal_approx(first_pose):
			diverse=true
	check(diverse and not skeleton.get_bone_pose_rotation(left_bone).is_equal_approx(skeleton.get_bone_pose_rotation(right_bone)),"actual skin bones cycle with alternating stride")
	match_scene.user.begin_kick(0.8)
	check(absf(skeleton.get_bone_pose_rotation(right_bone).get_euler().x)>0.4,"kick contact rotates actual leg bone")
	match_scene.user.kick_time=0
	match_scene.user.animate(0.3,0)
	var runner=match_scene.user
	runner.phase=0
	var right_touch:Vector3=runner.dribble_offset(Vector3.FORWARD,7.4)
	runner.phase=0.5
	var left_touch:Vector3=runner.dribble_offset(Vector3.FORWARD,7.4)
	check(right_touch.x*left_touch.x<0 and left_touch.length()<1.1,"alternating dribble within reach")
	check(match_scene.keeper_depth(Vector3(0,0,45),-1)<match_scene.keeper_depth(Vector3.ZERO,-1),"keeper narrows close angle")
	for k in [match_scene.players[10],match_scene.players[21]]:
		k.save_time=0.19
		k.save_side=1
		k.save_height=0.15
		k.animate(0,0)
		check(k.rig.position.y< -0.2 and (k.rig.basis*Vector3.UP).x>0,"low save toward world right")
		k.animate(0.4,0)
		check(is_zero_approx(k.rig.position.x),"keeper returns after dive")
	var old_pos:Vector3=other.position
	other.position=runner.position+Vector3.RIGHT
	check(match_scene.support_space(runner).x<0,"support runner separates from teammate")
	other.position=old_pos
	var goalie=match_scene.players[21]
	var entry:Vector3=match_scene.forecast_crossing(Vector3(0,1,-42.5),Vector3(2,5,-20),-52.5)
	check(absf(entry.x-1.0)<0.01 and entry.y>1.9,"gravity crossing forecast")
	goalie.dive_time=0.18
	goalie.jump_height=0.28
	goalie.glove_side=1.0
	goalie.save_height=2.23
	check(match_scene.glove_contact(goalie,goalie.position+Vector3(1.32,2.23,-0.2),Vector3(0,0,-30),0.0167),"high glove segment")
	check(not match_scene.glove_contact(goalie,goalie.position+Vector3(2.2,2.23,-0.2),Vector3(0,0,-30),0.0167),"wide shot beats reach")
	goalie.dive_time=0
	goalie.jump_height=0
	var events:=Career.events()
	events.seconds=30
	var base_grade:=Career.rating(events,"ST",0)
	events.key_passes=1
	events.on_target=1
	check(Career.rating(events,"ST",0)>base_grade,"key pass and accurate shot rating")
	var earned:={"training":{},"message":""}
	Career.reward_form(earned,{"pass_completed":7})
	check(earned.training.get("pass",0)==1,"performance growth")
	var hud = match_scene.controls
	check(hud.swipe(Vector2(60,-65),false)=="AŞIRT","chip diagonal")
	check(hud.swipe(Vector2.DOWN*60,false)=="PLASE" and hud.swipe(Vector2.UP*60,false)=="GÜÇ" and hud.swipe(Vector2.LEFT*60,false)=="DIŞ","three shot gestures")
	check(hud.swipe(Vector2.DOWN*60,true)=="SERT" and hud.swipe(Vector2.UP*60,true)=="YÜKSEK","cross gestures")
	check(match_scene.shot_direction(Vector3.RIGHT).is_equal_approx(Vector3.RIGHT),"outside cone no assist")
	check(match_scene.sounds.voices.crowd.stream.get_length()>30,"long crowd ambience")
	hud.touch(0,hud.size*Vector2(0.15,0.77),true)
	hud.touch(1,hud.btns["DEPAR"]*hud.size,true)
	check(hud.stick_id==0 and hud.sprint,"simultaneous sprint and movement")
	hud.touch(1,Vector2.ZERO,false)
	check(hud.stick_id==0 and not hud.sprint,"independent touch release")
	hud.touch(0,Vector2.ZERO,false)
	check(hud.stick_id==-1,"joystick released")
	hud.touch(2,hud.btns["ŞUT"]*hud.size,true)
	hud._process(0.4)
	check(hud.shot_finger==2 and hud.shot_hold>0.4,"shot charge")
	hud.touch(2,hud.btns["ŞUT"]*hud.size,false)
	check(hud.actions.has("ŞUT") and hud.shot_power>0.4,"shot release")
	hud.actions.clear()
	var target: Vector3 = match_scene.pass_target(match_scene.user,true)
	check(absf(target.x)<=34 and absf(target.z)<=52.5,"through pass stays in pitch")
	match_scene.ball.position = match_scene.user.position+Vector3(0,0.25,-0.8)
	match_scene.cooldown = 0.0
	check(match_scene.kick(match_scene.user,Vector3(0,0,-31),19,2.6),"shot accepted")
	check(not match_scene.kick(match_scene.user,Vector3(0,0,-31),19,2.6),"kick cooldown")
	check(match_scene.user.kick_time>0.0,"kick animation")
	check(match_scene.carrier==null,"release possession on shot")
	match_scene.user.position=Vector3(0,0,5)
	match_scene.ball.position=Vector3(0,0.12,3.45)
	match_scene.carrier=match_scene.user
	match_scene.cooldown=0.05
	match_scene.queue_user_kick("ŞUT",Vector3.FORWARD,0.6)
	check(match_scene.queued_action=="ŞUT","shot buffers during short cooldown")
	match_scene.cooldown=0
	match_scene.try_queued_kick(0.08)
	check(match_scene.queued_action=="ŞUT","no remote kick while ball outside foot reach")
	match_scene.ball.position=match_scene.user.position+Vector3(0,0.12,-0.82)
	match_scene.try_queued_kick(0.08)
	for frame in range(6): match_scene.advance_kick_windup()
	check(match_scene.queued_action=="" and match_scene.match_shots[0]==1,"dribbling carrier can release delayed shot")
	match_scene.user.position=Vector3(0,0,1)
	match_scene.reset_ball(Vector3(0,0.12,0.3))
	match_scene.cooldown=0
	match_scene.ball.position = match_scene.user.position+Vector3(0,1.5,-0.5)
	check(not match_scene.kick(match_scene.user,Vector3(0,0,-31),19,2.6),"reject unreachable high ball")
	match_scene.ball.position = match_scene.user.position+Vector3(0,0.12,-0.5)
	match_scene.ball.linear_velocity = Vector3.ZERO
	match_scene.touch_delay=0
	match_scene.update_carrier(0.016)
	check(match_scene.carrier==match_scene.user,"near-ball possession")
	match_scene.ball.position = match_scene.user.position+Vector3(0,0.12,-4)
	match_scene.update_carrier(0.016)
	check(match_scene.carrier==null,"possession breaks beyond reach")
	match_scene.ball.position = Vector3(0,0.25,-53)
	match_scene._physics_process(0.016)
	check(match_scene.score[0]==1,"goal counted")
	var m=match_scene
	m.resume_play(7)
	m.ball.position=Vector3(0,0.12,0)
	m.players[11].position=Vector3(4,0,0)
	check(not m.safe_lane(m.user,Vector3(8,0,0)),"blocked pass")
	m.players[11].position=Vector3(4,0,-6)
	check(m.safe_lane(m.user,Vector3(8,0,0)),"open pass")
	var keeper=m.players[10]
	keeper.position=Vector3(0,0,29)
	m.ball.position=Vector3(0.4,1.2,28.8)
	m.ball.linear_velocity=Vector3(0,0,19)
	m.touch_delay=0
	m.keeper_step(keeper,-1,0.016)
	check(m.saves==1 and keeper.save_time>0,"keeper parry")
	m.reset_ball(Vector3(0,0.12,0))
	m.carrier=m.players[1]
	m.controls.actions.append("PAS")
	m.players[1].position=Vector3(0,0,0.3)
	m._physics_process(0.016)
	check(m.request>0,"delayed pass request")
	m.reset_ball(Vector3(0,0.12,0))
	check(m.request==0,"cancel on restart")
	m.user.position=Vector3(0,0,0.7)
	m.ball.position=Vector3(0,0.12,0)
	var receive_player=m.players[2]
	receive_player.position=Vector3(0,0,-9)
	receive_player.velocity=Vector3.ZERO
	m.carrier=m.user
	m.cooldown=0
	check(m.kick(m.user,receive_player.position,12,0.12,0,"pass") and m.intended_receiver==receive_player,"pass retains explicit intended recipient")
	m.ball.position=receive_player.position+Vector3(0,0.12,1.12)
	m.ball.linear_velocity=Vector3(0,0,-17)
	m.update_carrier(0.16)
	check(m.carrier==receive_player and m.match_pass_completed[0]>=1,"receiver cushions realistic incoming pass")
	m.reset_ball(Vector3(0,0.12,0))
	m.user.position=Vector3(0,0,0.7)
	m.ball.position=Vector3(0,0.12,0)
	m.cooldown=0
	var intended=m.players[3]
	intended.position=Vector3(0,0,-5)
	intended.velocity=Vector3.ZERO
	receive_player.position=Vector3(0,0,-12)
	check(m.kick(m.user,receive_player.position,12,0.12,0,"pass",intended) and m.intended_receiver==intended,"explicit receiver survives nearby teammate")
	check(m.pass_speed(35)>m.pass_speed(10) and m.pass_speed(35)<=23,"distance-aware pass pace")
	m.reset_ball(Vector3(0,0.12,0))
	# Defense controls must explicitly win the ball; holding pressure does not kick.
	var defender=m.players[11]
	m.user.position=Vector3(0,0,8)
	m.user.facing=Vector3.FORWARD
	m.user.clear_tackle()
	defender.position=Vector3(0,0,6.7)
	defender.facing=Vector3.BACK
	m.ball.position=Vector3(0,0.12,7.3)
	m.carrier=defender
	m.held_time=0.1
	check(hud.action_for("PAS")=="BASKI" and hud.action_for("ŞUT")=="MÜDAHALE" and hud.action_for("ARA PAS")=="KAY","defensive touch labels")
	hud.touch(15,hud.btns["PAS"]*hud.size,true)
	check(hud.pressing() and hud.actions.is_empty(),"hold pressure without accidental pass")
	check(m.press_direction(Vector3.ZERO).length()<=1.0,"pressure assistance bounded")
	hud.touch(15,Vector2.ZERO,false)
	check(not hud.pressing(),"release pressure")
	m.update_carrier(0.016)
	check(m.carrier==defender,"no automatic user tackle")
	check(m.begin_user_tackle(false,Vector3.FORWARD) and m.carrier==m.user,"standing ball-first tackle")
	check(hud.action_for("PAS")=="PAS" and hud.action_for("ŞUT")=="ŞUT","attack controls restored")
	check(not m.begin_user_tackle(false,Vector3.FORWARD),"no tackle while possessing ball")
	m.user.clear_tackle()
	m.user.position=Vector3(0,0,8)
	m.ball.position=Vector3(0,0.12,6.7)
	m.carrier=defender
	defender.position=Vector3(0,0,6.1)
	check(m.begin_user_tackle(true,Vector3.FORWARD) and m.user.slide_time>0,"slide starts")
	m.user.position.z=7.5
	check(m.resolve_user_tackle(true,Vector3.FORWARD) and m.carrier==null and m.user.slide_resolved,"slide ball-first intervention")
	check(not m.resolve_user_tackle(true,Vector3.FORWARD),"slide contact resolves once")
	m.user.clear_tackle()
	m.user.position=Vector3(0,0,8)
	defender.position=Vector3(0,0,7.32)
	defender.facing=Vector3.FORWARD
	m.ball.position=Vector3(0,0.12,6.7)
	m.carrier=defender
	check(m.begin_user_tackle(true,Vector3.FORWARD),"rear slide starts")
	m.resolve_user_tackle(true,Vector3.FORWARD)
	check(m.restart=="Serbest vuruş" and m.taker.team==1,"rear contact without ball is foul")
	m.resume_play(7)
	m.reset_ball(Vector3(0,0.12,0))
	check(m.referee!=null and not m.players.has(m.referee),"neutral referee")
	m.players[1].position=Vector3(0,0,-48)
	m.snapshot(m.user)
	check(m.flagged.has(m.players[1]),"beyond second last defender")
	m.players[1].position.z=3
	check(m.flagged.has(m.players[1]),"snapshot retained")
	m.snapshot(m.user)
	check(not m.flagged.has(m.players[1]),"own half exempt")
	for test in [[Vector3(34.3,0.12,2),0,"Taç",1],[Vector3(6,0.12,-53),1,"Korner",0],[Vector3(6,0.12,-53),0,"Aut",1],[Vector3(0,3,53),0,"Korner",1]]:
		m.last_touch=test[1]
		m.ball.position=test[0]
		m.boundary()
		check(m.restart==test[2] and m.taker.team==test[3],test[2]+" ownership")
		m.resume_play(7.0)
		check(not m.ball.freeze and m.cooldown>0,"restart released")
	m.user.position=Vector3(0,0,-36.1)
	m.foul(m.user)
	check(m.restart=="Penaltı" and m.spot.z==-41.5,"penalty spot")
	m.resume_play(7)
	m.user.position=Vector3(0,0,-35.9)
	m.foul(m.user)
	check(m.restart=="Serbest vuruş","outside box")
	m.resume_play(7)
	m.clock=120
	m._physics_process(0.016)
	check(m.half and m.restart=="Santra" and m.taker.team==1,"second half")
	hud.size=Vector2(1280,576)
	hud.layout()
	for k in hud.btns:
		var center:Vector2=hud.btns[k]*hud.size
		check(Rect2(Vector2(56,56),hud.size-Vector2(112,112)).has_point(center),"20:9 "+k)
	hud.touch(7,Vector2(120,420),true)
	hud.touch(8,hud.btns["DEPAR"]*hud.size,true)
	hud.touch(9,hud.camera_button().get_center(),true)
	check(hud.mode==1 and hud.sprint and hud.stick_id==7,"camera during sprint")
	hud.clear_input()
	check(not hud.sprint and hud.stick_id==-1,"focus loss")
	for mode in range(3):
		hud.mode=mode
		m.camera_step(0.016)
		check(m.camera.is_position_in_frustum(m.user.position+Vector3.UP),"camera framing "+str(mode))
		check(hud.radar_point(Vector3.ZERO).is_equal_approx(hud.radar_rect().get_center()),"radar center "+str(mode))
	check(m.find_children("*","MultiMeshInstance3D",false,false).size()>=4,"pitch batches")
	var menu=load("res://scripts/entry.gd")
	check(menu.slot_path(Profile.FILE,1)==Profile.FILE and menu.slot_path(Career.FILE,1)==Career.FILE,"original save paths retained")
	check(menu.slot_path(Profile.FILE,2)!=menu.slot_path(Profile.FILE,3),"separate profiles")
	var temp_profile:="user://smoke_slot9_profile.json"
	var temp_state:="user://smoke_slot9_state.json"
	var scratch:=Profile.defaults()
	scratch.first="Test"
	scratch.last="Slot"
	check(Profile.save(scratch,temp_profile) and Career.save({},temp_state),"temporary slot created")
	check(menu.erase_slot(temp_profile,temp_state) and not FileAccess.file_exists(temp_profile) and not FileAccess.file_exists(temp_state),"slot reset removes both files")
	m.back_request()
	check(paused and m.exit_dialog.visible,"back pauses match")
	m.back_request()
	check(not paused,"cancel back resumes play")
	for team in [0,1]:
		var z:= -1 if team==0 else 1
		for kind in ["Serbest vuruş","Korner","Taç","Penaltı","Aut"]:
			var place:Vector3={"Serbest vuruş":Vector3(4,0,30*z),"Korner":Vector3(33.9,0,52.4*z),"Taç":Vector3(-34,0,12*z),"Penaltı":Vector3(0,0,41.5*z),"Aut":Vector3(0,0,-47*z)}[kind]
			m.stop_play(kind,team,place)
			m.resume_play(0.01)
			check((m.camera.position-m.taker.position).dot(m.restart_dir)<-6 and m.camera.is_position_in_frustum(m.spot),"behind taker "+kind+str(team))
			var wall:=0
			var spaced:=true
			for player in m.players:
				for teammate9 in m.players:
					if teammate9!=player and teammate9.position.distance_to(player.position)<0.78: spaced=false
				if player.team!=team and absf(player.position.distance_to(place)-9.4)<0.16: wall+=1
			check(spaced,"restart spacing "+kind+str(team))
			if kind=="Serbest vuruş": check(wall>=4,"defensive wall")
	match_scene.queue_free()
	await process_frame
	var profile:=Profile.defaults()
	check(Profile.clean({"height":500,"weight":-3,"role":"bad"}).height==200,"profile range validation")
	check(not Profile.save(profile,"user://profile_test_06.json"),"reject empty name")
	profile.merge({"first":"Ada","last":"Örnek","country":"Türkiye","age":17,"height":192,"weight":86,"role":"CB","number":7,"foot":"Sol","hair":2,"skin":3,"face":1,"speed":75,"defense":74},true)
	var path:="user://profile_test_06.json"
	check(Profile.save(profile,path),"save local profile")
	var stored:=Profile.load_saved(path)
	check(stored==profile,"unicode profile round trip")
	profile["number"]=11
	check(Profile.save(profile,path) and Profile.load_saved(path).number==11,"replace local profile")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(Profile.load_saved(path).is_empty(),"missing profile recovery")
	check(Profile.rating(profile)>=35 and Profile.rating(profile)<=75,"position rating bounds")
	var creator=load("res://creator.tscn").instantiate()
	root.add_child(creator)
	await process_frame
	check(creator.fields.size()==15 and creator.fields.has("weak_foot") and creator.fields.has("beard") and not creator.fields.has("speed"),"creator fields")
	check(creator.preview.own_world_3d and is_instance_valid(creator.avatar),"live preview world")
	creator.data=profile.duplicate()
	creator.rebuild()
	check(creator.avatar.jersey_number==11 and creator.avatar.kick_leg==0,"preview picks number and foot")
	check(is_equal_approx(creator.avatar.rig.scale.y,192.0/178),"preview stature")
	creator.fresh=true
	creator.data.first="Deniz"
	creator.data.last="Test"
	creator.start_match()
	check(creator.playing and creator.ball.visible,"new player enters juggling")
	for attempt in 10:
		for frame in 150:
			if creator.attempts!=attempt: break
			creator._process(1.0/60)
			if creator.playing and creator.ready_touch() and attempt<6: creator.start_match()
	check(not creator.playing and creator.hits==6 and creator.data.dribble==54 and creator.data.pass==52,"six successful timed touches set skills")
	for frame in 24: creator._process(1.0/60)
	creator.start_match()
	for n in 10:
		if n==5:
			check(creator.drill==2 and not creator.playing,"shot waits for its own explicit start")
			for frame in 24: creator._process(1.0/60)
			creator.start_match()
		creator.cursor.position.x=creator.gate.position.x if n<5 else 5.0
		creator.start_match()
		for frame in 45: creator._process(1.0/60)
	check(creator.drill==3 and creator.accuracy==[5,0] and creator.data.pass==65 and creator.data.shot==42,"pass and shooting grades independent")
	creator.queue_free()
	await process_frame
	Profile.current=profile
	var custom=load("res://main.tscn").instantiate()
	root.add_child(custom)
	await physics_frame
	custom.set_physics_process(false)
	check(custom.players.size()==22 and custom.user==custom.players[7],"chosen role in 11v11")
	check(custom.user.identity.first=="Ada" and custom.user.jersey_number==11,"saved profile in match")
	check(custom.user.kick_leg==0 and custom.user.skill("speed")>1.1,"foot and skill")
	check(custom.user.get_child(0).shape.height>1.9 and custom.user.rig.scale.y>1.07,"match body and collider")
	var numbers:=[]
	for i in range(11):
		numbers.append(custom.players[i].jersey_number)
	check(numbers.count(11)==1,"unique jersey numbers")
	custom.user.begin_kick(0.8)
	custom.user.animate(0.05,0)
	check(custom.user.knees[0].rotation.x<0,"left foot kick animation")
	custom.queue_free()
	await process_frame
	profile.role="GK"
	Profile.current=profile
	var keeper_match=load("res://main.tscn").instantiate()
	root.add_child(keeper_match)
	await physics_frame
	check(keeper_match.user==keeper_match.players[10] and keeper_match.user.is_keeper,"goalkeeper role")
	keeper_match.queue_free()
	Profile.current={}
	await process_frame
	# Career tests use an isolated save file, never overwrite the real slot.
	Career.save_path="user://career_test_07.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.save_path))
	Career.current={}
	Career.session={}
	Career.ensure()
	check(Career.current.stage=="academy" and Career.current.trust==45,"career initial academy")
	check(not Career.begin(),"academy must be selected")
	check(Career.choose("marmara"),"academy selected and saved")
	check(Career.begin() and Career.session.kind=="trial","playable trial session")
	check(not Career.begin(),"one active fixture")
	var good:=Career.events()
	good.merge({"seconds":240.0,"pass_attempts":9,"pass_completed":8,"goals":1,"shots":3,"recoveries":3,"assists":1},true)
	check(Career.finish(good,"ST",[2,0]),"record first trial")
	check(Career.current.trial_count==1 and Career.current.stage=="academy","two trials required")
	check(not Career.finish(good,"ST",[2,0]),"no repeated result")
	check(Career.begin() and Career.finish(good,"ST",[2,0]),"record second trial")
	check(Career.current.stage=="offer" and not Career.begin(),"contract offer blocks fixture")
	check(Career.sign_offer() and Career.current.stage=="professional","sign professional contract")
	check(Career.current.contract.salary==12500 and Career.current.contract.seasons==1,"contract terms")
	check(Career.current.league.round==0 and Career.current.league.table.size()==8,"professional contract initializes eight-team league")
	check(Career.selection(Career.current)=="starter","high trust starts")
	# Progression derives from real match events and persists in the same career slot.
	check(Career.current.level>=2 and Career.current.skill_points>=2,"meaningful matches earn skill points")
	var old_speed:int=profile.speed
	var old_points:int=Career.current.skill_points
	var old_value:int=Career.effective_profile(profile).speed
	var cost:=Career.training_cost(profile,"speed")
	check(Career.train(profile,"speed"),"spend earned points")
	check(Career.current.skill_points==old_points-cost and Career.effective_profile(profile).speed==old_value+1,"training changes effective match attribute")
	check(profile.speed==old_speed,"training does not overwrite base profile")
	check(not Career.train(profile,"invalid"),"invalid training rejected")
	var old_schema:=Career.current.duplicate(true)
	for key in ["level","xp","skill_points","training"]:
		old_schema.erase(key)
	var migration_path:="user://career_migration_08.json"
	check(Career.save(old_schema,migration_path),"write legacy career fixture")
	var migrated:=Career.load_saved(migration_path)
	check(migrated.level==1 and migrated.xp==0 and migrated.skill_points==0 and migrated.stage=="professional","legacy career migrates without losing contract")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(migration_path))
	var cap_state:=Career.fresh()
	cap_state.training={"speed":64}
	check(Career.effective_profile(profile,cap_state).speed==99 and Career.training_cost(profile,"speed",cap_state)==0,"attribute cap")
	check(Career.awarded_xp(Career.events(),9.0)==0,"idle match grants no XP")
	var bad:=Career.events()
	bad.seconds=240
	var failed:=Career.fresh()
	failed.club="liman"
	failed=Career.apply_result(failed,"trial",bad,"ST",[0,4])
	failed=Career.apply_result(failed,"trial",bad,"ST",[0,4])
	check(failed.stage=="academy" and failed.trial_count==0,"failed trial requires retry")
	check(Career.rating(good,"ST",1)>Career.rating(bad,"ST",-1),"rating rewards performance")
	var defense:=Career.events()
	defense.seconds=240
	defense.recoveries=3
	check(Career.rating(defense,"CB",0)>Career.rating(defense,"ST",0),"role weighted defense")
	profile.role="ST"
	Profile.current=profile
	var next:=Career.current.duplicate(true)
	next.trust=50
	check(Career.persist(next) and Career.selection(next)=="bench","trust selects bench")
	check(Career.begin() and Career.session.kind=="bench","bench session")
	check(Career.session.has("opponent") and Career.session.week==1,"live fixture selects actual opponent")
	check(not Career.train(profile,"speed"),"no training during active fixture")
	var bench=load("res://main.tscn").instantiate()
	root.add_child(bench)
	await physics_frame
	bench.set_physics_process(false)
	check(not bench.on_field and bench.players.size()==22 and not bench.players.has(bench.user),"bench preserves 11v11")
	check(bench.user.identity.speed==old_value+1,"trained attributes applied in actual career scene")
	var sub=bench.substitute
	var ticks:=Engine.physics_ticks_per_second
	bench.speed_button.pressed.emit()
	bench.speed_button.pressed.emit()
	check(Engine.time_scale==4 and Engine.physics_ticks_per_second==ticks*4,"bench speed preserves physics step")
	bench.enter_from_bench()
	check(Engine.time_scale==1 and Engine.physics_ticks_per_second==ticks and not bench.speed_button.visible,"normal speed at substitution")
	check(bench.on_field and bench.players.size()==22 and bench.players.has(bench.user) and not bench.players.has(sub),"real player substitution")
	bench.record_kick(bench.user,"pass")
	bench.carrier=bench.players[1]
	bench.record_control(null)
	check(bench.career_stats.pass_attempts==1 and bench.career_stats.pass_completed==1,"actual pass tracked")
	bench.record_kick(bench.players[1],"shot")
	bench.ball.position=Vector3(0,0.25,-53)
	bench.boundary()
	check(bench.career_stats.assists==1,"actual assist tracked")
	bench.record_kick(bench.user,"shot")
	bench.ball.position=Vector3(0,0.25,-53)
	bench.boundary()
	check(bench.career_stats.goals==1 and bench.career_stats.shots==1,"actual goal and shot tracked")
	bench.career_stats.seconds=160
	bench.complete_career()
	check(bench.result_saved and Career.current.matches==1 and Career.current.sub_apps==1,"bench result counted once")
	check(Career.current.league.round==1 and Career.current.league.table[Career.current.club].points==3 and Career.current.league.table[Career.current.club].gf==2,"played match feeds real standings")
	check(Career.current.league.history[0].size()==4,"other fixtures filled once")
	bench.complete_career()
	check(Career.current.matches==1 and Career.current.league.round==1,"finish idempotent")
	bench.queue_free()
	await process_frame
	var resume:=Career.load_saved(Career.save_path)
	check(resume.stage=="professional" and resume.contract.salary==12500 and resume.goals==1,"career save survives reload")
	check(resume.training.speed==1 and resume.level>=2,"training and experience survive reload")
	var low:=resume.duplicate(true)
	low.trust=20
	check(Career.selection(low)=="reserve","low trust reserve")
	var recovered:=Career.apply_result(low,"reserve",good,"ST",[3,0])
	check(recovered.trust>20 and recovered.matches==low.matches,"reserve performance affects trust only")
	check(recovered.league.round==low.league.round,"reserve does not advance senior league")
	Career.persist(resume)
	var hub=load("res://career.tscn").instantiate()
	root.add_child(hub)
	await process_frame
	check(is_instance_valid(hub.content) and hub.content.get_child_count()>=3,"career hub renders")
	var scroller:ScrollContainer=hub.content.get_parent()
	check(hub.content.get_child(1).get_child(0).mouse_filter==Control.MOUSE_FILTER_PASS,"panel forwards drags to scroll view")
	scroller.scroll_vertical=250
	var up_button:Button=hub.get_child(2)
	up_button.pressed.emit()
	check(scroller.scroll_vertical==0,"jump to top")
	hub.queue_free()
	await process_frame
	check(Career.begin(),"next career fixture")
	var trust_before:int=Career.current.trust
	var xp_before:int=Career.current.xp
	check(Career.abandon() and Career.current.trust==trust_before-3,"abandon no result")
	check(Career.current.xp==xp_before,"abandon grants no XP")
	check(Career.current.league.round==resume.league.round,"abandoned match not entered in standings")
	var league:=League.fresh("marmara")
	var seen:Dictionary={}
	var all_rounds_valid:=true
	for week in range(League.WEEKS):
		var games:=League.fixtures("marmara",week)
		var seen_week:Dictionary={}
		for f in games:
			var pairing:String=f.home+":"+f.away
			if seen.has(pairing) or seen_week.has(f.home) or seen_week.has(f.away):
				all_rounds_valid=false
			seen[pairing]=true
			seen_week[f.home]=true
			seen_week[f.away]=true
		all_rounds_valid=all_rounds_valid and seen_week.size()==8
		league=League.advance(league,"marmara",[2,0])
	check(all_rounds_valid and seen.size()==56,"14 unique home-away weeks")
	check(league.finished and League.next_fixture(league,"marmara").is_empty(),"season completes after 14 fixtures")
	check(league.table.marmara.played==14 and league.table.marmara.points==42 and league.table.marmara.gf==28,"actual user scores preserved through season")
	check(League.standings(league)[0].id=="marmara","league sorted by points")
	var restored:=League.restore(league,"marmara")
	check(restored.table==league.table and restored.round==14,"history exactly reconstructs table")
	var sums_ok:=true
	var gf:=0
	var ga:=0
	for row in League.standings(league):
		gf+=int(row.gf)
		ga+=int(row.ga)
		sums_ok=sums_ok and row.played==14 and row.wins+row.draws+row.losses==14 and row.points==3*row.wins+row.draws
	check(sums_ok and gf==ga,"standings invariant")
	var season_state:=Career.current.duplicate(true)
	season_state.league=league
	check(Career.persist(season_state) and not Career.begin(),"completed season blocks extra fixture")
	check(Career.new_season() and Career.current.league.season==2 and Career.current.league.round==0 and Career.current.previous_season.rank==1,"new season preserves previous finish")
	# Contract window and in-game earnings follow the actual senior fixture result.
	var payment_state:=Career.current.duplicate(true)
	payment_state.wallet=0
	payment_state.earnings=0
	payment_state.contract={"salary":12000,"seasons":1,"club":payment_state.club}
	for week in range(14):
		payment_state=Career.apply_result(payment_state,"starter",good,"ST",[2,0])
	check(payment_state.league.finished and payment_state.wallet==42000+14*480,"three monthly salaries and prorated final wages plus earned win bonuses")
	check(payment_state.last.wages==6000 and payment_state.last.bonus==480,"last match financial breakdown")
	var reserve_wallet:=Career.apply_result(payment_state,"reserve",good,"ST",[2,0])
	check(reserve_wallet.wallet==payment_state.wallet,"reserve match does not pay twice")
	payment_state.trust=85
	payment_state.season_form={"matches":14,"rating_sum":105.0,"goals":10,"assists":5}
	var elite:=profile.duplicate(true)
	for key in Profile.STATS:
		elite[key]=75
	check(Career.persist(payment_state),"store completed transfer window")
	Profile.current=elite
	var market_hub=load("res://career.tscn").instantiate()
	root.add_child(market_hub)
	await process_frame
	var has_counter:=false
	for control in market_hub.find_children("*","Button",true,false):
		if control.text=="%10 daha iste":
			has_counter=true
	check(has_counter,"transfer offers render actual negotiation buttons")
	market_hub.queue_free()
	await process_frame
	check(Career.market_value(elite,payment_state)>50000,"performance-based market value")
	var market:=Career.offers(elite,payment_state)
	var chosen:Dictionary={}
	var decline:Dictionary={}
	for offer in market:
		if offer.club=="zirve": chosen=offer
		if offer.club=="birlik": decline=offer
	check(not chosen.is_empty() and not decline.is_empty(),"strong season unlocks higher club offers")
	check(not Career.accept_contract(elite,"bogus"),"cannot accept fabricated offer")
	var old_salary:int=chosen.get("salary",0)
	check(Career.negotiate(elite,chosen.id),"negotiate transfer once")
	check(not Career.negotiate(elite,chosen.id),"counteroffer cannot be repeated")
	var negotiated:Dictionary={}
	for offer in Career.offers(elite,Career.current):
		if offer.id==chosen.id: negotiated=offer
	check(negotiated.salary>old_salary and negotiated.counter_accepted,"good performance improves offer salary")
	check(Career.decline_transfer(elite,decline.id),"reject alternative")
	check(not Career.accept_contract(elite,decline.id),"rejected offer unavailable")
	var before_transfer:=Career.current.duplicate(true)
	check(Career.accept_contract(elite,chosen.id),"accept genuine transfer")
	check(Career.current.club=="zirve" and Career.current.league.round==0 and Career.current.league.season==before_transfer.league.season+1,"transfer starts club season")
	check(Career.current.matches==before_transfer.matches and Career.current.level==before_transfer.level,"transfer preserves career progression")
	check(Career.current.wallet==before_transfer.wallet+negotiated.bonus and Career.current.transfers.size()==1,"signing bonus and transfer history recorded")
	check(not Career.accept_contract(elite,chosen.id),"cannot accept offer twice")
	var transfer_save:=Career.load_saved(Career.save_path)
	check(transfer_save.club=="zirve" and transfer_save.contract.salary==negotiated.salary and transfer_save.wallet==Career.current.wallet,"contract and wallet survive reload")
	check(Career.offers(elite,transfer_save).is_empty(),"no mid-season transfer offers")
	check(Career.competition_fixture("club_cup",elite,Career.current).is_empty(),"cup locked before league week two")
	var comp_state:=Career.current.duplicate(true)
	for week in range(4):
		comp_state.league=League.advance(comp_state.league,comp_state.club,[1,0])
	comp_state.trust=85
	comp_state.season_form={"matches":4,"rating_sum":30.0,"goals":4,"assists":2}
	check(Career.persist(comp_state),"competition fixture season setup")
	var inactive:=comp_state.duplicate(true)
	inactive.trust=30
	check(Career.competition_fixture("national",elite,inactive).is_empty(),"national invitation requires selection threshold")
	check(not Career.competition_fixture("national",elite,Career.current).is_empty(),"national invitation from form and rating")
	var before_national:=Career.current.duplicate(true)
	check(Career.begin_competition("national",elite),"national match session")
	check(Career.session.country=="Türkiye","national selection uses player's nationality")
	check(Career.abandon() and Career.current.national_caps==0 and Career.current.trust==before_national.trust,"abandoned national match has no result or club penalty")
	check(Career.begin_competition("national",elite),"national fixture retry")
	Profile.current=elite
	var national_match=load("res://main.tscn").instantiate()
	root.add_child(national_match)
	await physics_frame
	national_match.set_physics_process(false)
	check(national_match.match_kind=="national" and national_match.players.size()==22 and national_match.on_field,"actual playable national scene")
	check(national_match.user.shirt==Color("#b53238"),"national team kit applied")
	national_match.career_stats=good.duplicate(true)
	national_match.score=[2,0]
	national_match.complete_career()
	check(national_match.result_saved and Career.current.national_caps==1,"national result saved from actual scene")
	check(Career.current.matches==before_national.matches and Career.current.league.round==4,"national game does not advance club league")
	national_match.queue_free()
	await process_frame
	check(not Career.begin_competition("national",elite),"next national round waits for week eight")
	check(Career.begin_competition("club_cup",elite) and Career.finish(good,"ST",[2,0]),"club cup result recorded")
	check(Career.current.club_cup.round==1 and Career.current.league.round==4,"club cup retains league fixture")
	var late:=Career.current.duplicate(true)
	for week in range(4,12):
		late.league=League.advance(late.league,late.club,[1,0])
	check(Career.persist(late),"advance fixture calendar for finals")
	for kind in ["club_cup","national"]:
		for j in range(2):
			check(Career.begin_competition(kind,elite) and Career.finish(good,"ST",[2,0]),kind+" knockout round")
	check(Career.current.club_cup.status=="champion" and Career.current.national.status=="champion","both cups won")
	check(Career.current.national_caps==3 and Career.current.national_goals==3,"national career counts separate")
	var trophies: Array=Career.current.trophies
	var kinds:Array=[]
	for award in trophies:
		kinds.append(award.kind)
	check(kinds.has("club_cup") and kinds.has("national") and kinds.has("league"),"actual trophies awarded")
	check(not Career.begin_competition("club_cup",elite) and not Career.begin_competition("national",elite),"completed tournaments cannot be replayed")
	check(Career.apply_result(Career.current,"national",good,"ST",[5,0])==Career.current,"invalid replay cannot award XP")
	var draw_a:=Competitions.result(Competitions.fresh(1),[1,1],"marmara","hisar")
	var draw_b:=Competitions.result(Competitions.fresh(1),[1,1],"marmara","hisar")
	check(draw_a==draw_b and draw_a.history[0].penalties.size()==2,"draw resolves deterministic simulated penalties")
	var competition_reload:=Career.load_saved(Career.save_path)
	check(competition_reload.national_caps==3 and competition_reload.trophies.size()==trophies.size(),"national and trophies persist")
	var cups_hub=load("res://career.tscn").instantiate()
	root.add_child(cups_hub)
	await process_frame
	var found_awards:=false
	for control in cups_hub.find_children("*","Label",true,false):
		if control.text.begins_with("Ödül ve kupalar"):
			found_awards=true
	check(found_awards,"competition UI renders awards")
	cups_hub.queue_free()
	await process_frame

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.save_path))
	Career.current={}
	Career.session={}
	Career.save_path=Career.FILE
	Profile.current={}
	print("Failures: ",failures)
	quit(1 if failures else 0)
