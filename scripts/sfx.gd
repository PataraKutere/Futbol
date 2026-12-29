extends Node

const RATE:=22050
const FOOTSTEP_COUNT:=8
const FOOTSTEP_TIMEOUT:=0.18
const FOOTSTEP_VOLUME:=-22.0
static var samples:Dictionary={}
var voices:Dictionary={}
var step_clips:Array[AudioStreamWAV]=[]
var step_voice:AudioStreamPlayer
var step_rng:=RandomNumberGenerator.new()
var last_step_variant:=-1
var step_count:=0
var step_distance:=0.0
var step_stale:=0.0
var step_gap:=0.0
var step_active:=false
var step_previous:=Vector3.ZERO
var step_has_previous:=false

func _ready() -> void:
	var tracks:={"crowd":preload("res://assets/crowd.ogg"),"gasp":preload("res://assets/gasp.ogg"),"cheer":preload("res://assets/cheer.ogg")}
	tracks.crowd.loop=true
	samples.merge(tracks,true)
	for key in ["pass","shot","post","whistle","crowd","gasp","cheer","breath"]:
		if not samples.has(key):
			samples[key]=render_sound(key)
		var voice:=AudioStreamPlayer.new()
		voice.stream=samples[key]
		voice.volume_db=-18 if key=="crowd" else (-15 if key=="whistle" else -8)
		add_child(voice)
		voices[key]=voice
	if AudioServer.get_driver_name()!="Dummy": voices.crowd.play()
	step_rng.randomize()
	for variant in FOOTSTEP_COUNT:
		var key:="grass_step_%d" % variant
		if not samples.has(key):
			samples[key]=render_grass_step(variant)
		step_clips.append(samples[key])
	step_voice=AudioStreamPlayer.new()
	step_voice.max_polyphony=1
	step_voice.volume_db=FOOTSTEP_VOLUME
	add_child(step_voice)
	voices["footstep"]=step_voice

# Original, seeded procedural foley: a muted stud impact followed by turf/leaf friction.
# No downloaded recordings, musical content, loops, or per-player sample cache.
func render_grass_step(variant:int) -> AudioStreamWAV:
	var rng:=RandomNumberGenerator.new()
	rng.seed=99373+variant*7919
	var duration:=rng.randf_range(0.082,0.142)
	var low_hz:=rng.randf_range(77.0,122.0)
	var roughness:=rng.randf_range(0.23,0.42)
	var data:=PackedByteArray()
	var count:=roundi(duration*RATE)
	data.resize(count*2)
	var low:=0.0
	var mid:=0.0
	for i in count:
		var t:=float(i)/RATE
		var noise:=rng.randf_range(-1.0,1.0)
		low=lerpf(low,noise,0.055)
		mid=lerpf(mid,noise,0.28)
		var turf:float=(mid-low)*roughness*exp(-t*32.0)
		var impact:float=(sin(TAU*low_hz*t)*0.35+low*0.7)*exp(-t*67.0)
		var fleck:float=(noise-mid)*0.11*exp(-t*95.0)
		var fade:=clampf(minf(t/0.002,(duration-t)/0.008),0.0,1.0)
		data.encode_s16(i*2,roundi(clampf((turf+impact+fleck)*fade,-1.0,1.0)*32767))
	var clip:=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=RATE
	clip.stereo=false
	clip.loop_mode=AudioStreamWAV.LOOP_DISABLED
	clip.data=data
	return clip

# One local controlled athlete's actual planar displacement after movement. Teleports,
# idle, sliding and visually airborne headers must not be mistaken for step contacts.
func footsteps(world_position:Vector3,grounded:bool,dt:float) -> void:
	if not is_instance_valid(step_voice) or dt<=0.0:
		return
	step_stale=0.0
	step_gap+=dt
	if not step_has_previous:
		step_previous=world_position
		step_has_previous=true
		return
	var offset:=world_position-step_previous
	step_previous=world_position
	offset.y=0.0
	var travelled:=offset.length()
	var pace:=travelled/dt
	if not grounded or pace<0.35 or travelled>maxf(1.4,dt*12.0):
		# A restart or frame without meaningful travel must silence the local voice.
		stop_footsteps(false)
		return
	step_active=true
	# Each threshold is one foot contact, not a timer tied to walking animation.
	# Walking step length ~0.50 m, faster running/sprinting up to 1.22 m.
	var stride:=lerpf(0.50,1.22,smoothstep(1.0,8.0,pace))
	step_distance=minf(step_distance+travelled,stride*1.5)
	if step_distance>=stride and step_gap>=0.125:
		step_distance-=stride
		step_gap=0.0
		var variant:=step_rng.randi_range(0,FOOTSTEP_COUNT-2)
		if variant>=last_step_variant and last_step_variant>=0:
			variant+=1
		last_step_variant=variant
		step_count+=1
		step_voice.stream=step_clips[variant]
		step_voice.pitch_scale=step_rng.randf_range(0.93,1.07)
		step_voice.volume_db=FOOTSTEP_VOLUME+step_rng.randf_range(-2.0,2.0)
		if AudioServer.get_driver_name()!="Dummy":
			step_voice.play()

func stop_footsteps(reset_position:bool=true) -> void:
	if is_instance_valid(step_voice):
		step_voice.stop()
	step_active=false
	step_distance=0.0
	step_gap=0.0
	step_stale=0.0
	if reset_position:
		step_has_previous=false
		if voices.has("breath"):
			voices.breath.stop()

func _process(delta:float) -> void:
	# Defensive timeout for match restarts, pauses, finished games or missed hooks.
	if step_has_previous:
		step_stale+=delta
		if step_stale>=FOOTSTEP_TIMEOUT:
			stop_footsteps()

func render_sound(key:String) -> AudioStreamWAV:
	var rng:=RandomNumberGenerator.new()
	rng.seed=128
	var duration:float={"pass":0.15,"shot":0.26,"post":0.5,"whistle":0.32,"breath":0.72}[key]
	var count:=int(duration*RATE)
	var data:=PackedByteArray()
	data.resize(count*2)
	var rumble:=0.0
	for i in count:
		var t:=float(i)/RATE
		var noise:=rng.randf_range(-1.0,1.0)
		rumble=lerpf(rumble,noise,0.16)
		var value:=0.0
		match key:
			"post": value=(sin(TAU*730*t)+0.5*sin(TAU*1138*t))*0.55*exp(-10*t)
			"whistle": value=sin(TAU*2580*t+1.4*sin(TAU*40*t))*0.55
			"breath":
				var envelope:=sin(PI*clampf(t/duration,0,1))
				value=(0.76*rumble+0.08*noise)*pow(envelope,1.8)
			_:
				var hz:=86 if key=="shot" else 126
				value=0.72*sin(TAU*(hz*t+1.1*(1.0-exp(-80*t))))*exp(-5*t/duration)+0.5*noise*exp(-140*t)
		var fade:=minf(1.0,minf(t*900,(duration-t)*90))
		data.encode_s16(i*2,int(clampf(value*fade,-1,1)*32767))
	var clip:=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=RATE
	clip.data=data
	return clip

func play(key:String) -> void:
	if AudioServer.get_driver_name()!="Dummy" and not voices[key].playing:
		if key in ["pass","shot","whistle","post"]: voices[key].pitch_scale=randf_range(0.94,1.06)
		voices[key].play()
		if key=="shot": play("gasp")
		if key=="cheer": voices.gasp.stop()

var breath_delay:=0.0
var breath_level:=-80.0
func fatigue(stamina:float,pace:float,dt:float) -> void:
	breath_delay=maxf(0.0,breath_delay-dt)
	var tired:=1.0-smoothstep(0.12,0.48,stamina)
	breath_level=lerpf(-55.0,-29.0,tired)*1.0
	if tired<0.05 or pace<1.5:
		breath_level=-80.0
		if voices.has("breath") and voices.breath.playing:
			voices.breath.stop()
	if voices.has("breath"):
		voices.breath.volume_db=breath_level
		if tired>0.05 and pace>1.5 and breath_delay<=0.0:
			breath_delay=lerpf(2.5,0.95,tired)*randf_range(0.85,1.15)
			voices.breath.pitch_scale=randf_range(0.93,1.07)
			play("breath")

var loud:=false
var fade_track:Tween
func pressure(active:bool) -> void:
	if loud==active: return
	loud=active
	if fade_track: fade_track.kill()
	fade_track=create_tween()
	fade_track.tween_property(voices.crowd,"volume_db",-12.0 if active else -18.0,0.65)

func _exit_tree() -> void:
	for voice in voices.values():
		if is_instance_valid(voice):
			voice.stop()
	voices.clear()
