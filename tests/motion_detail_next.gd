extends SceneTree
const Player=preload("res://scripts/player.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Motion=preload("res://scripts/athlete_motion_detail.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MOTION_DETAIL ",label)
	else:
		failures+=1
		push_error("FAIL MOTION_DETAIL "+label)

func actual_contact(p:CharacterBody3D,foot:int,style:String)->void:
	p.clear_tackle()
	p.position=Vector3.ZERO
	p.rig.rotation.y=0.0
	p.facing=Vector3.FORWARD
	p.set_contact_foot(foot)
	var point:=Vector3(float(2*foot-1)*0.13,0.12,-0.52)
	var before:int=p.anim_bridge.contacts
	p.begin_kick(0.65,0.52,"shot",style,false,point,Vector3.FORWARD)
	var sk:Skeleton3D=p.athlete_skeleton
	sk.force_update_all_bone_transforms()
	var contact:Vector3=sk.to_global(sk.get_bone_global_pose(p.joint_bones[foot*6+2])*p.impact_surface_local)
	var gap:=absf(contact.distance_to(point)-0.11)
	check(p.anim_bridge.contacts==before+1 and p.impact_leg==foot and gap<0.045 and p.impact_surface_local==Motion.kick_surface(style,foot),"%s foot=%d weighted surface gap=%.4f m"%[style,foot,gap])
	check(p.position==Vector3.ZERO and p.kick_leg==1,"impact never moves collision body or changes dominant foot")
	for i in 60: p.animate(1.0/120.0,0.0,Vector3.ZERO)
	check(p.anim_bridge.contacts==before+1,"follow-through has no extra contact")

func live_shot(m:Node3D,p:CharacterBody3D,aim_x:float)->void:
	for i in m.players.size():
		var q:CharacterBody3D=m.players[i]
		q.position=Vector3(24.0 if i%2==0 else -24.0,0.0,i*1.1)
		q.velocity=Vector3.ZERO
		q.clear_tackle()
	m.restart=""
	m.finished=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.controls.clear_input()
	p.position=Vector3(0,0,-47)
	p.facing=Vector3.FORWARD
	p.velocity=Vector3.ZERO
	m.reset_ball(p.position+p.facing*0.63+Vector3.UP*0.14)
	m.ball.freeze=false
	m.cooldown=0.0
	m.carrier=p
	m.camera.position=p.position+Vector3(0,5,8)
	m.camera.look_at(p.position+Vector3.UP)
	check(m.kick(p,Vector3(aim_x,0,-53),22.0,0.0,0.0,"shot"),"real physical shot accepted")
	for i in 80:
		await physics_frame
		if m.ball.position.z<-52.5-m.Football.RADIUS:
			m.boundary()
			break

func run()->void:
	Profile.current=Profile.defaults()
	Career.session={}
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false,9,{"foot":"Sağ"})
	for foot in [0,1]:
		for style in ["NORMAL","PLASE","DIŞ"]: actual_contact(p,foot,style)
	check(Motion.kick_surface("PLASE",1).x<0 and Motion.kick_surface("DIŞ",1).x>0,"medial and lateral surface are distinct")
	p.clear_tackle()
	p.velocity=Vector3.FORWARD*3
	for i in 30: p.animate(1.0/60.0,3.0,p.velocity)
	check(not p.athlete_skeleton.get_bone_pose_rotation(p.joint_bones[5]).is_equal_approx(Quaternion.IDENTITY),"actual hand bone follows run motion")
	check(absf(Motion.breath(0.3,0.0,0.0))>absf(Motion.breath(0.3,1.0,0.0)) and Motion.breath(0.3,0.0,4.0)==0.0,"fatigue-dependent quiet breathing only")
	for style in ["fist_pump","victory_jump","disappointed"]:
		p.clear_tackle()
		var before:Transform3D=p.rig.transform
		var body:Vector3=p.position
		var stamina:float=p.stamina
		check(p.begin_celebration(style,p.position,p.facing),"reaction accepted "+style)
		p.celebration_step(0.42)
		check(p.position==body and p.stamina==stamina and p.rig.transform.is_finite(),"reaction is visual-only "+style)
		if style=="victory_jump": check(p.rig.position.y>0.15,"victory jump lifts rig")
		elif style=="fist_pump": check(p.arms[1].rotation.x>p.arms[0].rotation.x+0.5,"one arm fist pump")
		else: check(p.arms[0].rotation.x>1.5 and p.arms[1].rotation.x>1.5,"hands toward head")
		p.celebration_step(1.0)
		check(p.celebration_style=="" and p.rig.transform.is_equal_approx(before),"reaction restores exact rig")
	check(Motion.celebration_style(true,true,true,1)=="victory_jump" and Motion.celebration_style(false,true,true,0)=="fist_pump" and Motion.celebration_style(true,false,true,1)=="team_response","score context selects distinct reactions without false credit")
	p.free()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.half=true
	m.clock=float(m.match_duration_seconds)*0.90
	var shooter:CharacterBody3D=m.user
	await live_shot(m,shooter,0.0)
	check(m.restart=="Santra" and m.score[0]==1 and shooter.celebration_style=="victory_jump","late winning real goal selects victory jump")
	for i in 18: m._physics_process(1.0/60.0)
	check(m.goal_camera_active and m.camera.fov<m.goal_camera_fov and m.camera.global_transform.is_finite(),"visible goal cinematic focus eases without extra camera")
	m.clear_goal_reaction(true)
	m.clock=30.0
	await live_shot(m,shooter,8.0)
	check(m.restart=="Aut" and m.score[0]==1 and m.miss_reaction==shooter and shooter.celebration_style=="disappointed","real missed shot produces disappointment, not goal")
	m.stop_play("Serbest vuruş",1,Vector3.ZERO)
	check(m.miss_reaction==null and shooter.celebration_style=="","next whistle restores miss reaction")
	m.free()
	print("MOTION_DETAIL ",checks-failures,"/",checks)
	quit(failures)
