extends SceneTree
const Setup=preload("res://scripts/test_match_setup.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
var m:Node3D
var p:CharacterBody3D
var waypoint:=0
var points:=[Vector3(23,0,-36),Vector3(23,0,36),Vector3(-23,0,36),Vector3(-23,0,-36)]
var rows:Array[Dictionary]=[]
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error("STAMINA_CYCLES "+label)
func phase(label:String,seconds:float,sprint:bool,effort:float)->Dictionary:
 var before:float=p.stamina
 var speed_sum:=0.0
 var min_stamina:=1.0
 var max_speed:=0.0
 var speed_changes:=0
 var was_fast:=false
 for i in range(roundi(seconds*60)):
  await physics_frame
  var offset:Vector3=m.flat(points[waypoint]-p.position)
  if offset.length()<3.0:
   waypoint=(waypoint+1)%points.size()
   offset=m.flat(points[waypoint]-p.position)
  p.drive(offset.normalized()*effort,sprint,DT)
  var speed:float=m.flat(p.velocity).length()
  speed_sum+=speed
  max_speed=maxf(max_speed,speed)
  min_stamina=minf(min_stamina,p.stamina)
  var fast:=speed>5.3
  if i>20 and fast!=was_fast: speed_changes+=1
  was_fast=fast
 var row:Dictionary={"label":label,"start":before,"end":p.stamina,"min":min_stamina,"mean_speed":speed_sum/maxf(1,seconds*60),"max_speed":max_speed,"speed_band_changes":speed_changes,"position":[p.position.x,p.position.z]}
 rows.append(row)
 print("STAMINA_PHASE ",JSON.stringify(row))
 return row
func run()->void:
 Profile.current={}
 Career.session={}
 Setup.arm({"role":"CM","ovr":55,"minutes":4})
 m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await physics_frame
 m.set_physics_process(false)
 p=m.user
 for mate in m.players:
  if mate!=p:
   mate.collision_layer=0
   mate.collision_mask=0
   mate.position=Vector3(31,0.02,49)
 p.identity.stamina=55
 p.identity.speed=60
 p.position=Vector3(-23,0.02,-36)
 p.stamina=1.0
 p.velocity=Vector3.ZERO
 var first:=await phase("sprint1",15,true,1.0)
 var jog:=await phase("jog1",15,false,1.0)
 var rest:=await phase("rest1",10,false,0.0)
 var second:=await phase("sprint2",15,true,1.0)
 var second_jog:=await phase("jog2",15,false,1.0)
 var second_rest:=await phase("rest2",10,false,0.0)
 p.stamina=0.05
 var depleted:=await phase("held_depleted",15,true,1.0)
 var sustained:=await phase("held_sprint",35,true,1.0)
 p.stamina=1.0
 p.velocity=Vector3.ZERO
 var half_end:=1.0
 for cycle in range(4):
  await phase("half_sprint_%d"%cycle,12,true,1.0)
  var half_jog:=await phase("half_jog_%d"%cycle,18,false,1.0)
  half_end=float(half_jog.end)
 if "--baseline" not in OS.get_cmdline_user_args():
  check(float(first.end)<0.85 and float(first.end)>0.65,"55 stamina still drains during sprint")
  check(float(jog.end)-float(jog.start)>0.075,"actual full jog restores useful stamina")
  check(float(rest.end)-float(rest.start)>0.15,"standing recovers faster than jog")
  check(float(second.end)<float(second.start) and float(second_jog.end)>float(second_jog.start),"second effort/recovery cycle works")
  check(float(second_rest.end)>0.80,"repeated mixed effort remains playable")
  check(float(depleted.end)>0.10 and float(depleted.max_speed)<5.3,"exhausted held sprint recovers while jogging without immediate sprint flicker")
  check(float(sustained.min)<0.30 and float(sustained.mean_speed)<7.2,"held sprint never grants infinite high-speed motion")
  check(half_end>0.45 and half_end<0.75,"real 120s mixed first-half effort remains playable without full recovery")
  m.clock=120.0
  m.half=false
  m.finish_current_period()
  var expected:float=half_end+(1.0-half_end)*0.15*clampf(p.skill("stamina"),0.7,1.4)
  check(m.half and m.restart=="Santra" and is_equal_approx(p.stamina,expected),"actual halftime restores bounded energy once")
  print("STAMINA_HALFTIME ",JSON.stringify({"before":half_end,"after":p.stamina}))
  var after_break:float=p.stamina
  for tick in range(10):
   await physics_frame
  check(is_equal_approx(p.stamina,after_break),"pause/restart cannot farm halftime recovery")
 print("STAMINA_CYCLES ",checks-failures,"/",checks)
 m.queue_free()
 await process_frame
 quit(failures)
