extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Football=preload("res://scripts/football.gd")
const Replay=preload("res://scripts/match_replay.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MATCH_REPLAY ",label)
	else:
		failures+=1
		push_error("FAIL MATCH_REPLAY "+label)

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	var replay:Node3D=m.match_replay
	var p:CharacterBody3D=m.user
	# Long recording stays bounded, at physics timestamps; no ghost/camera
	# instances or extra stadium while the user is playing.
	for i in range(420):
		m.clock=float(i)*DT
		replay.capture(m.clock,m.players,m.referee,m.ball)
	check(replay.ring.size()<=Replay.CAPACITY and replay.ring.size()>=45,"fixed rolling 4s/12Hz history")
	check(float(replay.ring.back().clock)-float(replay.ring[0].clock)<=4.001,"real timestamps bounded to four seconds")
	check(not is_instance_valid(replay.ghost_root) and not is_instance_valid(replay.replay_camera),"no duplicate meshes or replay camera during live play")
	var packed_bytes:=0
	for frame in replay.ring:
		packed_bytes+=frame.rotations.size()*(16 if frame.rotations is PackedVector4Array else 4)+frame.rigs.size()*48+frame.visible.size()+48
	check(packed_bytes<500000,"raw ring payload under 500 KB; at most one additional clip")
	print("REPLAY_RING_PAYLOAD_BYTES ",packed_bytes)
	replay.clear_history(true)

	for i in range(m.players.size()):
		m.players[i].position=Vector3(-25 if i%2==0 else 25,0.02,i)
		m.players[i].velocity=Vector3.ZERO
	var hidden:CharacterBody3D=m.players[10]
	hidden.hide()
	# Advance a real athlete's render pose through normal locomotion before
	# a genuine rigid-body shot. Fixture isolates all other players.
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
	check(m.kick(p,Vector3(0,0,-53),22.0,0.0,0.0,"shot"),"actual shot uses match kick path")
	var crossed:=false
	for i in range(90):
		await physics_frame
		if m.ball.position.z< -52.5-Football.RADIUS:
			m._physics_process(DT)
			crossed=true
			break
		m.clock+=DT
		replay.capture(m.clock,m.players,m.referee,m.ball)
	check(crossed and m.score[0]==1 and m.restart=="Santra","real physical line crossing awards goal")
	hidden.show()
	check(m.replay_available() and replay.clip_title=="GOL" and replay.clip.size()>25,"goal hooks store genuine pre-kick footage")
	check(Transform3D(replay.clip.back().ball).origin.z< -52.5-Football.RADIUS,"clip ends at actual crossing, not reset ball")
	check(replay.clip[0].visible[10]==0,"hidden/dismissed roster member captured as invisible")
	var saved_camera:Transform3D=m.camera.global_transform
	var saved_clock:float=m.clock
	var saved_wait:float=m.wait_time
	var saved_ball:Vector3=m.ball.position
	var saved_pos:Vector3=p.position
	var saved_rig:Transform3D=p.rig.global_transform
	var saved_stats:Dictionary=m.career_stats.duplicate(true)
	var saved_rng:int=m.match_rng.state
	var mesh:MeshInstance3D=p.athlete_mesh
	var old_layers:int=mesh.layers
	var old_shadow:int=mesh.cast_shadow
	var live_ball_mesh:MeshInstance3D=m.ball.shell.get_child(0)
	var ball_layers:int=live_ball_mesh.layers
	# Tap the actual HUD replay control, not a private-only test endpoint.
	m.controls.touch(75,m.controls.replay_button_rect().get_center(),true)
	m.controls.touch(75,m.controls.replay_button_rect().get_center(),false)
	check(m.replay_running(),"optional HUD replay button opens actual playback")
	if not m.replay_running():
		quit(1)
		return
	check(replay.playback_duration>=2.8 and replay.playback_duration<=4.0,"full clip available, not truncated to natural restart wait")
	check(replay.replay_camera.current and replay.replay_camera!=m.camera and replay.replay_camera.global_transform!=saved_camera,"new distinct camera")
	check(replay.ghost_root.find_children("*","CollisionObject3D",true,false).is_empty(),"render-only replay has zero physics bodies")
	var ghost_index:int=replay.clip_sources.find(p)
	var ghost:Node3D=replay.ghost_rigs[ghost_index]
	var ghost_mesh:MeshInstance3D=ghost.find_children("*","MeshInstance3D",true,false)[0]
	check(ghost_mesh.mesh==mesh.mesh and ghost_mesh.get_node_or_null(ghost_mesh.skeleton)==replay.ghost_skeletons[ghost_index],"real original skinned mesh remapped to duplicate skeleton")
	check(mesh.layers==Replay.LIVE_HIDE_LAYER and live_ball_mesh.layers==Replay.LIVE_HIDE_LAYER and (replay.replay_camera.cull_mask&Replay.LIVE_HIDE_LAYER)==0 and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"replay culling excludes live athletes, ball and phantom shadows")
	check(not replay.ghost_rigs[10].visible,"old invisible athlete remains invisible in replay")
	if "--render-proof" in OS.get_cmdline_user_args():
		# Exercise an actual Mobile Vulkan render of the alternate camera.
		# No screenshot is required for release; require non-uniform pixels.
		for i in range(4): await process_frame
		await RenderingServer.frame_post_draw
		var image:Image=root.get_texture().get_image()
		var nonuniform:=false
		if not image.is_empty() and image.get_width()>0 and image.get_height()>0:
			var reference:=image.get_pixel(0,0)
			for y in range(0,image.get_height(),maxi(1,image.get_height()/8)):
				for x in range(0,image.get_width(),maxi(1,image.get_width()/8)):
					var sample:=image.get_pixel(x,y)
					if absf(sample.r-reference.r)+absf(sample.g-reference.g)+absf(sample.b-reference.b)>0.12: nonuniform=true
		check(nonuniform,"actual replay camera renders nonuniform scene pixels")
		print("REPLAY_VULKAN ",image.get_width(),"x",image.get_height()," driver=",RenderingServer.get_current_rendering_driver_name())

	var first:Transform3D=ghost.global_transform
	var ball_first:Vector3=replay.ghost_ball.global_position
	var first_bone:Quaternion=replay.ghost_skeletons[ghost_index].get_bone_pose_rotation(p.joint_bones[1])
	# Exercise live production tick. Restart timer, bodies, clock, career,
	# original rig and RNG all remain authoritative and unchanged.
	for i in range(100): m._physics_process(DT)
	check(ghost.global_transform!=first and not replay.ghost_skeletons[ghost_index].get_bone_pose_rotation(p.joint_bones[1]).is_equal_approx(first_bone),"real captured player displacement and bone animation replay")
	check(m.clock==saved_clock and m.wait_time==saved_wait and m.ball.position==saved_ball and p.position==saved_pos and p.rig.global_transform==saved_rig,"no authoritative writes during opt-in replay")
	check(m.score==[1,0] and m.career_stats==saved_stats and m.match_rng.state==saved_rng,"no duplicate score, career events or random state")
	while m.replay_running() and replay.progress()<0.93: m._physics_process(DT)
	check(m.replay_running() and replay.ghost_ball.global_position.distance_to(ball_first)>1.0,"ball moves along actual recorded shot path")
	# One touch skips and is quarantined; it cannot become a pass.
	m.controls.touch(76,m.controls.replay_button_rect().get_center(),true)
	m.controls.touch(76,m.controls.replay_button_rect().get_center(),false)
	check(not m.replay_running() and m.camera.current and mesh.layers==old_layers and mesh.cast_shadow==old_shadow and live_ball_mesh.layers==ball_layers and m.controls.actions.is_empty(),"skip restores camera/layers; touch cannot leak kick")
	check(m.camera.global_transform==saved_camera and m.wait_time==saved_wait,"skip restores prior camera and original restart wait")
	check(m.start_replay(),"same available clip can be watched once more")
	for i in range(270):
		if not m.replay_running(): break
		m._physics_process(DT)
	check(not m.replay_running() and m.wait_time==saved_wait,"natural playback end restores wait and camera")
	m._physics_process(DT)
	check(m.wait_time<saved_wait and m.restart=="Santra","ordinary restart advances immediately after replay")
	# Real critical shot classification can be watched at next stoppage.
	# Use the actual shot result hook with a controlled save fixture.
	m.restart=""
	m.clock=30.0
	replay.clear_history(true)
	for i in range(25):
		m.clock+=0.10
		replay.capture(m.clock,m.players,m.referee,m.ball)
	m.capture_shot(p,Vector3.FORWARD*22,0.0,"NORMAL")
	m.publish_shot_result("save")
	m.stop_play("Aut",1,Vector3(0,0,47))
	check(replay.clip_title=="KURTARIŞ" and m.replay_available(),"critical actual shot result captures separate replay")
	m.finished=true
	m.restart=""
	check(m.start_replay(),"final whistle offers the latest critical clip")
	m.back_request()
	check(not m.replay_running() and m.camera.current,"back skips final replay without leaving match")
	m.free()
	await process_frame
	print("MATCH_REPLAY_0142 ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
