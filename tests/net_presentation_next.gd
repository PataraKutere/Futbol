extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS NET ",label)
	else:
		failures+=1
		push_error("FAIL NET "+label)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var match_scene=load("res://main.tscn").instantiate()
	root.add_child(match_scene)
	await process_frame
	match_scene.set_physics_process(false)
	var nets:Array=match_scene.presentation_goal_nets
	check(nets.size()==2,"two existing goal net nodes")
	var left=nets[0]
	var right=nets[1]
	check(not left.is_processing() and not right.is_processing(),"idle nets have no process cost")
	check(left.get_child(0).mesh.subdivide_width>=20 and left.get_child(0).mesh.subdivide_depth>=6,"real subdivided 3D cloth surface")
	check(left.get_child(0).material_override==right.get_child(0).material_override,"shared materials retained")
	check(not left.goal_crossing(Vector3(0,1,-52.7),Vector3(0,0,20)),"opposite travelling ball rejected")
	check(not right.goal_crossing(Vector3(0,1,52.7),Vector3(0,0,0.2)),"unreachable projected impact rejected")
	var start_score:int=match_scene.score[0]
	match_scene.restart=""
	match_scene.ball.position=Vector3(0,1,-52.8)
	match_scene.ball.linear_velocity=Vector3(0,0,-20)
	match_scene.boundary()
	check(match_scene.score[0]==start_score+1 and match_scene.restart=="Santra","actual goal boundary and restart unchanged")
	check(left.impact_event_count==1 and right.impact_event_count==0,"only scoring end receives visual pulse")
	check(left.active_panel==left.get_child(0) and left.delay>0.0 and left.delay<0.2,"incoming flight targets rear mesh")
	left._process(left.delay+0.08)
	check(float(left.active_panel.get_instance_shader_parameter("impact_age"))>0.06,"pulse advances after projected arrival")
	check(float(left.active_panel.get_instance_shader_parameter("impact_sign"))<0,"deformation travels outward")
	left._process(1.2)
	check(not left.is_processing() and left.active_panel==null and is_zero_approx(float(left.get_child(0).get_instance_shader_parameter("impact_amplitude"))),"damped cloth returns to rest")
	check(right.goal_crossing(Vector3(3.4,1,52.8),Vector3(10,0,12)) and right.active_panel==right.get_child(2),"side-net impact selected for angled entry")
	right.clear_impact()
	check(right.goal_crossing(Vector3(0,2.15,52.8),Vector3(0,9,12)) and right.active_panel==right.get_child(3),"roof impact selected for rising entry")
	right.clear_impact()
	check(match_scene.find_children("*","StaticBody3D",false,false).size()==7,"no new physics colliders")
	var material=match_scene.ball.shell.get_child(0).material_override
	check(material.shader.code.contains("fwidth(nearest)") and material.shader.code.contains("ROUGHNESS=mix"),"ball panel material has filtered seam and surface detail")
	match_scene.queue_free()
	await process_frame
	print("NET_PRESENTATION %d/%d passed"%[checks-failures,checks])
	quit(failures)
