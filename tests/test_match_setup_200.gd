extends SceneTree
const Setup=preload("res://scripts/test_match_setup.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Fatigue=preload("res://scripts/match_fatigue.gd")
var failures:=0
var checks:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(message)
func run()->void:
 var saved_profile:Dictionary={"sentinel":"keep"}
 Profile.current=saved_profile.duplicate()
 Career.session={"sentinel":"keep"}
 Career.current={"sentinel":"keep"}
 Setup.arm({"role":"LB","ovr":99,"height":195,"weight":90,"age":33,"foot":"Sol","own_formation":"3-5-2","enemy_formation":"4-2-3-1","own_rating":85,"enemy_rating":45,"own_gk":93,"enemy_gk":42,"minutes":8,"weather":"Yağmurlu","difficulty":"Zor"})
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 await physics_frame
 m.set_physics_process(false)
 check(not m.career_match and m.match_duration_seconds==480,"test config locks duration outside career")
 check(m.user.identity.role=="LB" and Profile.rating(m.user.identity)==99 and m.user.identity.age==33 and m.user.kick_leg==0,"test body role foot OVR actual")
 check(m.user.identity.height==195 and m.user.identity.weight==90,"physical custom profile")
 check(m.players[10].skill("defense")>m.players[21].skill("defense"),"keeper ratings actual")
 check(m.players[1].skill("speed")>m.players[12].skill("speed"),"roster strength actual")
 check(m.players[0].home.x==-7 and m.players[11].home.x==0,"selected formation anchors")
 check(m.formation_evolution_enabled and m.tactic_profiles[1]=="PRESS","formation evolution and opponent policy")
 check(m.test_weather=="Yağmurlu" and m.has_node("TestMatchRain"),"weather actual render node")
 check(Profile.current==saved_profile and Career.session=={"sentinel":"keep"} and Career.current=={"sentinel":"keep"},"career untouched")
 check(Setup.pending.is_empty(),"single use")
 var sprint:=1.0
 for i in range(60*30): sprint=Fatigue.step(sprint,1.0/60,1.0,0.96,"CM",1.0,true,false)
 check(sprint>0.35 and sprint<0.7,"55 OVR sustained sprint avoids rapid exhaustion")
 var longer:=1.0
 for i in range(60*60): longer=Fatigue.step(longer,1.0/60,0.5,0.96,"CM",1.0,true,false)
 check(absf(longer-sprint)<0.01,"duration-aware fatigue")
 var recovery:=Fatigue.step(sprint,10,1,0.96,"CM",0.1,false,false)
 check(recovery>sprint,"recovery at low effort")
 m.queue_free()
 await process_frame
 var entry=load("res://entry.tscn").instantiate()
 root.add_child(entry)
 current_scene=entry
 await process_frame
 entry.open_settings()
 var open:Button=entry.find_child("CustomTestMatch",true,false)
 check(is_instance_valid(open),"actual settings exposes custom test entry")
 open.pressed.emit()
 var form:VBoxContainer=entry.find_child("TestMatchForm",true,false)
 check(form.visible and form.get_child_count()>=15,"actual editable match options")
 var launch:Button=entry.find_child("LaunchCustomTestMatch",true,false)
 launch.pressed.emit()
 for i in range(600):
  await process_frame
  if is_instance_valid(current_scene) and "test_match_config" in current_scene: break
 check(is_instance_valid(current_scene) and "test_match_config" in current_scene and not current_scene.test_match_config.is_empty() and not current_scene.career_match,"actual menu launch creates unsaved match")
 print("TEST_MATCH_SETUP_200 ",checks-failures,"/",checks)
 quit(failures)
