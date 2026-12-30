extends SceneTree
const Player=preload("res://scripts/player.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("MOTION "+label)
func run()->void:
 var p=Player.new()
 root.add_child(p)
 p.setup(0,Vector3.ZERO,false)
 await physics_frame
 # Actual drive accelerates over multiple ticks; gait follows displacement.
 for i in range(20):
  p.drive(Vector3.RIGHT,true,1.0/60.0)
  await physics_frame
 check(p.position.x>0.2 and p.locomotion.cadence>0.5,"physical acceleration drives visual stride")
 check(p.locomotion.load_transfer.is_finite() and p.locomotion.load_transfer.length()<=1.42,"inertial body shift bounded")
 # Actual pitch clamp prevents outward travelling even with outward intent.
 p.position=Vector3(34.5,0.02,0)
 for i in range(8):
  p.drive(Vector3.RIGHT,true,1.0/60.0)
  await physics_frame
 check(absf(p.position.x-34.5)<0.001 and p.locomotion.cadence==0.0,"blocked movement does not moonwalk")
 # Reversal still physically accelerates rather than teleporting.
 var prior:Vector3=p.position
 for i in range(45):
  p.drive(Vector3.LEFT,true,1.0/60.0)
  await physics_frame
 check(p.position.x<prior.x-0.2 and p.position.x>prior.x-6.5 and p.locomotion.cadence>0.5,"reversal moves with bounded physical displacement")
 p.athlete_skeleton.force_update_all_bone_transforms()
 var finite:=true
 for i in range(p.athlete_skeleton.get_bone_count()):
  finite=finite and p.athlete_skeleton.get_bone_global_pose(i).is_finite()
 check(finite,"all weighted transforms finite after pivot")
 p.queue_free()
 await process_frame
 print("MOTION_INERTIA ",checks-failures,"/",checks)
 quit(failures)
