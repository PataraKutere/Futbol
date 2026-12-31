extends SceneTree
const Preferences=preload("res://scripts/control_preferences.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Replay=preload("res://scripts/match_replay.gd")
const Football=preload("res://scripts/football.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CAMERA_017 ",label)
	else:
		failures+=1
		push_error("FAIL CAMERA_017 "+label)

func tap(h:Control,pos:Vector2,id:int)->void:
	h.touch(id,pos,true)
	h.touch(id,pos,false)

func run()->void:
	var old_p:=Profile.current.duplicate(true)
	var old_c:=Career.current.duplicate(true)
	var old_session:=Career.session.duplicate(true)
	var had_config:=FileAccess.file_exists(Preferences.FILE)
	var old_config:=FileAccess.get_file_as_bytes(Preferences.FILE) if had_config else PackedByteArray()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Preferences.FILE))
	check(Preferences.get_camera_mode()==0,"legacy config preserves original following camera")
	check(Preferences.set_camera_mode(-1)==ERR_INVALID_PARAMETER and Preferences.set_camera_mode(4)==ERR_INVALID_PARAMETER,"invalid angle rejected")
	Preferences.set_render_fps(60)
	Preferences.set_match_minutes(4)
	Preferences.set_percent(105)
	var menu=load("res://entry.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.open_settings()
	await process_frame
	var choice:OptionButton=menu.find_child("MatchCameraMode",true,false)
	check(choice!=null and choice.item_count==4 and menu.settings_window.is_ancestor_of(choice),"camera choices inside actual opened settings")
	choice.select(3)
	choice.item_selected.emit(3)
	check(Preferences.get_camera_mode()==3 and Preferences.get_percent()==105,"selected camera persists without overwriting touch size")
	menu.queue_free()
	await process_frame
	var reopened=load("res://entry.tscn").instantiate()
	root.add_child(reopened)
	await process_frame
	check(reopened.find_child("MatchCameraMode",true,false).selected==3,"main menu restores default tactical mode")
	reopened.queue_free()
	await process_frame
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var h:Control=m.controls
	check(h.mode==3,"actual new match reads saved default camera")
	m.restart=""
	m.user.position=Vector3(0,0.02,0)
	m.ball.position=Vector3(12,0.12,-12)
	m.carrier=null
	m.previous_mode=-1
	m.camera_step(0.0)
	var wide_height:float=m.camera.position.y
	var wide_lens:float=m.camera.fov
	check(wide_height>24 and wide_lens>=64 and m.camera.is_position_in_frustum(m.user.position+Vector3.UP),"wide camera shows user with tactical height")
	var rng:int=m.match_rng.state
	var clock:float=m.clock
	var score:Array=m.score.duplicate()
	var ball_pos:Vector3=m.ball.position
	var ball_velocity:Vector3=m.ball.linear_velocity
	for mode in [0,1,2,3]:
		tap(h,h.camera_button().get_center(),100+mode)
		check(h.mode==mode and m.previous_mode==mode,"HUD pill switches actual view immediately "+str(mode))
		var right:Vector3=h.camera_pitch_axis(Vector2.RIGHT)
		var down:Vector3=h.camera_pitch_axis(Vector2.DOWN)
		check(absf(right.dot(down))<0.001 and is_equal_approx(right.length(),1.0) and right.dot(m.camera.global_basis.x)>0.90,"manual input follows visible pitch basis "+str(mode))
	check(m.clock==clock and m.score==score and m.match_rng.state==rng and m.ball.position==ball_pos and m.ball.linear_velocity==ball_velocity,"camera cycling does not touch football simulation")
	check(Preferences.get_camera_mode()==3 and h.mode==3,"in-match angle does not overwrite next-game default")
	# Actual free kick owns its camera even if live mode cycling is requested.
	m.stop_play("Serbest vuruş",0,Vector3(0,0,-30))
	m.resume_play(DT)
	var piece_view:Transform3D=m.camera.global_transform
	tap(h,h.camera_button().get_center(),105)
	check(h.mode==0 and m.camera.global_transform.is_equal_approx(piece_view),"set piece camera unaffected by live mode switch")
	m.restart=""
	m.ball.freeze=false
	m.previous_mode=-1
	m.camera_step(DT)
	check(m.previous_mode==0 and m.camera.global_transform!=piece_view,"next live tick restores selected view")
	# Real recorded animated rig and actual struck ball path; replay only
	# picks a different virtual camera, never moves the authoritative bodies.
	var replay:Node3D=m.match_replay
	var p:CharacterBody3D=m.user
	replay.clear_history(true)
	for i in range(m.players.size()):
		m.players[i].position=Vector3(-24 if i%2==0 else 24,0.02,i)
		m.players[i].velocity=Vector3.ZERO
	m.clock=10.0
	m.restart=""
	m.finished=false
	p.position=Vector3(0,0.02,-42)
	p.facing=Vector3.FORWARD
	m.reset_ball(Vector3(0,0.12,-44))
	m.ball.freeze=true
	for i in range(150):
		m.clock+=DT
		p.drive(Vector3.FORWARD*0.15,false,DT)
		replay.capture(m.clock,m.players,m.referee,m.ball)
	p.position=Vector3(0,0.02,-43.4)
	p.facing=Vector3.FORWARD
	m.ball.freeze=false
	m.carrier=p
	m.cooldown=0.0
	m.touch_delay=0.0
	check(m.kick(p,Vector3(0,0,-53),22.0,0.0,0.0,"shot"),"real path uses ordinary physics kick")
	for i in range(90):
		await physics_frame
		if m.ball.position.z< -52.5-Football.RADIUS:
			m._physics_process(DT)
			break
		m.clock+=DT
		replay.capture(m.clock,m.players,m.referee,m.ball)
	check(m.score[0]==1 and m.replay_available(),"actual physical goal makes replay available")
	check(replay.clip_context.has("time") and replay.clip_context.has("distance_m") and replay.clip_context.has("speed_kmh") and replay.clip_context.team==0,"goal clip snapshots real event time and measured kick telemetry")
	var snapshot:Dictionary=replay.clip_context.duplicate(true)
	m.shot_summary["speed_kmh"]=0.01
	check(replay.clip_context==snapshot,"later UI shot summary cannot overwrite recorded metadata")
	var expected_clock:float=m.clock
	var expected_wait:float=m.wait_time
	var expected_rng:int=m.match_rng.state
	var expected_transform:Transform3D=m.camera.global_transform
	tap(h,h.replay_button_rect().get_center(),200)
	check(replay.active and replay.ghost_rigs.size()==replay.clip_sources.size(),"actual HUD opens bounded replay ghost set")
	if replay.active:
		var elapsed:float=replay.elapsed
		var camera:Camera3D=replay.replay_camera
		var ghost_count:int=replay.ghost_root.get_child_count()
		var point:Vector3=replay.ghost_ball.global_position
		var prior:Transform3D=camera.global_transform
		var angle_id:=201
		for next in [1,2,0]:
			tap(h,h.replay_angle_rect().get_center(),angle_id)
			angle_id+=1
			check(replay.active and replay.angle_index==next and camera==replay.replay_camera and camera.global_transform!=prior,"actual HUD changes alternate angle "+str(next))
			check(replay.elapsed==elapsed and replay.ghost_root.get_child_count()==ghost_count and replay.ghost_ball.global_position==point,"same captured frame, no extra cameras or objects "+str(next))
			prior=camera.global_transform
		check(h.replay_event_detail().contains("km/sa") and h.replay_event_detail().contains(str(snapshot.time)),"actual replay HUD shows event data")
		if "--render-proof" in OS.get_cmdline_user_args():
			check(RenderingServer.get_rendering_device()!=null,"real rendering device")
			for next in [0,1,2]:
				for frame in range(4): await process_frame
				await RenderingServer.frame_post_draw
				var image:Image=root.get_texture().get_image()
				var min_l:=1.0
				var max_l:=0.0
				for y in range(0,image.get_height(),16):
					for x in range(0,image.get_width(),16):
						var l:=image.get_pixel(x,y).get_luminance()
						min_l=minf(min_l,l)
						max_l=maxf(max_l,l)
				check(max_l-min_l>0.12,"actual rendered replay angle "+str(next))
				print("CAMERA_017_VULKAN angle=",next," resolution=",image.get_size()," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
				replay.cycle_angle()
		tap(h,Vector2(h.size.x-20,h.safe_top+35),210)
	check(not replay.active and m.camera.current and m.camera.global_transform==expected_transform,"skip restores original live camera")
	check(m.clock==expected_clock and m.wait_time==expected_wait and m.match_rng.state==expected_rng and h.actions.is_empty(),"alternate views and skip do not alter game clock, RNG, restart or input")
	m.free()
	await process_frame
	Profile.current=old_p
	Career.current=old_c
	Career.session=old_session
	if had_config:
		var f:=FileAccess.open(Preferences.FILE,FileAccess.WRITE)
		f.store_buffer(old_config)
		f.close()
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(Preferences.FILE))
	print("CAMERA_PRESENTATION_0170 ",checks-failures,"/",checks)
	quit(failures)
