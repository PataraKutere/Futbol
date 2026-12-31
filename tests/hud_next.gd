extends SceneTree
const Loader=preload("res://scripts/scene_loading.gd")
var failed:=0
func check(condition:bool,label:String)->void:
	if condition:
		print("PASS ",label)
	else:
		failed+=1
		push_error("FAIL "+label)

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.set_physics_process(false)
	var h=scene.controls
	check(h.touch_deadzone<0.2 and h.swipe_cancel_radius>100,"separate touch deadzone and swipe cancellation radius")
	h.touch(9,h.btns["ŞUT"]*h.size,true)
	h._process(0.4)
	var drag:=InputEventScreenDrag.new()
	drag.index=9
	drag.position=h.shot_cancel_center
	h._input(drag)
	check(h.gesture_cancelled,"visible target swipe latches cancellation")
	h.touch(9,drag.position,false)
	check(not h.actions.has("ŞUT"),"cancelled gesture never kicks")
	h.touch(10,h.btns["ŞUT"]*h.size,true)
	h._process(0.4)
	h.touch(10,h.btns["ŞUT"]*h.size,false)
	check(h.actions.has("ŞUT") and h.shot_power>=0.5,"normal hold/release still fires")
	h.actions.clear()
	scene.carrier=scene.user
	scene.user.position=Vector3(20,0,-30)
	h.touch(11,h.btns["ORTA"]*h.size,true)
	h._process(0.56)
	check(h.cross_id==11 and h.cross_hold>0.6,"cross charges independently")
	h.touch(11,h.btns["ORTA"]*h.size,false)
	check(h.actions.has("ORTA") and h.cross_power>0.6,"cross reports release power")
	h.actions.clear()
	h.touch(12,h.btns["ŞUT"]*h.size,true)
	var cancel:=InputEventScreenTouch.new()
	cancel.index=12
	cancel.canceled=true
	h._input(cancel)
	check(h.shot_finger==-1 and h.actions.is_empty(),"OS cancellation never queues kick")
	check(h.power_color(0.1)!=h.power_color(0.5) and h.power_color(0.5)!=h.power_color(0.9),"three power colors")
	h.status="GOL!"
	h._process(0.02)
	check(h.toast_text=="GOL!" and h.toast_age<0.1,"goal toast transition")
	check(Loader.open(self,"res://entry.tscn")==OK,"threaded resource request opens UI")
	check(Loader.open(self,"res://entry.tscn")==ERR_BUSY,"duplicate navigation rejected")
	for i in range(300):
		await process_frame
		if get_first_node_in_group("scene_loading_overlay")==null:
			break
	check(get_first_node_in_group("scene_loading_overlay")==null and current_scene!=null and current_scene.scene_file_path=="res://entry.tscn","threaded scene transition completes")
	scene.queue_free()
	await process_frame
	print("HUD_NEXT failures=",failed)
	quit(failed)
