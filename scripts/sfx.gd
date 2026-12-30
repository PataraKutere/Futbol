extends Node

const RATE:=22050
const FOOTSTEP_COUNT:=8
const FOOTSTEP_TIMEOUT:=0.18
const FOOTSTEP_VOLUME:=-22.0
const REMOTE_COUNT:=2
const REMOTE_RANGE:=12.0
const DUCK_DB:=-5.0
const CROWD_NORMAL:=-18.0
const CROWD_PRESSURE:=-12.0
const CROWD_STOPPED:=-24.0
const PRIORITY_CUES:=["post","whistle","cheer"]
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
var step_base_gain:=FOOTSTEP_VOLUME
var remote_voices:Array[AudioStreamPlayer3D]=[]
var remote_states:Array[Dictionary]=[]
var remote_stale:=0.0
var remote_step_count:=0
var duck_now:=0.0
var duck_hold:=0.0
var stoppage:=false
var crowd_level:=CROWD_NORMAL
var critical_level:=0.0
var goal_swell_remaining:=0.0
var goal_swell_strength:=0.0
const GOAL_SWELL_DURATION:=1.20
var cue_cooldowns:Dictionary={}
var cue_count:Dictionary={}
var base_gains:Dictionary={"pass":-8.0,"shot":-8.0,"post":-8.0,"whistle":-15.0,"crowd":CROWD_NORMAL,"gasp":-8.0,"cheer":-8.0,"breath":-80.0}

func setup_mix() -> void:
	for label in ["Master","SFX","Crowd"]:
		var index:=AudioServer.get_bus_index(label)
		if index<0:
			index=AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(index,label)
			AudioServer.set_bus_send(index,"Master")
		var compressor:=false
		var limiter:AudioEffectHardLimiter
		for slot in AudioServer.get_bus_effect_count(index):
			var effect:=AudioServer.get_bus_effect(index,slot)
			if effect is AudioEffectCompressor: compressor=true
			if effect is AudioEffectHardLimiter: limiter=effect
		if not compressor:
			AudioServer.add_bus_effect(index,AudioEffectCompressor.new(),0)
		if limiter==null:
			limiter=AudioEffectHardLimiter.new()
			AudioServer.add_bus_effect(index,limiter)
		limiter.ceiling_db=-1.5

func _ready() -> void:
	setup_mix()
	var tracks:={"crowd":preload("res://assets/crowd.ogg"),"gasp":preload("res://assets/gasp.ogg"),"cheer":preload("res://assets/cheer.ogg")}
	tracks.crowd.loop=true
	tracks.cheer.loop=false
	tracks.gasp.loop=false
	samples.merge(tracks,true)
	for key in ["pass","shot","post","whistle","crowd","gasp","cheer","breath"]:
		if not samples.has(key):
			samples[key]=render_sound(key)
		var voice:=AudioStreamPlayer.new()
		voice.bus="Crowd" if key in ["crowd","gasp","cheer"] else "SFX"
		voice.max_polyphony=1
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
	step_voice.bus="SFX"
	step_voice.max_polyphony=1
	step_voice.volume_db=FOOTSTEP_VOLUME
	add_child(step_voice)
	voices["footstep"]=step_voice
	for i in REMOTE_COUNT:
		var voice:=AudioStreamPlayer3D.new()
		voice.bus="SFX"
		voice.max_polyphony=1
		# Distance gain is calculated relative to the controlled athlete; stereo location
		# still follows the real 3D camera listener, so the high broadcast camera cannot mute it.
		voice.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.panning_strength=0.70
		voice.volume_db=-60.0
		add_child(voice)
		remote_voices.append(voice)
		remote_states.append({})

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
	if stoppage or not is_instance_valid(step_voice) or dt<=0.0:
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
		step_base_gain=FOOTSTEP_VOLUME+step_rng.randf_range(-2.0,2.0)
		step_voice.volume_db=step_base_gain+duck_now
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
		stop_nearby_footsteps()
		if voices.has("breath"):
			voices.breath.stop()

# Budget is fixed at two nearby field players plus one local athlete, irrespective
# of team size. Retain a slot for an athlete who is still selected to avoid re-triggering.
func nearby_footsteps(players:Array,controlled:Node3D,dt:float) -> void:
	if stoppage or not is_instance_valid(controlled) or dt<=0.0 or remote_voices.is_empty():
		return
	remote_stale=0.0
	var nearest:Array=[]
	for p in players:
		if not is_instance_valid(p) or p==controlled:
			continue
		var offset:Vector3=p.global_position-controlled.global_position
		offset.y=0.0
		var distance:=offset.length()
		if distance>REMOTE_RANGE:
			continue
		var candidate:Dictionary={"player":p,"distance":distance}
		var index:=nearest.size()
		for j in nearest.size():
			if distance<float(nearest[j].distance):
				index=j
				break
		if index<REMOTE_COUNT:
			nearest.insert(index,candidate)
			if nearest.size()>REMOTE_COUNT:
				nearest.pop_back()
	# Clear departing slots before assigning newly selected athletes.
	for i in REMOTE_COUNT:
		var keep:=false
		for entry in nearest:
			if int(remote_states[i].get("id",0))==entry.player.get_instance_id():
				keep=true
		if not keep:
			clear_remote(i)
	for entry in nearest:
		var p:Node3D=entry.player
		var instance_id:=p.get_instance_id()
		var index:=-1
		for i in REMOTE_COUNT:
			if int(remote_states[i].get("id",0))==instance_id:
				index=i
				break
		if index<0:
			for i in REMOTE_COUNT:
				if remote_states[i].is_empty():
					index=i
					break
			if index<0:
				continue
			remote_states[index]={"id":instance_id,"previous":p.global_position,"distance":0.0,"gap":0.0,"last":-1,"gain":-60.0,"variation":0.0}
			remote_voices[index].global_position=p.global_position
			continue
		update_remote(index,p,float(entry.distance),dt)

func update_remote(index:int,p:Node3D,distance:float,dt:float) -> void:
	var state:Dictionary=remote_states[index]
	var voice:=remote_voices[index]
	var offset:Vector3=p.global_position-state.previous
	state.previous=p.global_position
	offset.y=0.0
	var travelled:=offset.length()
	var pace:=travelled/dt
	var grounded:bool=p.is_on_floor() and float(p.get("jump_height"))<=0.035 and float(p.get("slide_time"))<=0.0 and float(p.get("dive_time"))<=0.0
	voice.global_position=p.global_position
	if not grounded or pace<0.35 or travelled>maxf(1.4,dt*12.0):
		voice.stop()
		state.distance=0.0
		state.gap=0.0
		return
	state.gap=float(state.gap)+dt
	var stride:=lerpf(0.50,1.22,smoothstep(1.0,8.0,pace))
	state.distance=minf(float(state.distance)+travelled,stride*1.5)
	if float(state.distance)>=stride and float(state.gap)>=0.125:
		state.distance=float(state.distance)-stride
		state.gap=0.0
		var variant:=step_rng.randi_range(0,FOOTSTEP_COUNT-2)
		if variant>=int(state.last) and int(state.last)>=0:
			variant+=1
		state.last=variant
		remote_step_count+=1
		voice.stream=step_clips[variant]
		voice.pitch_scale=step_rng.randf_range(0.93,1.07)
		state.variation=step_rng.randf_range(-2.0,2.0)
		state.gain=remote_gain(distance)+float(state.variation)
		voice.volume_db=float(state.gain)+duck_now
		if AudioServer.get_driver_name()!="Dummy":
			voice.play()
	# Continuous distance gain follows a moving listener, even during an existing clip.
	if voice.playing:
		state.gain=lerpf(float(state.gain),remote_gain(distance)+float(state.variation),minf(1.0,dt*8.0))
		voice.volume_db=float(state.gain)+duck_now

func remote_gain(distance:float) -> float:
	return lerpf(-28.0,-48.0,smoothstep(0.0,REMOTE_RANGE,distance))

func clear_remote(index:int) -> void:
	if is_instance_valid(remote_voices[index]):
		remote_voices[index].stop()
	remote_states[index]={}

func stop_nearby_footsteps() -> void:
	for i in remote_voices.size():
		clear_remote(i)
	remote_stale=0.0

func set_stoppage(active:bool) -> void:
	if stoppage==active:
		return
	stoppage=active
	if stoppage:
		stop_footsteps()
		voices.gasp.stop()

func update_mix(delta:float) -> void:
	duck_hold=maxf(0.0,duck_hold-delta)
	var target:=DUCK_DB if duck_hold>0.0 else 0.0
	# Smooth attack and release, no sudden mutes or global master-volume changes.
	duck_now=move_toward(duck_now,target,delta*(65.0 if target<duck_now else 12.0))
	var crowd_target:=CROWD_STOPPED if stoppage else minf(-9.0,(CROWD_PRESSURE if loud else CROWD_NORMAL)+critical_level*2.8)
	goal_swell_remaining=maxf(0.0,goal_swell_remaining-delta)
	# Use the one existing crowd bed and cheer voice. No stacked emitters:
	# a close/late goal lifts the bed briefly even during the kickoff stoppage.
	if goal_swell_remaining>0.0:
		var excitement:=smoothstep(0.0,0.50,goal_swell_remaining)*goal_swell_strength
		crowd_target=minf(-10.0,maxf(crowd_target,CROWD_STOPPED+14.0*excitement))
	crowd_level=move_toward(crowd_level,crowd_target,delta*9.0)
	for key in base_gains:
		if not voices.has(key):
			continue
		var gain:float=base_gains[key]
		if key=="crowd":
			gain=crowd_level
		elif key=="breath":
			gain=breath_level
		voices[key].volume_db=gain if key in PRIORITY_CUES else gain+duck_now
	if is_instance_valid(step_voice):
		step_voice.volume_db=step_base_gain+duck_now
	for i in remote_states.size():
		if not remote_states[i].is_empty():
			remote_voices[i].volume_db=float(remote_states[i].gain)+duck_now

func _process(delta:float) -> void:
	# Defensive timeout for match restarts, pauses, finished games or missed hooks.
	if step_has_previous:
		step_stale+=delta
		if step_stale>=FOOTSTEP_TIMEOUT:
			stop_footsteps()
	remote_stale+=delta
	if remote_stale>=FOOTSTEP_TIMEOUT:
		stop_nearby_footsteps()
	for key in cue_cooldowns:
		cue_cooldowns[key]=maxf(0.0,float(cue_cooldowns[key])-delta)
	update_mix(delta)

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

func play(key:String) -> bool:
	if not voices.has(key) or float(cue_cooldowns.get(key,0.0))>0.0 or voices[key].playing:
		return false
	if key in PRIORITY_CUES:
		voices.gasp.stop()
		# Repeated goal-frame contacts or restart events cannot continually renew ducking.
		var hold:float={"post":0.26,"whistle":0.40,"cheer":0.55}[key]
		cue_cooldowns[key]=hold+0.25
		duck_hold=maxf(duck_hold,hold)
	elif key=="gasp":
		cue_cooldowns[key]=0.8
	elif key in ["pass","shot"]:
		cue_cooldowns[key]=0.08
	cue_count[key]=int(cue_count.get(key,0))+1
	if key in ["pass","shot","whistle","post"]:
		voices[key].pitch_scale=randf_range(0.94,1.06)
	if AudioServer.get_driver_name()!="Dummy":
		voices[key].play()
	return true

# Genuine shots near the attacking goal can produce a crowd gasp. An ordinary
# long-range strike or pass gets only its contact cue; priority events win.
func ball_contact(kind:String,origin:Vector3,team:int)->void:
	if not play(kind): return
	var goal_z:float=-52.5 if team==0 else 52.5
	if kind=="shot" and absf(origin.z-goal_z)<24.0 and absf(origin.x)<25.0 and duck_hold<=0.0:
		play("gasp")

# Only called by the authoritative goal-line hook, not by proximity or xG.
func goal_reaction(margin_after:int,late:bool)->void:
	goal_swell_strength=1.0 if absi(margin_after)<=1 and late else (0.82 if absi(margin_after)<=1 else 0.57)
	goal_swell_remaining=GOAL_SWELL_DURATION
	play("cheer")

func cancel_goal_swell()->void:
	goal_swell_remaining=0.0
	goal_swell_strength=0.0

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
		voices.breath.volume_db=breath_level+duck_now
		if tired>0.05 and pace>1.5 and breath_delay<=0.0:
			breath_delay=lerpf(2.5,0.95,tired)*randf_range(0.85,1.15)
			voices.breath.pitch_scale=randf_range(0.93,1.07)
			play("breath")

func set_critical(amount:float)->void:
	critical_level=clampf(amount,0.0,1.0)

var loud:=false
func pressure(active:bool) -> void:
	loud=active

func _exit_tree() -> void:
	stop_nearby_footsteps()
	for voice in voices.values():
		if is_instance_valid(voice):
			voice.stop()
	voices.clear()
