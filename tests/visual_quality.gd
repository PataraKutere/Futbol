extends SceneTree

const Ads=preload("res://scripts/stadium_ads.gd")
var fails:=0
func check(ok:bool, label:String) -> void:
	if ok:
		print("PASS ",label)
	else:
		push_error("FAIL "+label)
		fails+=1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	var ads=Ads.create()
	m.add_child(ads)
	var batch:MultiMesh=ads.multimesh
	check(batch.instance_count==24 and batch.use_custom_data,"single instanced batch of 24 ads")
	check(batch.mesh.material is ShaderMaterial,"shared atlas material")
	check(batch.mesh.material.get_shader_parameter("atlas").get_size()==Vector2(1024,384),"artwork dimensions")
	check(is_equal_approx(Ads.board_transform(-1,0).origin.x,-35.9),"west boards flush")
	check(is_equal_approx(Ads.board_transform(1,0).origin.x,35.9),"east boards flush")
	check(is_equal_approx(Ads.tile_data(2).r,1.0),"custom tile selection")
	if DisplayServer.get_name()!="headless":
		check(batch.get_instance_transform(0).is_equal_approx(Ads.board_transform(-1,0)),"renderer board transformation")
		check(is_equal_approx(batch.get_instance_custom_data(2).r,1.0),"renderer tile data")
	# Live LED movement must follow the node's actual processing clock, not
	# global shader TIME (which continues during a pause).
	var ads_material:=batch.mesh.material as ShaderMaterial
	var first_phase:float=ads_material.get_shader_parameter("sweep_phase")
	for i in 3: await process_frame
	var live_phase:float=ads_material.get_shader_parameter("sweep_phase")
	check(not is_equal_approx(first_phase,live_phase),"live LED sweep advances")
	var old_mode:Node.ProcessMode=m.process_mode
	m.process_mode=Node.PROCESS_MODE_DISABLED
	for i in 3: await process_frame
	check(is_equal_approx(live_phase,float(ads_material.get_shader_parameter("sweep_phase"))),"paused LED sweep stays fixed")
	m.process_mode=old_mode
	for i in 3: await process_frame
	check(not is_equal_approx(live_phase,float(ads_material.get_shader_parameter("sweep_phase"))),"resumed LED sweep advances")
	var hud=m.controls
	var button:Rect2=hud.telemetry_button()
	hud.touch(100,button.get_center(),true)
	check(hud.telemetry_enabled,"touch toggles performance on")
	for i in range(24):
		hud.record_frame(0.019)
	hud.record_frame(0.055)
	check(is_equal_approx(hud.telemetry_p95,19.0),"p95 actual samples")
	var lines:PackedStringArray=hud.telemetry_lines()
	check(lines.size()==3 and lines[1].contains("AI 21"),"active footballer count")
	await process_frame
	hud.touch(101,button.get_center(),true)
	check(not hud.telemetry_enabled and hud.frame_ms.is_empty(),"touch toggles off and clears samples")
	check(hud.camera_button().end.x < hud.career_button().position.x,"camera and career controls separated")
	check(hud.career_button().end.x < hud.telemetry_button().position.x,"career and performance controls separated")
	m.queue_free()
	await process_frame
	print("VISUAL_QUALITY failures=",fails)
	quit(fails)
