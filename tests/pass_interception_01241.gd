extends SceneTree
# 240 constant-run and 80 automatic-run live rigid-body flights through actual match input and windup.
# Suppress possession only for the measurement; no ball transform correction.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Pref=preload("res://scripts/control_preferences.gd")
const DT:=1.0/60.0
var m
var failures:=0
var cases:=0
var stationary_max:=0.0
var moving_max:=0.0
var time_max:=0.0
func _initialize()->void:
 run.call_deferred()
func check(ok:bool,label:String)->void:
 if not ok:
  failures+=1
  push_error("PASS_INTERCEPT "+label)
func setup(direction:Vector3,distance:float,motion:int)->CharacterBody3D:
 for i in m.players.size():
  var p=m.players[i]
  p.position=Vector3(32.0 if i%2==0 else -32.0,0.02,48.0 if i%4<2 else -48.0)
  p.velocity=Vector3.ZERO
  p.slide_time=0.0
  p.slide_recovery=0.0
  p.stamina=1.0
  for stat in ["pass","speed","physical","dribble"]: p.identity[stat]=60
 var receiver:CharacterBody3D=m.players[3]
 var origin:=direction*-6.0
 m.user.position=origin-direction*0.6+Vector3.UP*0.02
 m.user.facing=direction
 receiver.position=origin+direction*distance+Vector3.UP*0.02
 var side:=direction.rotated(Vector3.UP,PI/2.0)
 var velocity:=Vector3.ZERO
 match motion:
  1: velocity=side*2.5
  2: velocity=direction*3.0
  3: velocity=-direction*2.0
 receiver.velocity=velocity
 receiver.facing=velocity.normalized() if motion!=0 else direction
 m.restart=""
 m.reset_ball(origin+Vector3.UP*0.12)
 m.ball.freeze=false
 m.carrier=m.user
 m.cooldown=0.0
 m.touch_delay=0.0
 m.claim_lock=0.0
 m.held_time=0.9
 m.flagged.clear()
 m.through_request=false
 m.redirect_ready=false
 m.ai_targets.clear()
 return receiver
func flight(direction:Vector3,distance:float,action:String,motion:int,automatic_run:bool=false)->void:
 cases+=1
 var label:="%s %sm axis=%s motion=%s auto=%s"%[action,distance,direction,motion,automatic_run]
 var receiver:=setup(direction,distance,motion)
 await physics_frame
 var velocity:=receiver.velocity
 m.queue_user_kick(action,direction,0.5)
 for i in range(4): m.advance_kick_windup()
 if not m.ground_pass_active or m.intended_receiver!=receiver or m.carrier!=null:
  check(false,label+" wrong receiver/release")
  return
 var planned:Vector3=m.route_receive_target
 var arrival:float=m.route_receive_remaining
 var origin:Vector3=m.flat(m.ball.position)
 var previous:Vector3=origin-m.flat(receiver.position)
 var best:=previous.length()
 var best_time:=0.0
 var move_input:Vector3=velocity/(5.0*receiver.skill("speed"))
 for tick in range(1,240):
  await physics_frame
  if automatic_run:
   # Use the production team runner and the same clock as update_carrier.
   # Suppress possession only for measurement, as in the original matrix.
   m.route_receive_remaining=maxf(0.0,m.route_receive_remaining-DT)
   m.team_step(DT)
  else:
   receiver.drive(move_input,false,DT)
  var relative:Vector3=m.flat(m.ball.position-receiver.position)
  var segment:=relative-previous
  var fraction:=clampf(-previous.dot(segment)/maxf(0.000001,segment.length_squared()),0.0,1.0)
  var gap:=previous.lerp(relative,fraction).length()
  if gap<best:
   best=gap
   best_time=(tick-1+fraction)*DT
  previous=relative
  if tick*DT>arrival+0.40: break
 if motion==0: stationary_max=maxf(stationary_max,best)
 else: moving_max=maxf(moving_max,best)
 time_max=maxf(time_max,absf(best_time-arrival))
 check(best<=(0.30 if motion==0 else 0.75),label+" physical miss="+str(best))
 check(absf(best_time-arrival)<=0.16,label+" timing error="+str(absf(best_time-arrival)))
 check((planned-origin).normalized().dot(direction)>=0.67,label+" outside joystick sector")
 print("PASS_CASE ",JSON.stringify({"action":action,"auto":automatic_run,"distance":distance,"axis":str(direction),"motion":motion,"gap":best,"time":best_time,"planned_time":arrival}))
func targeted_cases()->void:
 # A closer teammate outside the indicated sector must not steal the pass.
 var receiver:=setup(Vector3.FORWARD,20.0,1)
 m.players[4].position=Vector3(4,0.02,6)
 await physics_frame
 check(m.select_pass_receiver(m.user,false,Vector3.FORWARD)==receiver,"joystick selects moving intended receiver, not nearer sideways decoy")
 m.queue_user_kick("PAS",Vector3.FORWARD,0.5)
 var old:Vector3=m.pending_kick.target
 receiver.velocity=Vector3.RIGHT*3.0
 for i in range(4): m.advance_kick_windup()
 check(m.intended_receiver==receiver and m.route_receive_target.x>0.0 and old.x<0.0,"contact recomputes changed run direction")
 # No eligible receiver in the direction: user still plays into space.
 receiver=setup(Vector3.FORWARD,10.0,0)
 for p in m.players:
  if p.team==0 and p!=m.user: p.position=Vector3(-20,0.02,10)
 await physics_frame
 m.queue_user_kick("ARA PAS",Vector3.RIGHT,0.5)
 for i in range(4): m.advance_kick_windup()
 await physics_frame
 check(m.intended_receiver==null and m.ball.linear_velocity.x>0.0 and absf(m.ball.linear_velocity.z)<0.05,"open space obeys joystick with no false recipient")
func run()->void:
 Career.session={}
 Profile.current={}
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(4): await physics_frame
 m.set_physics_process(false)
 var old:=Pref.get_assist("pass")
 Pref.set_assist("pass",Pref.ASSIST_OFF)
 await targeted_cases()
 if "--targeted-only" in OS.get_cmdline_user_args():
  Pref.set_assist("pass",old)
  quit(0 if failures==0 else 1)
  return
 for direction in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
  for distance in [5.0,10.0,15.0,20.0,30.0]:
   for action in ["PAS","SERT PAS","ARA PAS"]:
    for motion in range(4):
     await flight(direction,distance,action,motion)
 check(cases==240,"complete original constant-run test matrix")
 print("PASS_INTERCEPT_RESULT ",JSON.stringify({"scenarios":cases,"failures":failures,"stationary_max_m":stationary_max,"moving_max_m":moving_max,"time_error_max_s":time_max}))
 # The automatic through pass deliberately invites a new run rather than
 # freezing the previous velocity. Exercise the actual AI movement with
 # the original physical miss and arrival thresholds, not looser limits.
 Pref.set_assist("pass",Pref.ASSIST_AUTO)
 stationary_max=0.0
 moving_max=0.0
 time_max=0.0
 for direction in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
  for distance in [5.0,10.0,15.0,20.0,30.0]:
   for motion in range(4):
    await flight(direction,distance,"ARA PAS",motion,true)
 check(cases==320,"original 240 plus automatic 80 through runs")
 print("PASS_AUTO_INTERCEPT_RESULT ",JSON.stringify({"scenarios":80,"failures":failures,"stationary_max_m":stationary_max,"moving_max_m":moving_max,"time_error_max_s":time_max}))
 Pref.set_assist("pass",old)
 m.queue_free()
 await process_frame
 quit(0 if failures==0 else 1)
