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
