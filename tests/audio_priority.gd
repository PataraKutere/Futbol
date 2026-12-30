extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func _initialize() -> void:
	run.call_deferred()
func active_ids(s) -> Array:
	var ids:Array=[]
	for state in s.remote_states:
		if not state.is_empty():
			ids.append(state.id)
	return ids
func run() -> void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var s=m.sounds
	s.setup_mix()
	for label in ["Master","SFX","Crowd"]:
		var index:=AudioServer.get_bus_index(label)
		check(index>=0 and AudioServer.get_bus_effect_count(index)==2,label+" single chain after re-entry")
		check(AudioServer.get_bus_effect(index,0) is AudioEffectCompressor,label+" compressor")
		var limiter=AudioServer.get_bus_effect(index,1)
		check(limiter is AudioEffectHardLimiter and is_equal_approx(limiter.ceiling_db,-1.5),label+" limiter ceiling")
	check(s.voices.crowd.bus=="Crowd" and s.voices.cheer.bus=="Crowd" and s.voices.gasp.bus=="Crowd","crowd routing")
	check(s.voices.breath.bus=="SFX" and s.voices.breath.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED and s.voices.breath.max_polyphony==1,"one-shot breath")
	check(s.step_voice.bus=="SFX" and s.remote_voices[0].bus=="SFX","grass routing")
	s.set_stoppage(false)
	s.stop_footsteps()
	var controlled=m.user
	var others:Array=[]
	for p in m.players:
		if p!=controlled:
			others.append(p)
	controlled.position=Vector3(0,0.02,0)
	for i in others.size():
		others[i].position=Vector3(21,0.02,-40+3*i)
	var near_a=others[0]
	var near_b=others[1]
	var near_c=others[2]
	near_a.position=Vector3(2,0.02,0)
	near_b.position=Vector3(-4,0.02,0)
	near_c.position=Vector3(8,0.02,0)
	await physics_frame
	s.nearby_footsteps(m.players,controlled,1.0/60)
	var ids:=active_ids(s)
	check(s.remote_voices.size()==2 and s.step_voice.max_polyphony==1,"fixed two remote plus priority controlled step voices")
	check(s.remote_voices[0].max_polyphony==1 and s.remote_voices[1].max_polyphony==1,"no remote polyphony growth")
	check(ids.has(near_a.get_instance_id()) and ids.has(near_b.get_instance_id()) and not ids.has(near_c.get_instance_id()) and not ids.has(controlled.get_instance_id()),"two nearest other athletes only")
	check(s.remote_gain(1)<-22.0 and s.remote_gain(11)<s.remote_gain(3),"remote footsteps distance attenuated under controlled")
	var before:int=s.remote_step_count
	for i in 90:
		await physics_frame
		near_a.drive(Vector3(0,0,1),false,1.0/60)
		near_b.drive(Vector3(0,0,1),false,1.0/60)
		s.nearby_footsteps(m.players,controlled,1.0/60)
	check(s.remote_step_count>before,"actual grounded CharacterBody3D displacement triggers nearby footsteps")
	check(s.remote_voices[0].stream!=null and s.remote_voices[1].stream!=null,"both nearest actual athlete streams assigned")
	near_a.position=Vector3(20,0.02,0)
	near_c.position=Vector3(1,0.02,0)
	s.nearby_footsteps(m.players,controlled,1.0/60)
	check(active_ids(s).has(near_c.get_instance_id()) and not active_ids(s).has(near_a.get_instance_id()),"nearest replacement immediately releases departing slot")
	s.play("post")
	s._process(0.08)
	check(s.duck_now<=-4.5 and s.duck_now>=-5.0 and s.voices.post.volume_db==-8.0,"gentle priority post duck leaves cue unducked")
	check(s.voices.pass.volume_db<-8.0 and s.step_voice.volume_db<SFX_volume(s),"all other mixer channels duck")
	var post_count:int=s.cue_count.get("post",0)
	for i in 8:
		s.play("post")
	check(int(s.cue_count.get("post",0))==post_count,"repeated collision cannot spam post or renew duck")
	for i in 60:
		s._process(1.0/60)
	check(is_zero_approx(s.duck_now),"duck recovers smoothly to normal")
	s.play("whistle")
	s._process(0.08)
	check(s.duck_now<0.0 and s.voices.whistle.volume_db==-15.0,"whistle has priority")
	s.play("cheer")
	s._process(0.08)
	check(s.duck_now<0.0 and s.voices.cheer.volume_db==-8.0,"goal cheer priority without gain inflation")
	s.pressure(true)
	for i in 90:
		s._process(1.0/60)
	check(is_equal_approx(s.crowd_level,-12.0),"active pressure builds crowd smoothly")
	s.set_stoppage(true)
	check(s.stoppage and active_ids(s).is_empty() and not s.step_voice.playing,"stoppage silences all movement voices")
	var crowd_before:float=s.crowd_level
	s._process(0.1)
	check(s.crowd_level<crowd_before and s.crowd_level>-24.0,"stoppage fade not instantaneous")
	for i in 90:
		s._process(1.0/60)
	check(is_equal_approx(s.crowd_level,-24.0),"stopped crowd remains softly audible")
	s.set_stoppage(false)
	s.pressure(false)
	for i in 60:
		s._process(1.0/60)
	check(is_equal_approx(s.crowd_level,-18.0),"active normal crowd recovers")
	m.queue_free()
	await process_frame
	print("AUDIO_PRIORITY: %d/%d checks passed, driver=%s" % [checks-failures,checks,AudioServer.get_driver_name()])
	quit(1 if failures else 0)
func SFX_volume(s) -> float:
	return s.step_base_gain
