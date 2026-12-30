extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
var m
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("PASS_DIRECTION "+label)
func setup(heading:Vector3, distance:float=14.0)->CharacterBody3D:
 m.reset_ball(Vector3(0,0.12,0))
 m.restart=""
 m.ball.freeze=false
 m.cooldown=0
 m.touch_delay=0
 m.claim_lock=0
 m.on_field=true
 m.carrier=m.user
 m.user.position=-heading*0.6+Vector3.UP*0.02
 m.user.facing=heading
 for p in m.players:
  if p==m.user: continue
  p.position=Vector3(-31,0.02,45 if p.team==0 else -45)
  p.velocity=Vector3.ZERO
  p.slide_time=0
  p.slide_recovery=0
 var receiver:CharacterBody3D=m.players[3]
 receiver.position=heading*distance+Vector3.UP*0.02
 receiver.velocity=heading*2.0
 m.controls.clear_input()
 return receiver
func touch(action:String,axis:Vector2)->void:
 var h=m.controls
 h.axis=axis
 var pos:Vector2=h.btns[action]*h.size
 var e:=InputEventScreenTouch.new()
 e.index=25
 e.position=pos
 e.pressed=true
 h._input(e)
 e.pressed=false
 h._input(e)
func run()->void:
 Career.session={}
 Profile.current={}
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(3): await physics_frame
 m.set_physics_process(false)
 for yaw in [0.0,PI/2.0,PI,PI*1.5,0.42]:
  for axis in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
   var expected:=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,yaw)
   var receiver:=setup(expected)
   m.camera.position=Vector3(0,13,18).rotated(Vector3.UP,yaw)
   m.camera.look_at(Vector3.ZERO)
   await physics_frame
   check(m.controls.camera_pitch_axis(axis).normalized().dot(expected)>0.999,"visible camera projection "+str([yaw,axis]))
   touch("PAS",axis)
   check(m.controls.kick_heading().normalized().dot(expected)>0.999,"touch locks actual camera heading")
   m.camera.position=Vector3(18,16,0)
   m.camera.look_at(Vector3.ZERO)
   check(m.controls.kick_heading().normalized().dot(expected)>0.999,"camera switch cannot rotate buffered pass")
   m.queue_user_kick("PAS",m.controls.kick_heading(),0.5)
   m.controls.clear_actions()
   for j in range(4): m.advance_kick_windup()
   await physics_frame
   check(m.intended_receiver==receiver and m.route_receive_target.is_finite(),"actual release, intended running receiver")
   check(m.flat(m.ball.linear_velocity).normalized().dot(expected)>0.94,"actual impulse follows screen direction")
   check(m.last_pass_intent.override_reason=="manual_cone","actual intent log")
 var receiver:=setup(Vector3.FORWARD)
 await physics_frame
 m.queue_user_kick("ARA PAS",Vector3.FORWARD,0.5)
 receiver.position=Vector3(13,0.02,0)
 receiver.velocity=Vector3.RIGHT*3.0
 for j in range(4): m.advance_kick_windup()
 await physics_frame
 check(m.intended_receiver==null and m.flat(m.ball.linear_velocity).normalized().dot(Vector3.FORWARD)>0.99,"windup cannot switch corridor or fabricate recipient")
 check(m.last_pass_intent.override_reason=="manual_cone_replan","replan logged at actual contact")
 receiver=setup(Vector3.FORWARD)
 receiver.position=Vector3(0,0.02,-12)
 await physics_frame
 check(m.play_pass(m.user,false,Vector3.RIGHT,true,false,false),"manual loft into empty corridor")
 await physics_frame
 check(m.intended_receiver==null and m.ball.linear_velocity.x>0 and absf(m.ball.linear_velocity.z)<0.05,"manual loft never chooses off-cone teammate")
 m.stop_play("Santra",0,Vector3.ZERO)
 m.taker=m.user
 m.arrange_restart("Santra",0)
 check(not m.controls.kick_input_captured and m.controls.kick_input_axis==Vector2.ZERO and m.queued_direction==Vector3.ZERO,"restart clears old input")
 m.resume_play(2)
 var right:Vector3=m.controls.camera_pitch_axis(Vector2.RIGHT)
 touch("PAS",Vector2.RIGHT)
 m.resume_play(0.016)
 await physics_frame
 check(m.restart=="" and m.flat(m.ball.linear_velocity).normalized().dot(right)>0.99,"actual kickoff obeys captured screen direction")
 check(m.last_pass_intent.override_reason=="kickoff_lock","kickoff diagnostic")
 check(not m.controls.kick_world_captured and m.controls.kick_input_axis==Vector2.ZERO,"consumed input fully cleared")
 # Multiple input samples in one physics frame belong to their own commands.
 receiver=setup(Vector3.RIGHT)
 m.camera.position=Vector3(0,13,18)
 m.camera.look_at(Vector3.ZERO)
 touch("PAS",Vector2.RIGHT)
 touch("ARA PAS",Vector2.LEFT)
 check(m.controls.kick_heading(0).normalized().dot(Vector3.RIGHT)>0.99 and m.controls.kick_heading(1).normalized().dot(Vector3.LEFT)>0.99,"per-command input snapshots cannot overwrite each other")
 m.controls.clear_actions()
 # Two additional real touch commands at a side-on broadcast camera.
 for action in ["ARA PAS","ORTA"]:
  receiver=setup(Vector3.FORWARD)
  m.camera.position=Vector3(18,14,0)
  m.camera.look_at(Vector3.ZERO)
  await physics_frame
  touch(action,Vector2.RIGHT)
  check(m.controls.kick_heading(0).normalized().dot(Vector3.FORWARD)>0.99,action+" camera aim")
  m.queue_user_kick(action,m.controls.kick_heading(0),0.5)
  for j in range(5 if action=="ORTA" else 4): m.advance_kick_windup()
  await physics_frame
  check(m.flat(m.ball.linear_velocity).normalized().dot(Vector3.FORWARD)>0.95,action+" real contact direction")
 # Controlled aligned kickoff receiver: input charge and ray are honored.
 m.stop_play("Santra",0,Vector3.ZERO)
 m.taker=m.user
 m.arrange_restart("Santra",0)
 for p in m.players:
  if p!=m.user and p.team==0: p.position=Vector3(-20,0.02,20)
 receiver=m.players[3]
 receiver.position=Vector3(14,0.02,0)
 receiver.velocity=Vector3.ZERO
 m.resume_play(2)
 m.controls.axis=Vector2.RIGHT
 m.controls.pass_power=0.5
 m.controls.actions.append("PAS")
 var kickoff:Dictionary=m.kickoff_plan(true)
 check(kickoff.receiver==receiver and m.flat(kickoff.aim).normalized().dot(Vector3.RIGHT)>0.99,"kickoff chooses aligned receiver without replacing direction")
 m.resume_play(0.016)
 await physics_frame
 check(m.intended_receiver==receiver and m.route_receive_target.is_finite(),"kickoff receiver and actual impulse share route")
 print("PASS_DIRECTION_0141 %d/%d"%[checks-failures,checks])
 m.queue_free()
 await process_frame
 quit(1 if failures else 0)
