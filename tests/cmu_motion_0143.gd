extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const AnimBridge=preload("res://scripts/player_anim_bridge.gd")
const Data=preload("res://scripts/cmu_motion_data.gd")
const Motion=preload("res://scripts/cmu_motion.gd")
const DT:=1.0/60.0
var failures:=0
var checks:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if ok: print("PASS CMU_MOTION ",label)
 else:
  failures+=1
  push_error("FAIL CMU_MOTION "+label)
func run()->void:
 Career.session={}
 Profile.current={}
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(3): await physics_frame
 m.set_physics_process(false)
 var p:CharacterBody3D=m.user
 check(Data.CLIPS.size()==5 and Data.JOINT_COUNT==11,"three captured kick variants and two captured upper-body cycles")
 var valid:=true
 for clip in Data.CLIPS:
  for segment in Data.CLIPS[clip]:
   for row in Data.CLIPS[clip][segment]:
    if row.size()!=44: valid=false
    for j in range(0,row.size(),4):
     var q:=Quaternion(row[j],row[j+1],row[j+2],row[j+3])
     if not q.is_finite() or absf(q.length()-1)>0.002: valid=false
 check(valid,"all imported sample rotations finite and normalized")
 var right:=Motion.sample("10_01","wind",0.33,6)
 var left:=Motion.sample("10_01","wind",0.33,1,true)
 check(left.is_equal_approx(Quaternion(right.x,-right.y,-right.z,right.w)),"left foot uses genuine mirrored motion")
 check(Motion.sample("10_01","wind",0.2,6).angle_to(Motion.sample("10_01","wind",0.8,6))>0.1,"real kick movement changes with phase")
 check(Motion.sample("10_01","wind",0.9,6).angle_to(Motion.sample("10_02","wind",0.9,6))>0.01,"different real soccer trials retain distinct poses")
 m.restart=""
 m.reset_ball(Vector3(0,0.12,-5))
 m.ball.freeze=false
 p.position=Vector3(0,0.02,-4.4)
 p.facing=Vector3.FORWARD
 p.velocity=Vector3.ZERO
 p.kick_leg=1
 m.carrier=p
 m.cooldown=0.0
 m.touch_delay=0.0
 m.controls.clear_actions()
 m.queue_user_kick("ŞUT",Vector3.FORWARD,0.66)
 check(not m.pending_kick.is_empty(),"normal shot queued through real physics action")
 var start:Vector3=p.position
 var kick_frames:int=p.mocap_kick_frames
 for i in range(3):
  m.advance_kick_windup()
  p.animate(DT,0.0)
 check(p.mocap_kick_frames>kick_frames and p.mocap_weight>0 and p.mocap_clip_id.begins_with("10_"),"captured windup really drives live actor")
 if "--render-proof" in OS.get_cmdline_user_args():
  var old_transform:Transform3D=m.camera.global_transform
  var old_fov:float=m.camera.fov
  m.camera.global_position=p.position+Vector3(3.8,2.1,3.5)
  m.camera.look_at(p.position+Vector3.UP*0.9)
  m.camera.fov=49
  for i in range(4): await process_frame
  await RenderingServer.frame_post_draw
  var image:Image=root.get_texture().get_image()
  var visible_scene:=false
  if not image.is_empty() and image.get_width()>0 and image.get_height()>0:
   var first:=image.get_pixel(0,0)
   for y in range(0,image.get_height(),maxi(1,image.get_height()/8)):
    for x in range(0,image.get_width(),maxi(1,image.get_width()/8)):
     var c:=image.get_pixel(x,y)
     if absf(c.r-first.r)+absf(c.g-first.g)+absf(c.b-first.b)>0.15: visible_scene=true
  check(visible_scene,"Mobile Vulkan renders live retargeted athlete")
  print("CMU_VULKAN ",image.get_width(),"x",image.get_height()," driver=",RenderingServer.get_current_rendering_driver_name())
  m.camera.global_transform=old_transform
  m.camera.fov=old_fov

 check(m.carrier==p and m.ball.linear_velocity.length()<0.5,"no early ball impulse during captured windup")
 var contacts:int=p.anim_bridge.contacts
 while not m.pending_kick.is_empty(): m.advance_kick_windup()
 await physics_frame
 check(m.carrier==null and p.anim_bridge.contacts==contacts+1 and m.ball.linear_velocity.length()>10,"existing single contact event applies the real shot")
 var old_frames:int=p.mocap_kick_frames
 for i in range(8): p.animate(DT,0.0)
 check(p.mocap_kick_frames>old_frames and p.mocap_clip_id.begins_with("10_"),"captured follow-through used after impact")
 check(p.position.distance_to(start)<0.04,"captured kick introduces no physical root translation")
 p.anim_bridge.clear()
 p.animate(DT,0.0)
 check(p.mocap_clip_id=="" and p.mocap_weight==0.0,"mocap ends after action clear")
 var gait_frames:int=p.mocap_gait_frames
 p.locomotion.direction=Vector2(1,0)
 for i in range(20): p.animate(DT,5.0,Vector3.FORWARD*5.0)
 check(p.mocap_gait_frames>gait_frames and p.mocap_clip_id=="run","actual imported running upper-body cycle used")
 check(p.position.distance_to(start)<0.04,"gait sample does not move physical body")
 p.animate(DT,0.0)
 check(p.mocap_weight==0.0,"idle does not play a running clip")
 p.anim_bridge.trigger(AnimBridge.Action.SHOOT,.35,.8,0,"PLASE")
 p.animate(DT,0.0)
 check(p.mocap_clip_id=="","unmatched finesse technique retains prior procedural animation")
 print("CMU_MOTION_0143 ",checks-failures,"/",checks)
 m.queue_free()
 await process_frame
 quit(1 if failures else 0)
