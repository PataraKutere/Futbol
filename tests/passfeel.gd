extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const GroundPass=preload("res://scripts/ground_pass_profile.gd")
const FirstTouch=preload("res://scripts/first_touch_balance.gd")
var checks:=0
var failures:=0
var m
func _initialize()->void:
 run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if ok: print("PASS PASSFEEL ",label)
 else:
  failures+=1
  push_error("FAIL PASSFEEL "+label)
func clear_pitch()->void:
 for i in m.players.size():
  var p=m.players[i]
  p.position=Vector3(27.0 if i%2==0 else -27.0,0.02,40.0)
  p.velocity=Vector3.ZERO
  p.slide_time=0.0
  p.slide_recovery=0.0
  p.stamina=1.0
  p.identity["pass"]=60
  p.identity["speed"]=60
  p.identity["physical"]=60
  p.identity["dribble"]=60
 m.players[11].position=Vector3(27,0.02,-50)
 m.players[12].position=Vector3(-27,0.02,-46)
 m.restart=""
 m.ball.freeze=false
 m.flagged.clear()
 m.controls.axis=Vector2.ZERO
 m.controls.sprint=false
 m.cooldown=0
func run()->void:
 Career.session={}
 Profile.current={}
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(4): await physics_frame
 m.set_physics_process(false)
 m.diagnostics_enabled=true
 clear_pitch()
 # Recreate a seed1515 failure: a sprinting teammate received a lead +2.2m
 # even though he was already at his top speed. Verify geometry and real catch.
 var passer=m.players[1]
 var runner=m.players[3]
 passer.position=Vector3(25.8,0.02,13.45)
 runner.position=Vector3(13.40799,0.02,17.67395)
 runner.velocity=Vector3(-2.157575,0,-6.94359)
 passer.facing=Vector3.FORWARD
 m.reset_ball(Vector3(25.77625,0.12,12.87246))
 m.carrier=passer
 m.cooldown=0
 m.touch_delay=0
 await physics_frame
 var aim:Vector3=m.ground_pass_aim(passer,runner,Vector3(0,0,-2.2))
 var distance:float=m.flat(aim-m.ball.position).length()
 var flight:=GroundPass.time_for(distance,m.ground_speed_to(aim,passer.skill("pass")))
 var reach:=FirstTouch.approach_distance(m.flat(aim-runner.position),runner.velocity,m.receiving_run_speed(runner),m.receiving_accel(runner,aim-runner.position),flight)
 check(m.flat(aim-runner.position).length()<=reach+0.55,"sprinting lead lies inside actual arrival envelope")
 check(m.kick(passer,aim,m.ground_speed_to(aim,passer.skill("pass")),0.12,0.0,"pass",runner,false,true),"actual sprinting pass release")
 var got:=false
 var min_gap:=INF
 for i in range(180):
  await physics_frame
  min_gap=minf(min_gap,m.flat(m.ball.position-runner.position).length())
  m.update_carrier(1.0/60.0)
  if m.carrier!=null:
   got=m.carrier==runner
   break
  runner.drive((m.intended_receive_target(runner)-runner.position).limit_length(1.0),true,1.0/60.0)
 print("PASSFEEL_SPRINT ",JSON.stringify({"target":str(aim),"flight":flight,"min_contact_gap":min_gap,"received":got}))
 check(got and min_gap<=1.18,"previous sprinting timeout physically collected")
 # Directional first touch must coast rather than double-apply guidance on
 # the moment of actual contact. Check a real incoming rigid body.
 clear_pitch()
 var receiver=m.user
 passer.position=Vector3(0,0.02,0.6)
 receiver.position=Vector3(0,0.02,-10)
 receiver.facing=Vector3.FORWARD
 passer.facing=Vector3.FORWARD
 m.reset_ball(Vector3(0,0.12,0))
 m.carrier=passer
 m.cooldown=0
 m.touch_delay=0
 check(m.kick(passer,receiver.position,m.ground_pass_speed(10),0.12,0,"pass",receiver,false,true),"real directional touch release")
 m.ball.position=receiver.position+Vector3(0,0.10,0.50)
 m.ball.linear_velocity=Vector3(0,0,-12)
 m.controls.axis=Vector2(1,0)
 var touch_at:Vector3=m.ball.position
 m.update_carrier(1.0/60.0)
 check(m.carrier==receiver and m.ball.position.is_equal_approx(touch_at),"actual foot touch, no teleport")
 check(m.touch_settle_owner==receiver and is_equal_approx(m.touch_settle_left,m.TOUCH_SETTLE_TIME),"guide coast starts only after actual contact")
 var snapshot:Dictionary=m.match_resume_snapshot()
 check(snapshot.has("touch_settle") and int(snapshot.touch_settle.owner)==m.players.find(receiver),"optional save touch state persists")
 await physics_frame
 var immediate_v:Vector3=m.ball.linear_velocity
 for i in range(5):
  receiver.drive(Vector3.RIGHT,false,1.0/60.0)
  m.update_carrier(1.0/60.0)
  await physics_frame
 var displacement:Vector3=m.ball.position-touch_at
 print("PASSFEEL_TOUCH ",JSON.stringify({"outgoing":str(immediate_v),"displacement":str(displacement),"remaining":m.touch_settle_left,"gap":m.flat(m.ball.position-receiver.position).length()}))
 check(immediate_v.x>0.30 and displacement.x>0.06,"physical directional residual survives several real ticks")
 check(m.touch_settle_left>0.0 and m.touch_settle_left<m.TOUCH_SETTLE_TIME,"guide ramps back gradually")
 check(m.carrier==receiver and m.flat(m.ball.position-receiver.position).length()<2.0,"normal grounded control restores")
 m.reset_ball(Vector3.ZERO)
 check(m.touch_settle_owner==null and m.touch_settle_left==0.0,"restart clears touch state")
 check(not GroundPass.boot_contact(Vector3.ZERO,Vector3.FORWARD,Vector3.ZERO,Vector3(0,0.12,-2.0),Vector3.FORWARD*12.0,1.0/60.0),"new reception does not extend foot reach")
 m.queue_free()
 await process_frame
 print("PASSFEEL ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
