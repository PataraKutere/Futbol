extends SceneTree
const Target=preload("res://scripts/set_piece_target.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var failed:=0
var checks:=0

func _initialize()->void:
	call_deferred("run")

func check(condition:bool,title:String)->void:
	checks+=1
	if condition: print("PASS SET PIECE ",title)
	else:
		failed+=1
		push_error("FAIL SET PIECE "+title)

func ticks(n:int)->void:
	for i in range(n): await physics_frame

func corner(m,contact:Vector2)->Dictionary:
	m.stop_play("Korner",0,Vector3(33.4,0,-51.5))
	m.set_piece_style("ORTA")
	m.set_piece_contact(contact)
	m.set_piece_power(0.70)
	m.piece_preview(0.016)
	var plan:Dictionary=m.manual_piece_plan()
	var endpoint:Vector3=m.set_piece_guide.endpoint
	m.set_piece_fire()
	m.resume_play(0.3)
	var accepted:bool=m.restart=="" and not m.ball.freeze
	await ticks(2)
	var spin:float=m.ball.spin
	var v:Vector3=m.ball.linear_velocity
	var peak:=0.0
	var contact_point:=Vector3.ZERO
	for i in range(200):
		await physics_frame
		peak=maxf(peak,m.ball.position.y)
		if m.ball.position.y<0.19 and m.ball.linear_velocity.y<0.0:
			contact_point=m.ball.position
			break
	return {"accepted":accepted,"spin":spin,"launch":v,"peak":peak,"endpoint":endpoint,"landing":contact_point,"plan":plan}

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await ticks(3)
	m.set_physics_process(false)
	m.stop_play("Serbest vuruş",0,Vector3(1,0,-28))
	check(m.set_piece_active() and m.ball.freeze,"friendly free kick exposes aiming mode")
	m.resume_play(0.01)
	var old_cam:Vector3=m.camera.position
	var old_dir:Vector3=m.manual_piece_plan().direction
	m.set_piece_aim(Vector2(76,-35))
	m.piece_preview(0.016)
	m.resume_play(0.01)
	check(m.camera.position.distance_to(old_cam)>1.0 and m.camera.fov>60.0,"touch drag orbits actual camera")
	check(m.manual_piece_plan().direction.distance_to(old_dir)>0.2,"yaw changes actual kick direction")
	check(m.set_piece_guide.visible and m.set_piece_guide.point_count>4 and m.set_piece_guide.dots.multimesh.instance_count==Target.DOT_COUNT,"one pooled dotted physical path")
	m.resume_play(30.0)
	check(m.restart=="Serbest vuruş" and m.ball.freeze,"engaged aim never auto-fires after idle")
	m.set_piece_style("YERDEN")
	m.set_piece_contact(Vector2(0,-0.8))
	m.set_piece_power(0.7)
	var low:Dictionary=m.manual_piece_plan()
	m.set_piece_style("GÜÇLÜ")
	m.set_piece_contact(Vector2(0,0.6))
	var strong:Dictionary=m.manual_piece_plan()
	check(strong.power>low.power+3.0 and strong.lift>low.lift+2.0,"mode and vertical touch alter real speed and elevation")
	m.set_piece_style("PLASE")
	m.set_piece_contact(Vector2(-0.7,0))
	var inside:Dictionary=m.manual_piece_plan()
	m.set_piece_contact(Vector2(0.7,0))
	var outside:Dictionary=m.manual_piece_plan()
	check(outside.spin>inside.spin+5 and outside.direction.is_equal_approx(inside.direction),"contact changes spin, not fake yaw")
	var a:Dictionary=await corner(m,Vector2(-0.82,0))
	var b:Dictionary=await corner(m,Vector2(0.82,0))
	check(a.accepted and b.accepted,"manual corner release makes ball live")
	check(a.spin< -3.5 and b.spin>3.5,"opposite contact points create actual opposite ball spin")
	check(absf(a.launch.length()-b.launch.length())<0.5,"same charge leaves launch strength comparable")
	check(a.peak>1.5 and b.peak>1.5,"both corners rise physically")
	check(a.landing!=Vector3.ZERO and b.landing!=Vector3.ZERO and m.flat(a.landing-b.landing).length()>1.0,"same charge, opposite contacts physically separate landings")
	print("CORNERS preview=",a.endpoint,b.endpoint," actual=",a.landing,b.landing)
	print("CORNERS launch=",a.launch,b.launch," plan=",a.plan.velocity,b.plan.velocity," peak=",a.peak,b.peak)
	check(m.flat(a.landing-a.endpoint).length()<1.8 and m.flat(b.landing-b.endpoint).length()<1.8,"physical landing agrees with dotted preview within 1.8m")
	check(not m.set_piece_guide.visible and not m.set_piece_active(),"preview and controls clear after actual strike")
	m.stop_play("Korner",1,Vector3(-33.4,0,51.5))
	var old:float=m.piece_yaw
	m.set_piece_aim(Vector2(120,0))
	check(not m.set_piece_active() and m.piece_yaw==old,"opposing restart cannot be aimed by user")
	m.queue_free()
	await process_frame
	print("SET_PIECE_PHYSICS ",checks-failed,"/",checks)
	quit(0 if failed==0 else 1)
