extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if ok: print("PASS AI_RESTART ",label)
 else:
  failed+=1
  push_error("AI_RESTART "+label)
func touch(id:int,pos:Vector2,press:bool)->void:
 var e:=InputEventScreenTouch.new()
 e.index=id
 e.position=pos
 e.pressed=press
 m.controls._input(e)
func drag(id:int,from:Vector2,to:Vector2)->void:
 var e:=InputEventScreenDrag.new()
 e.index=id
 e.position=to
 e.relative=to-from
 m.controls._input(e)
func live_ticks(n:int)->void:
 for i in range(n):
  await physics_frame
  m._physics_process(DT)
func run()->void:
 Career.session={}
 Profile.current={}
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(3): await physics_frame
 m.set_physics_process(false)
 m.stop_play("Serbest vuruş",1,Vector3(0,0,24))
 var plan:Dictionary=m.restart_plan(false)
 check(plan.get("mode","")=="direct_shot" and plan.power>22.0 and plan.lift>2.0,"viable direct free kick chooses a strong lifted goal attempt")
 check(plan.goal_crossing.y<2.18 and absf(plan.goal_crossing.x)<3.3,"forecast reaches actual goal mouth")
 var shots:int=m.match_shots[1]
 m.resume_play(2.0)
 await physics_frame
 check(m.restart=="" and not m.ball.freeze and m.match_shots[1]==shots+1 and m.ball.linear_velocity.z>18.0,"AI actually releases a physical shot")
 var crossing:=Vector3.INF
 var previous:Vector3=m.ball.position
 for i in range(130):
  await physics_frame
  if m.ball.position.z>52.5 and previous.z<=52.5:
   crossing=previous.lerp(m.ball.position,(52.5-previous.z)/(m.ball.position.z-previous.z))
   break
  previous=m.ball.position
 check(crossing.is_finite() and absf(crossing.x)<3.35 and crossing.y>0.25 and crossing.y<2.30,"rigid body really crosses goal plane under bar with no gameplay teleports")
 m.stop_play("Serbest vuruş",1,Vector3(22,0,29))
 plan=m.restart_plan(false)
 check(plan.get("mode","")=="cross" and is_instance_valid(plan.receiver) and plan.receiver.team==1 and plan.lift>5.0,"wide free kick chooses targeted aerial delivery")
 var cross_target:Vector3=plan.aim
 m.resume_play(2.0)
 await physics_frame
 check(m.restart=="" and m.intended_receiver==plan.receiver and m.ball.linear_velocity.y>4.0,"AI cross launches toward intended teammate")
 var landing:=Vector3.INF
 for i in range(160):
  await physics_frame
  if m.ball.position.y<0.19 and m.ball.linear_velocity.y<0.0:
   landing=m.ball.position
   break
 check(landing.is_finite() and m.flat(landing-cross_target).length()<2.4,"physical aerial delivery reaches selected target")
 m.stop_play("Serbest vuruş",1,Vector3(0,0,-20))
 plan=m.restart_plan(false)
 check(plan.get("mode","")=="ground_pass" and is_instance_valid(plan.receiver) and absf(plan.aim.x)>2.0 and plan.power>14.0,"deep free kick chooses teammate-directed rolling pass")
 m.resume_play(2.0)
 await physics_frame
 check(m.intended_receiver==plan.receiver and m.ground_pass_active and m.ball.linear_velocity.length()>10.0,"deep AI restart really uses ordinary rolling pass physics")
 m.stop_play("Ofsayt",1,Vector3(0,0,24))
 plan=m.restart_plan(false)
 check(plan.kind=="pass","indirect offside restart never directly shoots")
 # Friendly non-kicker retains the special aim UI plus a separate movement
 # joystick. Real touch drag moves exactly this user, never the kicker.
 m.user.position=Vector3(0,0.02,0)
 m.players[2].position=Vector3(22,0.02,-28)
 m.stop_play("Serbest vuruş",0,Vector3(22,0,-28))
 check(m.set_piece_active() and m.can_restart_user_move() and m.taker!=m.user,"friendly set piece with off-ball user")
 m.wait_time=10.0
 var start:Vector3=m.user.position
 var taker_start:Vector3=m.taker.position
 var ball_start:Vector3=m.ball.position
 var move_center:Vector2=m.controls.piece_movement_center()
 touch(81,move_center,true)
 drag(81,move_center,move_center+Vector2(50,0))
 check(m.controls.movement().length()>0.7 and not m.piece_engaged,"movement finger never becomes aim gesture")
 await live_ticks(24)
 touch(81,move_center,false)
 check(m.flat(m.user.position-start).length()>0.8 and m.taker.position.distance_to(taker_start)<0.03,"real friendly non-taker touch moves only own footballer")
 check(m.ball.freeze and m.ball.position.distance_to(ball_start)<0.01 and m.restart=="Serbest vuruş","ball remains frozen and restart ownership unchanged")
 # Teammates genuinely move to set-piece lanes rather than being frozen.
 var moved:=false
 for p in m.active_roster:
  if p!=m.user and p!=m.taker and p.team==m.taker.team and m.restart_anchors.has(p) and m.flat(p.position-m.restart_anchors[p]).length()>0.15: moved=true
 check(moved,"AI non-takers physically reposition before the kick")
 # Opposing direct/indirect/corner, throws, kickoff and penalties constrain
 # a real user's attempted motion at the respective legal boundary.
 m.stop_play("Serbest vuruş",1,Vector3(0,0,24))
 m.wait_time=10.0
 m.user.position=m.flat(m.spot)+Vector3(0,0.02,-9.25)
 m.user.velocity=Vector3.ZERO
 var near:Vector3=m.restart_legal_position(m.user,m.spot+Vector3(0,0,-0.5))
 check(m.flat(near-m.spot).length()>=9.15,"direct restart opponent cannot cross exclusion distance")
 # Construct actual screen-down movement towards the free kick from user.
 m.camera.position=m.user.position+Vector3(0,15,18)
 m.camera.look_at(m.user.position)
 var center:Vector2=m.controls.analog_center()
 touch(82,center,true)
 drag(82,center,center+Vector2(0,70))
 await live_ticks(18)
 touch(82,center,false)
 check(m.flat(m.user.position-m.spot).length()>=9.149 and m.ball.freeze,"actual rival free-kick joystick cannot encroach")
 m.stop_play("Korner",1,Vector3(33.4,0,51.5))
 near=m.restart_legal_position(m.user,m.spot+Vector3(-0.5,0,0))
 check(m.flat(near-m.spot).length()>=9.15,"corner opponent respects same exclusion")
 m.stop_play("Taç",1,Vector3(34,0,0))
 near=m.restart_legal_position(m.user,m.spot+Vector3(-0.5,0,0))
 check(m.flat(near-m.spot).length()>=2.0 and absf(near.x)<=33.5,"throw-in opponent stays two metres away inside pitch")
 m.stop_play("Santra",1,Vector3.ZERO)
 near=m.restart_legal_position(m.user,Vector3(0,0,-1))
 check(near.z>=0.0 and near.length()>=9.15,"kickoff keeps opponents on own half outside centre circle")
 m.stop_play("Penaltı",1,Vector3(0,0,41.5))
 near=m.restart_legal_position(m.user,Vector3(1,0,48))
 check(near.z<=35.7 and m.flat(near-m.spot).length()>=9.15,"penalty non-taker stays outside box and behind mark")
 m.queue_free()
 await process_frame
 print("AI_RESTART_0145 ",checks-failed,"/",checks)
 quit(0 if failed==0 else 1)
