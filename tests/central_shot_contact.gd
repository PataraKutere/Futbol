extends SceneTree
const Geometry=preload("res://scripts/central_shot_geometry.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CENTRAL_SHOT ",label)
	else:
		failures+=1
		push_error("FAIL CENTRAL_SHOT "+label)
func arrange(m:Node3D)->void:
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-29 if i%2==0 else 29,0.02,25)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.cooldown=0.0
	m.touch_delay=0.0
	m.central_shot_deferrals.clear()
func run()->void:
	check(Geometry.swept_normal(Vector3(0.09,0.03,0.35),Vector3(0.09,0.03,0.10),Geometry.BOOT_CONTACT_RADIUS)!=Vector3.ZERO,"actual 3D boot sphere crossing")
	check(Geometry.swept_normal(Vector3(0.30,0.03,0.35),Vector3(0.30,0.03,-0.10),Geometry.BOOT_CONTACT_RADIUS)==Vector3.ZERO,"lateral near miss cannot reflect")
	check(Geometry.swept_normal(Vector3(0,0.40,0.35),Vector3(0,0.40,-0.10),Geometry.BOOT_CONTACT_RADIUS)==Vector3.ZERO,"above boot miss cannot reflect")
	check(Geometry.swept_normal(Vector3(0,0.02,0.10),Vector3(0,0.02,0.35),Geometry.BOOT_CONTACT_RADIUS)==Vector3.ZERO,"separating ball cannot reflect again")
	var incoming:=Vector3(1,0,-18)
	var bounced:=Geometry.reflected_shot(incoming,Vector3.ZERO,Vector3.ZERO,Vector3.BACK)
	check(bounced.z>0.0 and bounced.x>0.0 and bounced.length()<incoming.length(),"normal restitution reverses normal component and preserves tangential momentum")
	check(Geometry.reflected_shot(incoming,Vector3.ZERO,Vector3.ZERO,Vector3.FORWARD)==incoming,"separating impulse cannot be invented")
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	arrange(m)
	var shooter=m.players[3]
	var defender=m.players[12]
	defender.position=Vector3(0,0.02,-36.0)
	defender.velocity=Vector3.ZERO
	defender.drive(Vector3.ZERO,false,1.0/60.0)
	var boot:Vector3=Geometry.boot_centers(defender)[0]
	var start:=Vector3(boot.x,0.12,boot.z+4.0)
	shooter.position=Vector3(start.x,0.02,start.z+0.6)
	shooter.facing=Vector3.FORWARD
	m.reset_ball(start)
	m.carrier=shooter
	m.ball.freeze=false
	m.cooldown=0.0
	check(m.kick(shooter,start+Vector3.FORWARD*15.0,18.0,0.0,0,"shot"),"actual physical central shot launched")
	for i in range(30):
		await physics_frame
		m.clock+=1.0/60.0
		m.sample_central_shot_probe(1.0/60.0)
		m.update_carrier(1.0/60.0)
		if m.diagnostic_counts.central_shot_deflections[1]>0 or m.carrier!=null: break
	check(m.diagnostic_counts.central_shot_waits[1]==1,"projected boot approach only defers eligible early claim")
	check(m.diagnostic_counts.central_shot_deflections[1]==1 and m.last_touch==1 and m.shot_summary.get("result")=="blocked","only actual swept boot contact creates physical reflection")
	await physics_frame
	check(m.carrier==null and m.ball.linear_velocity.z>0.0,"physical rebound not snapped into defender possession")
	check(m.restart=="" and m.score==[0,0],"no invented corner, foul or goal")
	arrange(m)
	defender.position=Vector3(0,0.02,-36)
	defender.drive(Vector3.ZERO,false,1.0/60.0)
	boot=Geometry.boot_centers(defender)[0]
	start=Vector3(boot.x,0.12,boot.z+4.0)
	shooter.position=Vector3(start.x,0.02,start.z+0.6)
	m.reset_ball(start)
	m.carrier=shooter
	m.cooldown=0.0
	m.ball.freeze=false
	check(m.kick(shooter,start+Vector3.FORWARD*15,18,0.0,0,"pass"),"ordinary pass launched through same region")
	for i in range(25):
		await physics_frame
		m.clock+=1.0/60.0
		m.sample_central_shot_probe(1.0/60.0)
		m.update_carrier(1.0/60.0)
		if m.carrier!=null: break
	check(m.diagnostic_counts.central_shot_waits[1]==1 and m.diagnostic_counts.central_shot_deflections[1]==1,"ordinary pass unaffected by shot-only contact")
	arrange(m)
	defender.position=Vector3(0,0.02,-36)
	shooter.position=Vector3(0,0.02,-34.0)
	m.reset_ball(Vector3(0,0.12,-34.6))
	m.carrier=shooter
	m.cooldown=0.0
	m.ball.freeze=false
	check(m.kick(shooter,Vector3(0,0,-49),18,0.0,0,"shot"),"separate shot for bounded wait")
	await physics_frame
	m.central_shot_probe_current[defender]={"boot_projected_65ms":true,"boot_approach":15.0,"boot_actual_sweep":false}
	check(m.defer_central_shot_claim(defender),"eligible projected path can defer ordinary claim")
	m.clock+=0.09
	check(not m.defer_central_shot_claim(defender),"same claim wait expires without repeated restart")
	check(not m.try_central_shot_contact() and m.carrier==null,"expired prediction without actual intersection never creates reflection or possession")
	m.touch_delay=0.0
	m.ball.position=Vector3(0,0.12,-35.4)
	m.update_carrier(1.0/60.0)
	check(m.carrier==defender,"expired prediction permits ordinary physical claim only when still in reach")
	m.queue_free()
	await process_frame
	print("CENTRAL_SHOT ",checks-failures,"/",checks)
	quit(1 if failures else 0)
