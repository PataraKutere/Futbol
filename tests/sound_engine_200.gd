extends SceneTree
const SFX=preload("res://scripts/sfx.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Football=preload("res://scripts/football.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS SOUND_ENGINE ",label)
	else:
		failures+=1
		push_error("SOUND_ENGINE "+label)
func arrange(m:Node3D)->void:
	for i in m.players.size():
		var actor:CharacterBody3D=m.players[i]
		actor.position=Vector3(-24.0 if i%2==0 else 24.0,0.03,float(i)*1.1)
		actor.velocity=Vector3.ZERO
		actor.clear_tackle()
	m.restart=""
	m.finished=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.carrier=null
	m.controls.clear_input()
	m.sounds.set_stoppage(false)
	m.sounds.stop_footsteps()
	m.sounds.cancel_goal_swell()

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	var s=m.sounds
	s.set_process(false)
	check(s.voices.size()==8 and s.remote_voices.size()==2 and s.step_voice.max_polyphony==1 and s.net_voice.max_polyphony==1,"single local contact, two nearby actors and one net voice; no emitter pool growth")
	for key in ["pass","shot","post","whistle","net"]:
		var bank:Array=s.cue_variants[key]
		var hashes:Dictionary={}
		var valid:=true
		for clip in bank:
			hashes[hash(clip.data)]=true
			var peak:=0
			for i in range(clip.data.size()/2): peak=maxi(peak,absi(clip.data.decode_s16(i*2)))
			valid=valid and clip.loop_mode==AudioStreamWAV.LOOP_DISABLED and clip.get_length()>0.10 and clip.get_length()<0.60 and peak>1500 and peak<32767 and absi(clip.data.decode_s16(0))<30 and absi(clip.data.decode_s16(clip.data.size()-2))<100
		check(hashes.size()==SFX.CUE_VARIANTS and valid,key+" distinct original faded bounded PCM bank")
		var previous:=-1
		var repeated:=false
		for i in range(12):
			s.select_cue(key)
			var variant:int=s.cue_last_variant[key]
			repeated=repeated or variant==previous
			previous=variant
		check(not repeated,key+" never repeats immediately")
	# A manual actor is sampled after its actual movement and skeleton pose.
	arrange(m)
	var actor:CharacterBody3D=m.user
	actor.position=Vector3(0,0.03,10)
	actor.velocity=Vector3.ZERO
	actor.anim_bridge.clear()
	var observed:=0
	var matched:=true
	var sides:Dictionary={}
	var previous_phase:float=actor.locomotion.phase
	s.footsteps_actor(actor,DT)
	for i in range(90):
		await physics_frame
		actor.drive(Vector3.FORWARD,true,DT)
		var current:float=actor.locomotion.phase
		if s.footsteps_actor(actor,DT):
			observed+=1
			var foot:=SFX.phase_contact_foot(previous_phase,current)
			sides[foot]=true
			matched=matched and foot>=0 and s.step_contact_foot==foot and actor.locomotion.foot(foot).y<=0.001 and actor.is_on_floor()
		previous_phase=current
	check(observed>=4 and matched and sides.size()==2,"actual displaced actor emits on alternating grounded stance and never an airborne swing")
	var before:int=s.step_count
	actor.header_time=0.21
	actor.jump_height=0.12
	for i in range(9):
		await physics_frame
		actor.position.z-=0.06
		actor.locomotion.update(DT,3.6,Vector2(1,0),0.0,1.0)
		s.footsteps_actor(actor,DT)
	check(s.step_count==before and not s.step_active,"visual aerial action and actual displacement never fake footsteps")
	actor.header_time=0.0
	actor.jump_height=0.0
	actor.anim_bridge.trigger(actor.AnimBridge.Action.SHOOT,0.35,0.7)
	before=s.step_count
	for i in range(18):
		await physics_frame
		actor.position.z-=0.06
		actor.locomotion.update(DT,3.6,Vector2(1,0),0.0,1.0)
		s.footsteps_actor(actor,DT)
	check(s.step_count==before and not s.step_active,"kick pose replacing gait has no repetitive grass tick")
	actor.anim_bridge.clear()
	s.set_listener(Vector3.ZERO)
	s._process(1.0)
	s.ball_contact("pass",Vector3(0,0,2),0,19.0)
	var near:float=s.voices.pass.volume_db
	s._process(1.0)
	s.ball_contact("pass",Vector3(0,0,40),0,19.0)
	check(s.voices.pass.volume_db<near-10 and s.voices.pass.volume_db>=-33.0,"actual impact distance attenuates remote pass without extra voice")
	s._process(1.0)
	s.ball_contact("shot",Vector3.ZERO,0,12.0)
	var quiet:float=s.voices.shot.volume_db
	var pitch:float=s.voices.shot.pitch_scale
	s._process(1.0)
	s.ball_contact("shot",Vector3.ZERO,0,29.0)
	check(s.voices.shot.volume_db>quiet and s.voices.shot.pitch_scale<pitch and s.voices.shot.volume_db<=-8.0,"force drives louder lower contact rather than menu action")
	# Actual physics ball collides with real goal-frame collider.
	arrange(m)
	s._process(1.0)
	var post_before:int=s.cue_count.get("post",0)
	m.reset_ball(Vector3(3.66,0.18,-49))
	m.ball.freeze=false
	m.ball.strike(Vector3.FORWARD,18.0,0.0)
	for i in range(30): await physics_frame
	check(int(s.cue_count.get("post",0))==post_before+1 and s.duck_hold>0.0,"real frame collision emits single metallic cue and bounded priority")
	check(int(s.cue_count.get("net",0))==0 and s.net_pending.is_empty(),"post cannot fabricate a net sound")
	# Actual accepted shot, with no simulated personal scoring.
	arrange(m)
	s._process(1.0)
	actor.position=Vector3(0,0.03,-47)
	actor.facing=Vector3.FORWARD
	actor.velocity=Vector3.ZERO
	actor.anim_bridge.clear()
	m.reset_ball(actor.position+Vector3.FORWARD*0.63+Vector3.UP*0.14)
	m.ball.freeze=false
	m.carrier=actor
	m.cooldown=0.0
	var start_score:int=m.score[0]
	check(m.kick(actor,Vector3(0,0,-53),22.0,0.0,0.0,"shot"),"real match shot released")
	for i in range(45):
		await physics_frame
		if absf(m.ball.position.z)>52.5+Football.RADIUS:
			m._physics_process(DT)
			break
	check(m.score[0]==start_score+1 and m.restart=="Santra" and not s.net_pending.is_empty(),"real goal projection queues net only after authoritative line crossing")
	if not s.net_pending.is_empty():
		var delay:float=s.net_pending.delay
		check(delay>0.0 and delay<=0.65 and absf(Vector3(s.net_pending.origin).z)>52.5,"net delay and spatial source match projected mesh arrival")
		check(int(s.cue_count.get("net",0))==0,"net remains quiet before projected impact")
		s._process(delay*0.5)
		check(int(s.cue_count.get("net",0))==0,"no sound before first net surface")
		s._process(delay*0.5+0.001)
		check(int(s.cue_count.get("net",0))==1 and s.net_pending.is_empty() and s.net_voice.stream!=null,"one impact at physical projection time")
		check(not s.goal_net_crossing(Vector3(0,0.5,-54),20.0),"same mesh impact cannot stack net voice")
	s._process(1.0)
	arrange(m)
	m.reset_ball(Vector3(8,0.14,-52.2))
	m.ball.freeze=false
	m.ball.strike(Vector3.FORWARD,14.0,0.0)
	for i in range(24):
		await physics_frame
		if absf(m.ball.position.z)>52.5+Football.RADIUS:
			m._physics_process(DT)
			break
	check(s.net_pending.is_empty() and int(s.cue_count.get("net",0))==1,"real off-target crossing never yields net foley")
	s._process(1.0)
	check(s.goal_net_crossing(Vector3(0,0.5,-54),20.0,0.15),"projected net may be queued")
	s.cancel_goal_swell()
	s._process(0.25)
	check(s.net_pending.is_empty() and int(s.cue_count.get("net",0))==1,"restart interruption drops a stale pending net contact")
	check(not s.voices.has("breath") and not s.cue_count.has("breath") and not s.samples.has("breath") and s.voices.crowd.stream.loop and not s.voices.cheer.stream.loop,"no fatigue emitter or music; existing crowd bed and one-shot remain")
	m.queue_free()
	await process_frame
	print("SOUND_ENGINE_200 %d/%d driver=%s"%[checks-failures,checks,AudioServer.get_driver_name()])
	quit(failures)
