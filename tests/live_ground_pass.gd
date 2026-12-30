extends SceneTree
# Actual production input/AI paths and rigid-body flight, never a counter mock.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Reference=preload("res://scripts/match_tuning.gd")
const GroundPass=preload("res://scripts/ground_pass_profile.gd")
var checks:=0
var failures:=0
var m
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("GROUND_PASS "+label)
func _initialize()->void:
 run.call_deferred()
func setup(d:float,ai:bool,skill:int=60)->Array:
 for i in m.players.size():
  var p=m.players[i]
  p.position=Vector3(24.0 if i%2==0 else -24.0,0.02,40.0)
  p.velocity=Vector3.ZERO
  p.slide_time=0
  p.identity["pass"]=60
 m.players[11].position=Vector3(25.0,0.02,-50.0)
 m.players[12].position=Vector3(-25.0,0.02,-46.0)
 var passer=m.players[3] if ai else m.user
 var receiver=m.user if ai else m.players[3]
 passer.identity["pass"]=skill
 passer.position=Vector3(0.0,0.02,0.6)
 passer.facing=Vector3.FORWARD
 receiver.position=Vector3(0.0,0.02,-d)
 receiver.facing=Vector3.FORWARD
 receiver.stamina=1.0
 m.restart=""
 m.ball.freeze=false
 m.reset_ball(Vector3(0.0,0.12,0.0))
 m.cooldown=0
 m.touch_delay=0
 m.claim_lock=0
 m.carrier=passer
 m.flagged.clear()
 m.held_time=0.9
 m.through_request=false
 return [passer,receiver]
func release(pair:Array,ai:bool)->bool:
 var passer=pair[0]
 var receiver=pair[1]
 if ai:
  # Actual AI chooses and executes its intended outlet, not direct strike.
  m.request=1.25
  m.distribute(passer,-1.0)
 else:
  m.queue_user_kick("PAS",Vector3.FORWARD,0.5)
 for tick in range(4): m.advance_kick_windup()
 return m.ground_pass_active and m.intended_receiver==receiver and m.carrier==null
func flight(d:float,ai:bool,quality:int,range_time:Vector2)->void:
 var pair:=setup(d,ai,quality)
 var receiver=pair[1]
 await physics_frame
 check(release(pair,ai),"runtime release "+str(d)+" AI="+str(ai))
 var launch:float=m.ground_pass_speed(d,pair[0].skill("pass"))
 var start:Vector3=m.ball.position
 var predicted:=GroundPass.time_for(d,launch)
 var arrived:=false
 for tick in range(1,200):
  await physics_frame
  var v:float=m.flat(m.ball.linear_velocity).length()
  if tick==1: check(absf(v-launch)<0.18,"actual launch agrees with live profile")
  if start.z-m.ball.position.z>=d:
   var t:=tick/60.0
   print("LIVE_GROUND_FLIGHT ",d," AI=",ai," skill=",quality," time=",t," launch=",launch," arrival=",v," estimate=",predicted)
   check(t>=range_time.x and t<=range_time.y,"measured travel range")
   check(absf(t-predicted)<0.20,"real travel vs shared estimator")
   check(v>=6.0 and v<=17.0,"controllable arrival speed")
   arrived=true
   break
 check(arrived,"pass reaches target without scripted possession")
func receiving(d:float,ai:bool,mode:String)->void:
 var pair:=setup(d,ai)
 var receiver=pair[1]
 var defender=m.players[12]
 if mode=="lateral": receiver.velocity=Vector3(4,0,0)
 if mode=="cut": defender.position=Vector3(0,0.02,-d*0.5)
 await physics_frame
 check(release(pair,ai) if mode!="cut" else m.kick(pair[0],receiver.position,m.ground_pass_speed(d),0.12,0,"pass",receiver,false,true),"real pass for receive")
 var completed:=false
 for tick in range(1,180):
  await physics_frame
  var before:Vector3=m.ball.position
  var gap:float=m.flat(before-receiver.position).length()
  m.update_carrier(1.0/60.0)
  if m.carrier!=null:
   print("LIVE_GROUND_RECEIVE ",d," ",mode," time=",tick/60.0," intended=",m.carrier==receiver," gap=",gap)
   check(m.ball.position.is_equal_approx(before),"contact never teleports ball")
   if mode=="cut":
    check(m.carrier==defender,"physical defender intercepts")
   else:
    check(m.carrier==receiver and gap<=1.18,"correct recipient, finite contact")
   completed=true
   break
  if mode=="lateral": receiver.drive(Vector3.RIGHT*0.8,false,1.0/60.0)
  elif mode=="pursuit": receiver.drive((m.intended_receive_target(receiver)-receiver.position).normalized(),true,1.0/60.0)
  elif mode=="cut": defender.drive((m.receive_target(defender)-defender.position).normalized(),true,1.0/60.0)
 check(completed,"receive scenario resolves normally")
func run()->void:
 Career.session={}
 Profile.current={}
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(3): await physics_frame
 m.set_physics_process(false)
 check(FileAccess.get_sha256("res://scripts/match_tuning.gd")=="a0484e2a77995e921305859236d666045b2bce19d6a74fdbe68ec55e2770417b","original non-pass tuning reference frozen")
 var distances:=[5.0,10.0,15.0,20.0,30.0]
 var times:=[Vector2(0.35,0.66),Vector2(0.60,0.92),Vector2(0.80,1.23),Vector2(1.0,1.50),Vector2(1.4,2.0)]
 for ai in [false,true]:
  for i in distances.size():
   await flight(distances[i],ai,60,times[i])
 for skill in [42,78]:
  await flight(20.0,false,skill,Vector2(0.95,1.80))
 for d in [10.0,20.0,30.0]:
  await receiving(d,true,"lateral")
  await receiving(d,false,"pursuit")
 await receiving(20.0,false,"cut")
 var pair:=setup(10.0,true)
 await physics_frame
 check(release(pair,true),"assist release")
 m.ball.position=Vector3(2,0.12,-8)
 m.ball.linear_velocity=Vector3(0,0,-11)
 var manual:=Vector3.LEFT
 check(m.reception_direction(manual).is_equal_approx(manual),"manual joystick authority")
 check(m.reception_direction(Vector3.ZERO).length()<=0.45,"neutral assist bounded")
 m.reset_ball(Vector3.ZERO)
 check(not m.ground_pass_active and m.reception_direction(Vector3.ZERO)==Vector3.ZERO,"restart clears live pass classification")
 var driven_pair:=setup(20.0,false)
 await physics_frame
 m.queue_user_kick("SERT PAS",Vector3.FORWARD,0.5)
 for tick in range(4): m.advance_kick_windup()
 await physics_frame
 var driven_speed:float=m.flat(m.ball.linear_velocity).length()
 check(m.ground_pass_active and m.intended_receiver==driven_pair[1],"held action executes real rolling pass")
 check(driven_speed>m.ground_pass_speed(20.0)+1.0 and driven_speed<=23.0,"driven pass faster but bounded")
 var touch_pair:=setup(10.0,true)
 await physics_frame
 check(release(touch_pair,true),"directional touch real release")
 m.ball.position=m.user.position+Vector3(0,0.10,0.55)
 m.ball.linear_velocity=Vector3(0,0,-12.0)
 m.controls.axis=Vector2(1,0)
 var contact_at:Vector3=m.ball.position
 m.update_carrier(1.0/60.0)
 check(m.carrier==m.user and m.ball.position.is_equal_approx(contact_at),"directional actual contact, no relocation")
 await physics_frame
 check(m.ball.linear_velocity.x>0.3 and m.flat(m.ball.linear_velocity).length()<6.0,"directional cushion steers bounded outgoing velocity")
 m.controls.axis=Vector2.ZERO
 m.reset_ball(Vector3(25,0.12,0))
 check(m.ground_speed_to(Vector3(33,0,-15),1.0)<m.ground_pass_speed(Vector3(8,0,-15).length()),"lightly soften outward touchline arrival")
 check(not GroundPass.boot_contact(Vector3.ZERO,Vector3.FORWARD,Vector3.ZERO,Vector3(0,0.12,2.5),Vector3.FORWARD*20.0,1.0/60.0),"distant ball impossible to acquire")
 m.queue_free()
 await process_frame
 print("LIVE_GROUND_PASS ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
