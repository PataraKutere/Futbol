extends SceneTree
# A genuine 20:9 live match capture, exclusively renderer-side QA.
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const OUT:="user://visual_live_020/"
var failed:=false
func _initialize()->void: run.call_deferred()
func capture(label:String)->void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty() or image.get_size()!=Vector2i(1600,720):
		failed=true
		push_error("LIVE_VISUAL_020 invalid actual 20:9 framebuffer")
		return
	if image.save_png(OUT+label+".png")!=OK:
		failed=true
		push_error("LIVE_VISUAL_020 write failed "+label)
	print("LIVE_VISUAL_020 ",label," ",image.get_size()," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
func run()->void:
	if RenderingServer.get_rendering_device()==null or RenderingServer.get_current_rendering_driver_name()!="vulkan": quit(1); return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	OS.set_environment("FUTBOL_MATCH_SEED","202601")
	Career.session={}
	Profile.current=Profile.defaults()
	Profile.current.first="EDO"
	Profile.current.last="Test"
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	# Let actual kickoff/AI physics progress under a human-style joystick input.
	for i in 180:
		await physics_frame
		if m.restart=="Santra" and m.taker==m.user and not m.controls.actions.has("PAS"):
			m.controls.axis=Vector2(0,1)
			m.controls.pass_power=0.5
			m.controls.actions.append("PAS")
		elif m.restart=="" and i%6==0:
			var delta:Vector3=m.ball.position-m.user.position
			var heading:=Vector2(delta.x,delta.z)
			m.controls.axis=Vector2(0.12,-0.85) if m.carrier==m.user else heading.normalized()
	m.set_physics_process(false)
	m.ball.freeze=true
	m.controls.axis=Vector2.ZERO
	m.camera_step(1.0/60.0)
	print("LIVE_VISUAL_020 actual clock=",m.clock," score=",m.score," players=",m.players.size())
	if m.clock<=0.0 or m.players.size()!=22: failed=true
	m.apply_atmosphere("day")
	await capture("live_day_20x9")
	m.apply_atmosphere("night")
	await capture("live_night_20x9")
	m.apply_atmosphere("sunset")
	await capture("live_sunset_20x9")
	m.apply_atmosphere("day")
	var clock_before:float=m.clock
	var ball_before:Vector3=m.ball.position
	var rng_before:int=m.match_rng.state
	m.controls.mode=1
	m.previous_mode=-1
	m.camera_step(0.0)
	await capture("live_broadcast_20x9")
	m.controls.mode=2
	m.previous_mode=-1
	m.camera_step(0.0)
	await capture("live_close_20x9")
	if not is_equal_approx(m.clock,clock_before) or m.ball.position!=ball_before or m.match_rng.state!=rng_before:
		failed=true
		push_error("LIVE_VISUAL_020 presentation altered simulation")
	m.queue_free()
	await process_frame
	quit(1 if failed else 0)
