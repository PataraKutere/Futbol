extends Node

const RATE:=22050
static var samples:Dictionary={}
var voices:Dictionary={}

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
	if voices.has("breath"):
		voices.breath.volume_db=breath_level
		if tired>0.05 and pace>1.5 and breath_delay<=0.0:
			breath_delay=lerpf(2.5,0.95,tired)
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
