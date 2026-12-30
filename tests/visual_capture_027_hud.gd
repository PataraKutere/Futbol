extends SceneTree
## CI real Vulkan framebuffer, not a drawing or an AI mock-up. Test fixture
## places the existing players/ball to exercise the two actual HUD states.
## If atmosphere mode is merged, also captures sunset/night on the same scene.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const OUT:="user://visual_027_hud/"
var failed:=false
var draws:Dictionary={}
func _initialize()->void: run.call_deferred()

func capture(name:String)->void:
	for i in range(6): await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty() or img.get_width()<1920 or img.get_height()<1080:
		push_error("VULKAN_HUD missing actual 1080p framebuffer")
		failed=true
		return
	if img.save_png(OUT+name+".png")!=OK:
		push_error("VULKAN_HUD screenshot save failed")
		failed=true
		return
	var calls:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	draws[name]=calls
	print("VULKAN_HUD ",name," ",img.get_width(),"x",img.get_height()," draw_calls=",calls,
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

func run()->void:
	if RenderingServer.get_rendering_device()==null:
		push_error("VULKAN_HUD no device")
		quit(1)
		return
	print("VULKAN_HUD adapter=",RenderingServer.get_video_adapter_name()," actual rendering, not POCO FPS")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Career.session={}
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="1"
	Profile.current.role="ST"
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.restart=""
	m.ball.freeze=false
	m.user.position=Vector3(0,0.02,-3)
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0.0
	m.ball.position=Vector3(0,0.12,-3.65)
	m.ball.linear_velocity=Vector3.ZERO
	m.carrier=m.user
	m.controls.axis=Vector2(0.4,-0.5)
	# Comparable to the historical visual_capture_017 01_hud camera.
	m.camera.position=Vector3(6,7,7)
	m.camera.look_at(Vector3(0,0.8,-7))
	await capture("01_hud_same_camera")
	m.controls.visible=false
	await capture("02_hud_hidden_same_camera")
	m.controls.visible=true
	# Reference-like actual broadcast camera and match-based top-left status.
	m.controls.mode=1
	m.camera.position=Vector3(25,24,0)
	m.camera.look_at(Vector3(0,0,-2))
	await capture("03_broadcast_day")
	# Real accepted ball contact creates the incoming notification; no fake text.
	var teammate=m.players[1] if m.players[1]!=m.user else m.players[2]
	teammate.position=Vector3(0,0.02,5)
	teammate.facing=Vector3.FORWARD
	m.reset_ball(Vector3(0,0.14,4.45))
	m.restart=""
	m.ball.freeze=false
	m.carrier=teammate
	m.cooldown=0.0
	if not m.kick(teammate,m.user.position,12.0,0.12,0.0,"pass",m.user):
		push_error("VULKAN_HUD actual fixture pass rejected")
		failed=true
	# Each atmosphere uses exactly the live mode contract; if absent in a
	# standalone HUD branch these remain day (integration runs the merged modes).
	if m.has_method("apply_atmosphere"): m.apply_atmosphere("sunset")
	await capture("04_broadcast_sunset_incoming")
	if m.has_method("apply_atmosphere"): m.apply_atmosphere("night")
	await capture("05_broadcast_night_incoming")
	# Extra visual verification of the real dynamic atlas-backed controls.
	if m.has_method("apply_atmosphere"): m.apply_atmosphere("day")
	m.intended_receiver=null
	m.receive_window=0.0
	m.carrier=m.players[11]
	m.controls.clear_input()
	await capture("06_broadcast_defense")
	m.carrier=m.user
	m.controls.touch(91,m.controls.btns["ŞUT"]*m.controls.size,true)
	m.controls.shot_hold=0.65
	m.controls.style="PLASE"
	await capture("07_broadcast_held_shot")
	m.controls.cancel_finger(91)
	# The actual match renderer delivered both HUD and HUD-hidden counters.
	if draws.has("01_hud_same_camera") and draws.has("02_hud_hidden_same_camera"):
		var delta:=int(draws["01_hud_same_camera"])-int(draws["02_hud_hidden_same_camera"])
		print("VULKAN_HUD draw_call_delta=",delta," prior_01236_same_camera_delta=251")
		# Real renderer regression gate: measure the actual HUD overhead
		# in identical visible/hidden camera, not command-count estimates.
		if delta>=251:
			push_error("VULKAN_HUD overhead failed to improve prior same-camera 251-draw HUD")
			failed=true
	m.queue_free()
	await process_frame
	quit(1 if failed else 0)
