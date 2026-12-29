extends Node

const RATE:=22050
static var samples:Dictionary={}
var voices:Dictionary={}

func _ready() -> void:
	for key in ["pass","shot","post","whistle","crowd"]:
		if not samples.has(key):
			samples[key]=render_sound(key)
		var voice:=AudioStreamPlayer.new()
		voice.stream=samples[key]
		voice.volume_db=-27 if key=="crowd" else (-15 if key=="whistle" else -8)
		add_child(voice)
		voices[key]=voice
	if AudioServer.get_driver_name()!="Dummy": voices.crowd.play()

func render_sound(key:String) -> AudioStreamWAV:
	var rng:=RandomNumberGenerator.new()
	rng.seed=128
	var duration:float={"pass":0.15,"shot":0.26,"post":0.5,"whistle":0.32,"crowd":3.0}[key]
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
			"crowd": value=rumble*(1.1+0.35*sin(TAU*t/3.0))
			"post": value=(sin(TAU*730*t)+0.5*sin(TAU*1138*t))*0.55*exp(-10*t)
			"whistle": value=sin(TAU*2580*t+1.4*sin(TAU*40*t))*0.55
			_:
				var hz:=86 if key=="shot" else 126
				value=0.72*sin(TAU*(hz*t+1.1*(1.0-exp(-80*t))))*exp(-5*t/duration)+0.5*noise*exp(-140*t)
		var fade:=minf(1.0,minf(t*900,(duration-t)*90))
		data.encode_s16(i*2,int(clampf(value*fade,-1,1)*32767))
	var clip:=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=RATE
	clip.data=data
	if key=="crowd":
		clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
		clip.loop_end=count
	return clip

func play(key:String) -> void:
	if AudioServer.get_driver_name()!="Dummy" and not voices[key].playing:
		voices[key].play()

func _exit_tree() -> void:
	for voice in voices.values():
		if is_instance_valid(voice):
			voice.stop()
	voices.clear()
