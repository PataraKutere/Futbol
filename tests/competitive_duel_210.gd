extends SceneTree
const Duel=preload("res://scripts/competitive_duel.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var m
var checks:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("COMPETITIVE_DUEL "+label)
func isolate()->void:
 m.reset_match_discipline()
 for p in m.players:
  p.position=Vector3(-28,0.02,40 if p.team==0 else -40)
  p.velocity=Vector3.ZERO
  p.stamina=1.0
  p.clear_tackle()
  p.tackle_cooldown=0.0
 m.restart=""
 m.pending_kick.clear()
 m.cooldown=0.0
 m.touch_delay=0.0
 m.claim_lock=0.0
 m.request=0.0
 m.held_time=0.8
func run()->void:
 var exposed:=Duel.station(Vector3(2.1,0,0.0),Vector3.ZERO,Vector3.FORWARD*4,Vector3.FORWARD,Vector3(0,0.12,-0.72),Vector3.FORWARD*4)
 check(exposed.is_finite(),"safe side corridor exists")
 check(not Duel.station(Vector3(0,0,2.0),Vector3.ZERO,Vector3.FORWARD*4,Vector3.FORWARD,Vector3(0,0.12,-0.72),Vector3.FORWARD*4).is_finite(),"rear through-body route rejected")
 check(not Duel.station(Vector3(2.1,0,0),Vector3.ZERO,Vector3.ZERO,Vector3.FORWARD,Vector3(0,1.4,-0.72),Vector3.ZERO).is_finite(),"aerial ball not ground duel")
 Career.session={}
 Profile.current={}
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await physics_frame
 m.set_physics_process(false)
 m.diagnostics_enabled=true
 for side in [1.0,-1.0]:
  isolate()
  var attacker=m.user
  var defender=m.players[12]
  attacker.position=Vector3(0,0.02,0)
  attacker.facing=Vector3.FORWARD
  attacker.velocity=Vector3.FORWARD*4
  defender.position=Vector3(side*2.1,0.02,0)
  m.reset_ball(Vector3(0,0.12,-0.72))
  m.restart=""
  m.ball.freeze=false
  m.cooldown=0.0
  m.ball.linear_velocity=Vector3.FORWARD*4
  m.carrier=attacker
  m.held_by=attacker
  m.held_time=0.8
  m.goal_side_plan.clear()
  var route:=Duel.station(defender.position,attacker.position,attacker.velocity,attacker.facing,m.ball.position,m.ball.linear_velocity)
  var before:Vector3=defender.position
  check(route.is_finite(),"mirrored legal route")
  defender.velocity=m.flat(route-defender.position).normalized()*2.5
  var route_count:int=m.diagnostic_counts.competitive_side_route_frames[defender.team]
  m.team_step(1.0/60)
  check(m.diagnostic_counts.competitive_side_route_frames[defender.team]>route_count,"actual AI presser uses legal side station")
  for i in range(12):
   await physics_frame
   defender.drive(m.flat(route-defender.position).normalized(),true,1.0/60)
  check(defender.position.distance_to(route)<before.distance_to(route),"physical defender approaches station")
  check(m.carrier==attacker,"route alone cannot claim ball")
 for team in [0,1]:
  isolate()
  var actor=m.players[2 if team==0 else 13]
  var opponent=m.players[13 if team==0 else 2]
  var side:float=-1 if team==0 else 1
  actor.position=Vector3(30,0.02,-side*25)
  actor.facing=Vector3(0,0,side)
  opponent.position=actor.position+Vector3(-0.9,0,0.0)
  m.reset_ball(actor.position+Vector3(0,0.1,side*0.6))
  m.restart=""
  m.ball.freeze=false
  m.cooldown=0.0
  m.carrier=actor
  m.held_by=actor
  m.held_time=0.9
  var before:int=m.diagnostic_counts.emergency_clearances[team]
  check(m.try_emergency_clearance(actor,side),"actual trapped defender chooses emergency clearance")
  check(m.diagnostic_counts.emergency_clearances[team]==before+1 and m.restart=="","clearance only scheduled, no fabricated restart")
  for i in range(8):
   m.advance_kick_windup()
   await physics_frame
  for i in range(100):
   await physics_frame
   m.boundary()
   if m.restart!="": break
  check(m.restart=="Taç" and m.taker.team==1-team,"actual clearance crosses touchline")
 m.queue_free()
 await process_frame
 print("COMPETITIVE_DUEL ",checks-failures,"/",checks)
 quit(failures)
