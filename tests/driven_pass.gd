extends SceneTree
# Both ordinary and held PAS travel on the actual production release path.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const GroundPass=preload("res://scripts/ground_pass_profile.gd")
var checks:=0
var failures:=0
var m
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("DRIVEN_PASS "+label)
func _initialize()->void:
 run.call_deferred()
func setup(d:float,skill:int=60,lateral:bool=false)->CharacterBody3D:
 for i in m.players.size():
  var p=m.players[i]
  p.position=Vector3(24.0 if i%2==0 else -24.0,0.02,40.0)
  p.velocity=Vector3.ZERO
  p.slide_time=0.0
  p.slide_recovery=0.0
  p.stamina=1.0
  p.identity["pass"]=60
  p.identity["speed"]=60
  p.identity["dribble"]=60
  p.identity["physical"]=60
 m.players[11].position=Vector3(25.0,0.02,-50.0)
 m.players[12].position=Vector3(-25.0,0.02,-46.0)
 var passer=m.user
 var receiver=m.players[3]
 passer.identity["pass"]=skill
 passer.position=Vector3(0.0,0.02,0.6)
 passer.facing=Vector3.FORWARD
 receiver.position=Vector3(0.0,0.02,-d)
 receiver.facing=Vector3.FORWARD
 if lateral: receiver.velocity=Vector3(4.0,0,0)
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
 return receiver
func flight(d:float,driven:bool)->Dictionary:
 var receiver:=setup(d)
 await physics_frame
 var requested:float=m.ground_speed_to(receiver.position,m.user.skill("pass"),false,driven)
 var action:="SERT PAS" if driven else "PAS"
 var attempts:int=m.match_passes[0]
 m.queue_user_kick(action,Vector3.FORWARD,0.5)
 check(m.carrier==m.user and m.match_passes[0]==attempts,"no premature impulse or counter on input")
 for tick in range(4): m.advance_kick_windup()
 check(m.ground_pass_active and m.intended_receiver==receiver and m.carrier==null and m.match_passes[0]==attempts+1,"one actual selected pass release")
 var start:Vector3=m.ball.position
 var launch:=0.0
 var result:Dictionary={}
 for tick in range(1,200):
  await physics_frame
  var speed:float=m.flat(m.ball.linear_velocity).length()
  if tick==1:
   launch=speed
   check(absf(launch-requested)<0.18,"actual first tick matches requested launch")
  if start.z-m.ball.position.z>=d:
   result={"action":action,"distance":d,"requested":requested,"launch":launch,"arrival":speed,"time":tick/60.0}
   print("DRIVEN_FLIGHT ",JSON.stringify(result))
   break
 check(not result.is_empty(),"physical ball reaches target line")
 return result
func moving(d:float,driven:bool)->void:
 var receiver:=setup(d,60,true)
 await physics_frame
 m.queue_user_kick("SERT PAS" if driven else "PAS",Vector3.FORWARD,0.5)
 for tick in range(4): m.advance_kick_windup()
 check(m.ground_pass_active and m.intended_receiver==receiver,"actual moving receiver selected")
 var got:=false
 for tick in range(1,180):
  await physics_frame
  var before:Vector3=m.ball.position
  var gap:float=m.flat(before-receiver.position).length()
  m.update_carrier(1.0/60.0)
  if m.carrier!=null:
   got=m.carrier==receiver
   print("DRIVEN_MOVING ",JSON.stringify({"driven":driven,"distance":d,"time":tick/60.0,"intended":got,"gap":gap}))
   check(m.ball.position.is_equal_approx(before) and gap<=1.18,"moving reception is real physical contact")
   break
  receiver.drive(Vector3.RIGHT*0.8,false,1.0/60.0)
 check(got,"moving recipient actually controls ball")
func run()->void:
 Career.session={}
 Profile.current={}
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(4): await physics_frame
 m.set_physics_process(false)
 check(FileAccess.get_sha256("res://scripts/match_tuning.gd")=="a0484e2a77995e921305859236d666045b2bce19d6a74fdbe68ec55e2770417b","frozen reference unchanged")
 check(FileAccess.get_sha256("res://scripts/ground_pass_profile.gd")=="cba5fb7471489fe930dbd1cb88bbc3e780a790852a209b267faddce8899deeae","ordinary rolling profile unchanged")
 for d in [5.0,10.0,20.0,30.0]:
  var normal:=await flight(d,false)
  var driven:=await flight(d,true)
  if normal.is_empty() or driven.is_empty(): continue
  check(absf(float(normal.requested)-GroundPass.speed_for(d))<0.001,"ordinary pass speed unchanged")
  check(float(driven.requested)>float(normal.requested) and float(driven.requested)-float(normal.requested)<=1.30001,"held requested increment strictly capped")
  check(float(driven.launch)>float(normal.launch)+0.40 and float(driven.launch)-float(normal.launch)<=1.32,"measured launch increment strictly capped")
  check(float(driven.launch)<=23.0 and float(driven.arrival)>float(normal.arrival) and float(driven.arrival)-float(normal.arrival)<=1.80,"controlled actual driven arrival")
  check(float(driven.time)<=float(normal.time) and float(driven.time)>=float(normal.time)*0.82,"driven pass quicker without excessive compression")
 for d in [10.0,20.0,30.0]:
  await moving(d,false)
  await moving(d,true)
 setup(20.0)
 for q in [0.82,1.0,1.15,1.35]:
  for d in [5.0,10.0,20.0,30.0,42.0]:
   var aim:=Vector3(0,0,-d)
   var base:float=m.ground_speed_to(aim,q)
   var through:float=m.ground_speed_to(aim,q,true,false)
   var held:float=m.ground_speed_to(aim,q,false,true)
   check(absf(base-GroundPass.speed_for(d,q))<0.001 and absf(through-minf(23.0,base+1.0))<0.001,"ordinary/through across skill bands unchanged")
   check(held>=base and held-base<=1.30001 and held<=23.0,"held speed capped across skill bands")
 m.ball.position=Vector3(25,0.12,0)
 var edge:=Vector3(33,0,-15)
 var edge_base:float=m.ground_speed_to(edge,1.0)
 var edge_held:float=m.ground_speed_to(edge,1.0,false,true)
 check(edge_held>=edge_base and edge_held-edge_base<=1.30001,"touchline pacing cap preserved")
 m.queue_free()
 await process_frame
 print("DRIVEN_PASS ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
