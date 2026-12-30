extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var failures:=0
var checks:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("RECEIVE SPACE "+label)
func run()->void:
 Career.session={}
 Profile.current={}
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(4): await physics_frame
 m.set_physics_process(false)
 for i in m.players.size():
  var p=m.players[i]
  p.position=Vector3(29.0 if i%2==0 else -29.0,0.02,45.0)
  p.velocity=Vector3.ZERO
  p.slide_time=0.0
  p.slide_recovery=0.0
 var runner:CharacterBody3D=m.players[3]
 m.user.position=Vector3(0,0.02,0.6)
 runner.position=Vector3(3.0,0.02,-1.0)
 runner.facing=Vector3.FORWARD
 m.restart=""
 m.reset_ball(Vector3(0,0.12,0))
 m.ball.freeze=false
 m.carrier=m.user
 m.cooldown=0
 m.touch_delay=0
 m.held_time=0.9
 await physics_frame
 m.queue_user_kick("PAS",Vector3.FORWARD,0.5)
 for i in range(4): m.advance_kick_windup()
 await physics_frame
 check(m.intended_receiver==null and absf(m.ball.linear_velocity.x)<0.1 and m.ball.linear_velocity.z<0,"free direction never redirected to a teammate")
 var ball_start:Vector3=m.ball.position
 var original:Vector3=runner.position
 var manual:Vector3=m.user.position
 for i in range(12):
  m.team_step(1.0/60.0)
  await physics_frame
 check(runner.position.distance_to(original)>0.2 and runner.velocity.length()>1.0,"off-ball supporting player really runs")
 check(m.user.position.is_equal_approx(manual),"AI does not drive manual athlete")
 # Let the real free-space pass coast, with no possession or ball correction.
 for i in range(300):
  await physics_frame
  if m.flat(m.ball.linear_velocity).length()<0.20: break
 var travel:float=m.flat(m.ball.position-ball_start).length()
 check(travel>5.0 and travel<16.0,"unreceived normal pass stops within recoverable distance")
 # An unintended teammate can control an actual boot contact, but not from afar.
 m.reset_ball(Vector3(0,0.12,-8))
 m.ball.freeze=false
 m.carrier=null
 m.release_player=m.user
 m.intended_receiver=null
 m.ground_pass_active=true
 m.pass_awaited=true
 m.last_pass_side=0
 m.touch_delay=0
 runner.position=Vector3(0,0.02,-8.72)
 runner.velocity=Vector3(0,0,-2)
 m.ball.linear_velocity=Vector3(0,0,-14)
 var before:Vector3=m.ball.position
 var completed:int=m.match_pass_completed[0]
 m.update_carrier(1.0/60.0)
 check(m.carrier==runner and m.match_pass_completed[0]==completed+1,"real supporting boot contact counts once")
 check(m.ball.position.is_equal_approx(before) and m.touch_settle_owner==runner,"first touch impulse and settlement without teleport")
 m.queue_free()
 await process_frame
 print("RECEIVE_SPACE ",checks-failures,"/",checks)
 quit(failures)
