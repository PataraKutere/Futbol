extends SceneTree
const SFX=preload("res://scripts/sfx.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var failures:=0
var checks:=0
func check(ok:bool,name:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(name)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var s:=SFX.new()
	root.add_child(s)
	await process_frame
	check(s.step_clips.size()==8,"eight original clips loaded at actual SFX ready")
	check(s.voices.size()==8 and not s.voices.has("breath") and s.step_voice.max_polyphony==1,"one dedicated non-overlapping user footstep voice")
	check(s.voices.crowd.stream.loop,"original crowd ambience preserved")
	check(s.voices.gasp.stream is AudioStreamOggVorbis and s.voices.cheer.stream is AudioStreamOggVorbis,"event ambience preserved")
	var signatures:Dictionary={}
	for clip in s.step_clips:
		var samples:=clip.data.size()/2
		var peak:=0
		var square:=0.0
		for i in samples:
			var sample:=absi(clip.data.decode_s16(i*2))
			peak=maxi(peak,sample)
			square+=float(sample)*float(sample)
		check(clip.loop_mode==AudioStreamWAV.LOOP_DISABLED and clip.get_length()>=0.08 and clip.get_length()<=0.15 and clip.mix_rate==SFX.RATE,"short non-loop grass clip")
		check(peak>1200 and peak<32760 and sqrt(square/float(samples))>100.0 and absi(clip.data.decode_s16(0))<100 and absi(clip.data.decode_s16((samples-1)*2))<100,"non-silent unclipped transient with faded ends")
		signatures[hash(clip.data)]=true
	check(signatures.size()==8,"all rendered PCM variants are distinct")
	s.step_rng.seed=11337
	var pos:=Vector3.ZERO
	var seen:Dictionary={}
	var repeated:=false
	var valid_pitch_gain:=true
	s.footsteps(pos,true,1.0/60)
	for i in 300:
		var last:int=s.step_count
		var previous:int=s.last_step_variant
		pos.z+=2.2/60.0
		s.footsteps(pos,true,1.0/60)
		if s.step_count!=last:
			seen[s.last_step_variant]=true
			repeated=repeated or previous==s.last_step_variant
			valid_pitch_gain=valid_pitch_gain and s.step_voice.pitch_scale>=0.93-0.0001 and s.step_voice.pitch_scale<=1.07+0.0001 and absf(s.step_voice.volume_db-SFX.FOOTSTEP_VOLUME)<=2.0001
	var walk_count:int=s.step_count
	check(walk_count>=14 and walk_count<=23,"movement-distance walking cadence over 11 m")
	check(not repeated and seen.size()>=5 and valid_pitch_gain,"varied consecutive clip pitch and gain")
	for i in 12:
		s.footsteps(pos,true,1.0/60)
	check(not s.step_active and not s.step_voice.playing and s.step_count==walk_count,"idle immediately stops contacts and playback")
	for i in 300:
		pos.x+=7.0/60
		s.footsteps(pos,true,1.0/60)
	var sprint_count:int=s.step_count-walk_count
	check(sprint_count>walk_count and sprint_count<=40,"running cadence increases naturally and is bounded")
	var before:int=s.step_count
	for i in 60:
		pos.z+=0.1
		s.footsteps(pos,false,1.0/60)
	check(not s.step_voice.playing and not s.step_active and s.step_count==before,"airborne/sliding never emits footsteps")
	pos.x+=40.0
	s.footsteps(pos,true,1.0/60)
	check(s.step_count==before,"teleport cannot emit contact")
	for i in 45:
		pos.x+=0.1
		s.footsteps(pos,true,1.0/60)
	check(s.step_active and s.step_count>before,"resumed grounded movement emits actual contacts")
	s._process(0.181)
	check(not s.step_active and not s.step_voice.playing and not s.step_has_previous,"stale match hook silences voice in 180 ms")
	s.stop_footsteps()
	s.queue_free()
	await process_frame
	# Actual match touch axis drives the same local player as Android input.
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.controls.axis=Vector2(1,0)
	for i in range(90): await physics_frame
	check(m.user.is_on_floor() and m.sounds.step_count>=2,"real match movement reaches footstep hook")
	# The handset feedback concerns the synthesized fatigue-only noise. At
	# actual low stamina the ordinary movement Foley must still sound, but no
	# fatigue emitter, cached clip or queued cue may exist.
	var steps_before_tired:int=m.sounds.step_count
	m.user.stamina=0.12
	m.controls.sprint=true
	for i in range(60): await physics_frame
	check(m.user.stamina<0.48 and m.sounds.step_count>steps_before_tired,"actual tired player still has normal footsteps")
	check(not m.sounds.voices.has("breath") and not SFX.samples.has("breath") and not m.sounds.cue_count.has("breath"),"actual tired match cannot allocate or play fatigue sound")
	m.controls.sprint=false
	m.controls.axis=Vector2.ZERO
	for i in range(30): await physics_frame
	check(not m.sounds.step_active and not m.sounds.step_voice.playing,"actual match idle stops footstep voice")
	m.stop_play("Korner",0,Vector3(33,0,-51))
	await physics_frame
	check(not m.sounds.step_active,"actual restart suppresses local footsteps")
	m.queue_free()
	await process_frame
	print("FOOTSTEP_AUDIO: %d/%d checks passed; driver=%s; walking=%d, running=%d" % [checks-failures,checks,AudioServer.get_driver_name(),walk_count,sprint_count])
	quit(1 if failures else 0)
