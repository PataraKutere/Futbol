extends Control
const Career=preload("res://scripts/career.gd")
const MatchAnalysisView=preload("res://scripts/match_analysis_view.gd")
var match_analysis_overlay:Control
var replay_seek_finger:=-1
const League=preload("res://scripts/league.gd")
const Identity=preload("res://scripts/club_identity.gd")
const ControlPreferences=preload("res://scripts/control_preferences.gd")
const TouchLayout=preload("res://scripts/touch_layout.gd")
const ScreenInsets=preload("res://scripts/screen_insets.gd")
const MatchDuration=preload("res://scripts/match_duration.gd")
const DeviceProbe=preload("res://scripts/device_match_probe.gd")
const AdaptiveGraphics=preload("res://scripts/adaptive_graphics.gd")
const Profile=preload("res://scripts/profile.gd")
const HudPrimitives=preload("res://scripts/hud_primitives.gd")
const BroadcastTheme=preload("res://assets/hud/broadcast_theme.tres")
const HudRegular=preload("res://assets/hud/fonts/Inter-Regular.ttf")
const HudBold=preload("res://assets/hud/fonts/Inter-Bold.ttf")
const MINT=Color("#00e676")
const CYAN=Color("#a9b5c6")
const ROLE_NAMES={"ST":"SANTRAFOR","LW":"SOL KANAT","RW":"SAĞ KANAT","CM":"ORTA SAHA","DM":"ÖN LİBERO","LB":"SOL BEK","CB":"STOPER","RB":"SAĞ BEK","GK":"KALECİ"}
const RADIUS_REF={"ORTA":48.0,"PAS":56.0,"ARA PAS":54.0,"DEPAR":72.0,"ŞUT":61.0}
var hud_scale:=0.8
var top_scale:=0.8
var chase_button:=Rect2()
var skill_button:=Rect2()
var touch_layout_profile:Dictionary={}
var touch_geometry:Dictionary={}
var touch_layout_mode:="attack"
var touch_layout_cache:Dictionary={}
var touch_layout_stamp:=""
var analog_home:=Vector2.ZERO
# The shot owns a visible circular cancellation target. Pass and cross
# retain their independent existing swipe radius.
var shot_cancel_center:=Vector2.ZERO
var shot_cancel_radius:=30.0
var shot_cancel_min_travel:=100.0
var shot_last_position:=Vector2.INF
var shot_release_axis:=Vector3.ZERO
var shot_axis_release_us:=0
var chase_key_blocked:=false
var live_last_us:=0
var live_frame_ms:=0.0
var battery_percent:=-1
var battery_next_us:=0
var hud_possession_seconds:=[0.0,0.0]
var hud_last_clock:=0.0
var hud_possession_start:=0.0
const ICONS={
	"ŞUT":preload("res://assets/hud/shot.svg"),
	"PAS":preload("res://assets/hud/pass.svg"),
	"ARA PAS":preload("res://assets/hud/through.svg"),
	"DEPAR":preload("res://assets/hud/sprint.svg"),
	"LOB":preload("res://assets/hud/lob.svg"),
	"ORTA":preload("res://assets/hud/cross.svg"),
	"ORTA İSTE":preload("res://assets/hud/cross.svg"),
	"TOPA KOŞ":preload("res://assets/hud/chase.svg"),
	"ÇALIM":preload("res://assets/hud/skill.svg"),
	"İPTAL":preload("res://assets/hud/cancel_shot.svg"),
	"BASKI":preload("res://assets/hud/press.svg"),
	"KAY":preload("res://assets/hud/slide.svg"),
	"MÜDAHALE":preload("res://assets/hud/tackle.svg"),
	"KURTAR":preload("res://assets/hud/save.svg"),
	"KAFA":preload("res://assets/hud/header.svg"),
	"İSTE":preload("res://assets/hud/request.svg"),
}
const SET_PIECE_STYLES:Array[String]=["YERDEN","PLASE","GÜÇLÜ","ORTA"]
var set_piece_style:="PLASE"
var set_piece_contact:=Vector2.ZERO
var set_piece_power:=0.2
var piece_fire_id:=-1
var piece_aim_id:=-1
var piece_contact_id:=-1
enum HUDState { ATTACK, DEFENSE, SET_PIECE }
var last_state:=HUDState.ATTACK
var piece_active_last:bool:
	get: return last_state==HUDState.SET_PIECE
var down_touch_ids:Dictionary={}
var blocked_touch_ids:Dictionary={}
var button_scale:=1.0
var feel_preset:="Dengeli"
var camera_response_rate:=7.0
var press_visual:Dictionary={}
var critical_visual:=0.0
var last_summary:Dictionary={}
var summary_title:=""
var summary_age:=100.0
const SHOT_SECONDS:=1.2
const GOAL_SECONDS:=1.8
const NOTICE_SECONDS:=1.05
var summary_total_age:=100.0
var defense_tip_age:=100.0
var defense_tip_seen:=false
const DEFENSE_HELP:="KAY: kayarak • MÜDAHALE: ayakta • BASKI: basılı tut"


var action_boxes:Dictionary={}


var axis := Vector2.ZERO
var sprint := false
var actions: Array[String] = []
var fingers: Dictionary = {}
var stick_id := -1
var stick_origin := Vector2.ZERO
var btns := {"ORTA":Vector2(0.7,0.6),"PAS":Vector2(0.79,0.79),"ŞUT":Vector2(0.92,0.69),"DEPAR":Vector2(0.92,0.91),"ARA PAS":Vector2(0.79,0.55)}
var hud := ""
var status := ""
var stamina := 1.0
var shot_hold := 0.0
var shot_pressed_us:=0
var shot_power := 0.5
var style:=""
var gesture_origin:=Vector2.ZERO
const HARD_PASS_SECONDS:=0.32
const FULL_PASS_SECONDS:=0.80
var pass_finger:=-1
var pass_kind:="PAS"
var pass_hold:=0.0
var pass_pressed_us:=0
var pass_origin:=Vector2.ZERO
var last_pass_axis:=Vector2.ZERO
var pass_release_world:=Vector3.ZERO
var pass_release_us:=0
var cross_release_world:=Vector3.ZERO
var cross_release_us:=0
var pass_cancelled:=false
var pass_request_at_press:=false
var pass_haptic_sent:=false
var pass_gesture:=""
var cross_id:=-1
var cross_hold:=0.0
var cross_pressed_us:=0
var cross_power:=0.5
var pass_power:=0.5
var kick_power_actions:Dictionary={}
var kick_style_actions:Dictionary={}
var kick_input_axis:=Vector2.ZERO
var kick_input_captured:=false
var kick_world_axis:=Vector3.ZERO
var kick_world_captured:=false
var kick_world_actions:Dictionary={}
var last_cross_axis:=Vector2.ZERO
var touch_deadzone:=0.10
var swipe_cancel_radius:=155.0
var gesture_cancelled:=false
var toast_text:=""
var toast_age:=0.0
var last_status:=""
var score_flash:=0.0
var last_score:=""
var banner_offset:=-28.0

func swipe(offset:Vector2,crossing:bool) -> String:
	if offset.length()<34: return ""
	if not crossing and offset.y< -45 and absf(offset.x)>45: return "AŞIRT"
	if absf(offset.x)>absf(offset.y): return "KAVİS" if crossing else "DIŞ"
	if crossing:
		return "SERT" if offset.y>0 else "YÜKSEK"
	return "PLASE" if offset.y>0 else "GÜÇ"

var shot_finger := -1

func shot_cancel_visible()->bool:
	return shot_finger!=-1 and fingers.get(shot_finger,"")=="ŞUT" and hud_state()==HUDState.ATTACK and not (is_instance_valid(game) and (game.finished or (game.has_method("replay_running") and game.replay_running())))

func shot_cancel_hit(pos:Vector2)->bool:
	return pos.distance_to(shot_cancel_center)<=shot_cancel_radius

func try_cancel_shot_at(pos:Vector2,allow_sweep:bool=true)->bool:
	if not shot_cancel_visible(): return false
	if gesture_cancelled: return true
	# Only the owned aiming pointer reaching the drawn target can latch.
	# The minimum path protects an accidental near press after layout change.
	var hit_point:=pos
	if not shot_cancel_hit(hit_point):
		if not allow_sweep: return false
		# Touch events can be sparse during a fast drag. Admit only the
		# segment actually traversed by this finger, not future motion.
		if not shot_last_position.is_finite() or shot_last_position.distance_squared_to(pos)<0.001: return false
		hit_point=Geometry2D.get_closest_point_to_segment(shot_cancel_center,shot_last_position,pos)
		if not shot_cancel_hit(hit_point): return false
	if hit_point.distance_to(gesture_origin)<shot_cancel_min_travel: return false
	gesture_cancelled=true
	style="İPTAL"
	shot_hold=0.0
	if OS.get_name()=="Android": Input.vibrate_handheld(30)
	queue_redraw()
	return true

func update_shot_gesture(pos:Vector2)->void:
	var cancelled:=try_cancel_shot_at(pos)
	shot_last_position=pos
	if cancelled or gesture_cancelled: return
	var new_style:=swipe(pos-gesture_origin,false)
	if style!=new_style and new_style!="" and OS.get_name()=="Android": Input.vibrate_handheld(22)
	style=new_style

var possession := ""
# Buttons keep their touch positions while their labels/actions follow team possession.
func hud_state() -> HUDState:
	if is_instance_valid(game):
		if game.has_method("set_piece_active") and game.set_piece_active():
			return HUDState.SET_PIECE
		if game.defense_active():
			return HUDState.DEFENSE
	return HUDState.ATTACK

func defensive() -> bool:
	return hud_state()==HUDState.DEFENSE

func action_for(button: String) -> String:
	if not defensive():
		if button=="ORTA" and is_instance_valid(game) and "restart" in game:
			if game.restart=="Santra":
				return "ORTA" if game.taker==game.user else "İSTE"
			if is_instance_valid(game.carrier) and game.carrier!=game.user: return "ORTA İSTE"
		return button
	match button:
		"PAS": return "BASKI"
		"ARA PAS": return "KAY"
		"ŞUT": return "KURTAR" if game.user.is_keeper else "MÜDAHALE"
	return button

# Independent, hold-to-run control. It is not a tackle request or a kick.
func chase_available() -> bool:
	return is_instance_valid(game) and "restart" in game and "on_field" in game and game.on_field and not game.finished and game.restart=="" and is_instance_valid(game.user) and game.carrier!=game.user and not (game.has_method("replay_running") and game.replay_running())

func chasing_ball() -> bool:
	if sync_input_mode(): return false
	var key_down:=Input.is_physical_key_pressed(KEY_V)
	if not key_down: chase_key_blocked=false
	elif not chase_available(): chase_key_blocked=true
	return chase_available() and (fingers.values().has("TOPA KOŞ") or (key_down and not chase_key_blocked))

func pressing() -> bool:
	if sync_input_mode(): return false
	return defensive() and (fingers.values().has("BASKI") or Input.is_physical_key_pressed(KEY_B))


func _ready() -> void:
	theme=BroadcastTheme
	# Optional additive resume from the actual match snapshot, missing key
	# safely means this scene's measured sample only.
	if is_instance_valid(game) and game.career_match:
		var resume:Dictionary=Career.session.get("resume",{})
		var prior:Variant=resume.get("hud_possession_seconds",[])
		var resumed_clock:=maxf(0,float(resume.get("clock",0.0)))
		hud_possession_start=resumed_clock
		if prior is Array and prior.size()==2 and (prior[0] is int or prior[0] is float) and (prior[1] is int or prior[1] is float):
			var a:=float(prior[0])
			var b:=float(prior[1])
			if is_finite(a) and is_finite(b) and a>=0.0 and b>=0.0 and a+b<=resumed_clock+0.10:
				hud_possession_seconds=[a,b]
				hud_possession_start=clampf(float(resume.get("hud_possession_start",resumed_clock)),0,resumed_clock)
		hud_last_clock=resumed_clock
	button_scale=ControlPreferences.button_scale()
	touch_layout_profile=ControlPreferences.get_touch_layout()
	feel_preset=ControlPreferences.get_preset()
	camera_response_rate=ControlPreferences.camera_response(feel_preset)
	default_camera_mode=ControlPreferences.get_camera_mode()
	mode=default_camera_mode
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	resized.connect(on_hud_resized)
	layout()
	var banner:=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	banner.tween_property(self,"banner_offset",0.0,0.32)
	if ControlPreferences.get_adaptive_graphics() and DisplayServer.get_name()!="headless":
		adaptive_graphics=AdaptiveGraphics.new(Engine.max_fps,ControlPreferences.get_msaa_2x())
		adaptive_graphics.apply(get_viewport())
	if DeviceProbe.session_opt_in:
		telemetry_enabled=true
		begin_device_match()

# Mode is synchronized before input dispatch, rather than one frame later.
# A finger held across a mode transition remains quarantined until RELEASE.
func sync_input_mode() -> bool:
	var state:=hud_state()
	var is_piece:=state==HUDState.SET_PIECE
	if state!=last_state:
		if state==HUDState.DEFENSE and not defense_tip_seen and not game.user.is_keeper:
			defense_tip_seen=true
			defense_tip_age=0.0
		if is_piece or piece_active_last:
			clear_input()
		else:
			# A turnover cancels pending kicks without releasing the stick or sprint.
			for id in fingers.keys():
				if fingers[id]!="DEPAR" and not (fingers[id]=="TOPA KOŞ" and chase_available()):
					blocked_touch_ids[id]=true
					fingers.erase(id)
			reset_pass_hold()
			cross_id=-1
			shot_finger=-1
			shot_last_position=Vector2.INF
			style=""
			clear_actions()
		last_state=state
		layout()
		if is_piece:
			set_piece_style="PLASE"
			set_piece_contact=Vector2.ZERO
			set_piece_power=0.2
	if not is_piece and is_instance_valid(game) and "restart" in game:
		for id in fingers.keys():
			var held:String=fingers[id]
			if (held=="TOPA KOŞ" and not chase_available()) or (held=="ÇALIM" and not skill_available()) or (held=="ORTA" and game.carrier!=game.user and not (game.restart=="Santra" and game.taker==game.user)):
				blocked_touch_ids[id]=true
				fingers.erase(id)
				if id==cross_id:
					cross_id=-1
					style=""
	if not Input.is_physical_key_pressed(KEY_V): chase_key_blocked=false
	elif is_piece or not chase_available(): chase_key_blocked=true
	return is_piece

func _physics_process(delta:float)->void:
	# Presentation-only fixed-tick observer. No possession/AI writes: only
	# actual controlled-ball durations, excluding loose ball & stoppages.
	if not is_instance_valid(game) or not game.is_physics_processing() or not ("restart" in game): return
	var elapsed:float=game.clock-hud_last_clock
	if elapsed< -0.10:
		hud_possession_seconds=[0.0,0.0]
		hud_possession_start=0.0
	hud_last_clock=game.clock
	# Only count a real advancing simulation tick. During restart or pause
	# the clock does not advance; test/camera jumps cannot fabricate a sample.
	if elapsed<=0.0 or elapsed>maxf(0.025,delta*1.25) or game.restart!="" or not is_instance_valid(game.carrier): return
	var side:int=game.carrier.team
	if side in [0,1]: hud_possession_seconds[side]+=elapsed

func sample_live_clock()->int:
	var now:=Time.get_ticks_usec()
	if not device_focus_lost and not device_paused:
		if live_last_us>0 and now>live_last_us:
			var value:=float(now-live_last_us)*0.001
			live_frame_ms=value if live_frame_ms<=0.0 else lerpf(live_frame_ms,value,0.16)
		live_last_us=now
	if now>=battery_next_us:
		battery_next_us=now+10000000
		battery_percent=-1
		if OS.has_method("get_power_percent_left"):
			var reading:Variant=OS.call("get_power_percent_left")
			if reading is int or reading is float:
				if float(reading)>=0 and float(reading)<=100: battery_percent=roundi(float(reading))
	return now

func _process(dt: float) -> void:
	var now_us:=sample_live_clock()
	if OS.get_name()=="Android" and now_us>=next_safe_area_us:
		next_safe_area_us=now_us+500000
		refresh_android_insets()
	if is_instance_valid(game) and game.finished and (shot_finger!=-1 or cross_id!=-1 or pass_finger!=-1 or stick_id!=-1 or not fingers.is_empty()):
		clear_input()
	var is_piece:=sync_input_mode()
	if is_piece:
		if "piece_style" in game: set_piece_style=game.piece_style
		if "piece_contact" in game: set_piece_contact=game.piece_contact
		if "piece_power" in game: set_piece_power=game.piece_power
	if is_piece and piece_fire_id!=-1:
		set_piece_power=minf(1.0,set_piece_power+dt*0.8)
		game.set_piece_power(set_piece_power)
	update_presentation(dt)
	if telemetry_enabled:
		device_process_frame(now_us)
	if adaptive_graphics!=null:
		if device_focus_lost or device_paused or not is_instance_valid(game) or game.finished:
			adaptive_last_us=0
			adaptive_graphics.reset_window()
		else:
			if adaptive_last_us>0 and adaptive_graphics.sample(now_us-adaptive_last_us):
				adaptive_graphics.apply(get_viewport())
			adaptive_last_us=now_us
	if shot_finger != -1 and not gesture_cancelled:
		shot_hold=charged_hold(shot_hold,shot_pressed_us,dt,now_us)
	if cross_id!=-1:
		cross_hold=charged_hold(cross_hold,cross_pressed_us,dt,now_us)
		var cross_axis:=movement()
		if cross_axis.length()>0.12: last_cross_axis=cross_axis
	update_pass_hold(dt)
	if status!=last_status:
		last_status=status
		if status=="Pas sana geliyor" or status=="":
			toast_text=""
		elif not status.begins_with("Test maçı"):
			toast_text=status
			toast_age=0.0
	toast_age+=dt
	defense_tip_age+=dt
	if is_instance_valid(game):
		var score_state:="%d:%d"%[game.score[0],game.score[1]]
		if last_score!="" and score_state!=last_score:
			score_flash=0.7
		last_score=score_state
	score_flash=maxf(0,score_flash-dt)
	# Controls still sample every incoming event; gameplay remains at 60 Hz.
	# The retained CanvasItem changes at 30 Hz idle / up to 60 Hz while
	# held. A 120 Hz render cap no longer rebuilds the full HUD 120 times/s.
	if hud_redraw_due(dt,shot_finger!=-1 or stick_id!=-1 or cross_id!=-1 or pass_finger!=-1 or not fingers.is_empty() or piece_fire_id!=-1 or piece_aim_id!=-1 or piece_contact_id!=-1):
		hud_redraw_requests+=1
		queue_redraw()

func _input(event: InputEvent) -> void:
	if is_instance_valid(game) and game.has_method("pause_menu_open") and game.pause_menu_open():
		if event is InputEventScreenTouch and (not event.pressed or event.canceled): cancel_finger(event.index)
		return
	if is_instance_valid(game) and "lan_mode" in game and game.lan_mode and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_TAB:
		append_touch_action("DEĞİŞTİR",0)
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(match_analysis_overlay):
		if event is InputEventScreenTouch and (not event.pressed or event.canceled):
			down_touch_ids.erase(event.index)
			blocked_touch_ids.erase(event.index)
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			close_match_analysis()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(game) and game.has_method("replay_running") and game.replay_running():
		if event is InputEventScreenTouch: touch(event.index,event.position,event.pressed and not event.canceled)
		elif event is InputEventScreenDrag and event.index==replay_seek_finger:
			replay_seek(event.position)
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_C: game.match_replay.cycle_angle()
				KEY_SPACE: game.match_replay.toggle_paused()
				KEY_LEFT: game.match_replay.seek_seconds(-0.5)
				KEY_RIGHT: game.match_replay.seek_seconds(0.5)
				KEY_V: game.match_replay.cycle_speed()
				_: game.skip_replay()
			queue_redraw()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_T:
		if is_instance_valid(game) and game.has_method("start_replay") and game.start_replay():
			get_viewport().set_input_as_handled()
			return
	var is_piece:=sync_input_mode()
	if event is InputEventScreenTouch:
		if event.canceled:
			cancel_finger(event.index)
		else:
			touch(event.index,event.position,event.pressed,Time.get_ticks_usec() if telemetry_enabled else 0)
	elif event is InputEventScreenDrag:
		if blocked_touch_ids.has(event.index): return
		if is_piece:
			piece_drag(event.index,event.position,event.relative)
			return
		if event.index==shot_finger:
			update_shot_gesture(event.position)
		elif event.index==cross_id:
			# Cross keeps its existing independent swipe style/cancel rule.
			var displacement:Vector2=event.position-gesture_origin
			gesture_cancelled=displacement.length()>swipe_cancel_radius
			var new_style:="İPTAL" if gesture_cancelled else swipe(displacement,true)
			if style!=new_style and new_style!="" and OS.get_name()=="Android": Input.vibrate_handheld(22)
			style=new_style
		if fingers.get(event.index,"")=="TOPA KOŞ" and event.position.distance_to(chase_button.get_center())>chase_button.size.x*0.5+22.0*hud_scale:
			fingers.erase(event.index)
			blocked_touch_ids[event.index]=true
		if event.index==pass_finger:
			update_pass_gesture(event.position)
		if event.index == stick_id:
			axis = ((event.position-stick_origin)/analog_travel()).limit_length()
	elif event is InputEventKey and event.pressed and not event.echo:
		if is_piece and event.keycode not in [KEY_SPACE,KEY_C,KEY_F3]:
			return
		match event.keycode:
			KEY_SPACE:
				if piece_active():
					game.set_piece_power(0.55)
					game.set_piece_fire()
					return
				shot_power = 0.55
				kick_world_actions[actions.size()]=camera_pitch_axis(movement())
				append_touch_action("ŞUT",0,"")
			KEY_L:
				if not defensive():
					kick_input_axis=movement()
					capture_kick_axis()
				append_touch_action("LOB",0,"")
			KEY_C: cycle_live_camera()
			KEY_F3: toggle_telemetry()
			KEY_E:
				if not defensive():
					kick_input_axis=movement()
					capture_kick_axis()
				append_touch_action("MÜDAHALE" if defensive() else "PAS",0,"",0.5)
			KEY_Q:
				if not defensive():
					kick_input_axis=movement()
					capture_kick_axis()
				append_touch_action("KAY" if defensive() else "ARA PAS",0,"")
			KEY_F: actions.append("MÜDAHALE")
			KEY_X: actions.append("KAY")
			KEY_R: actions.append("RESET")

# PAS releases exactly once; contextual teammate requests and defensive
# pressure retain their meanings, and cannot turn into a driven pass.
# Screen down follows the camera's backward axis on the pitch, not a
# fixed world Z or player yaw. Preserve analog magnitude for movement.
func camera_pitch_axis(screen_axis:Vector2)->Vector3:
	if screen_axis.length_squared()<0.000001: return Vector3.ZERO
	if not is_instance_valid(game) or not ("camera" in game) or not is_instance_valid(game.camera):
		return Vector3(screen_axis.x,0,screen_axis.y)
	var basis:Basis=game.camera.global_transform.basis
	var right:=Vector3(basis.x.x,0,basis.x.z).normalized()
	if right.length_squared()<0.1: right=Vector3.RIGHT
	var back:=right.cross(Vector3.UP).normalized()
	if back.dot(basis.z)<0.0: back=-back
	return (right*screen_axis.x+back*screen_axis.y).limit_length(1.0)

func capture_kick_axis()->void:
	kick_input_captured=true
	kick_world_axis=camera_pitch_axis(kick_input_axis)
	kick_world_captured=true
	kick_world_actions[actions.size()]=kick_world_axis

func kick_heading(action_index:int=-1)->Vector3:
	if action_index>=0 and kick_world_actions.has(action_index): return kick_world_actions[action_index]
	if action_index<0 and kick_world_captured: return kick_world_axis
	return camera_pitch_axis(kick_input_axis if action_index<0 and kick_input_captured else movement())

func requesting_pass()->bool:
	return is_instance_valid(game) and is_instance_valid(game.carrier) and game.carrier!=game.user and game.carrier.team==game.user.team

func reset_pass_hold()->void:
	pass_finger=-1
	pass_kind="PAS"
	pass_hold=0.0
	pass_pressed_us=0
	pass_cancelled=false
	pass_request_at_press=false
	pass_haptic_sent=false
	pass_gesture=""
	last_pass_axis=Vector2.ZERO
	pass_release_world=Vector3.ZERO
	pass_release_us=0

func update_pass_hold(dt:float)->void:
	if pass_finger==-1: return
	var now_axis:=movement()
	if now_axis.length()>0.12: last_pass_axis=now_axis
	if requesting_pass()!=pass_request_at_press:
		pass_cancelled=true
	# Monotonic time also covers a missed rendering frame. Accumulated
	# render delta keeps the existing controls' responsiveness contract.
	pass_hold=minf(FULL_PASS_SECONDS,maxf(pass_hold+maxf(0.0,dt),float(Time.get_ticks_usec()-pass_pressed_us)/1000000.0))
	if pass_hold>=HARD_PASS_SECONDS and not pass_cancelled and not pass_request_at_press and not pass_haptic_sent:
		pass_haptic_sent=true
		# Use the existing Android vibration route only; unsupported platforms
		# remain silent and no settings or new permission are required.
		if OS.get_name()=="Android": Input.vibrate_handheld(15)

# PAS swipe modifies the technique without adding any duplicate action
# circles. The original joystick (not the finger swipe) still chooses the ray.
func update_pass_gesture(pos:Vector2)->void:
	if pass_finger==-1: return
	var offset:=pos-pass_origin
	if offset.length()>swipe_cancel_radius:
		pass_cancelled=true
		return
	if pass_request_at_press or pass_cancelled:
		pass_gesture=""
		return
	# 40 logical pixels also work on the smallest supported landscape layout.
	pass_gesture=""
	if offset.length()<40.0: return
	if pass_kind=="ARA PAS":
		if offset.y< -34.0 and absf(offset.y)>absf(offset.x): pass_gesture="ARA LOB"
		return
	if offset.y< -34.0 and absf(offset.x)>34.0:
		pass_gesture="ARA LOB"
	elif offset.y< -34.0 and absf(offset.y)>absf(offset.x):
		pass_gesture="YÜKSEK"
	elif absf(offset.x)>38.0 and absf(offset.x)>absf(offset.y):
		pass_gesture="DIŞ"
	elif offset.y>40.0 and absf(offset.y)>absf(offset.x) and is_instance_valid(game) and game.carrier==game.user and game.user.position.z*(1.0 if game.user.team==0 else -1.0)>18.0:
		pass_gesture="UZAKLAŞTIR"

func held_pass_action()->String:
	if pass_cancelled: return "İPTAL"
	if pass_request_at_press: return "İSTE"
	if pass_gesture=="ARA LOB": return "HAVADAN ARA"
	if pass_kind=="ARA PAS": return "ARA PAS"
	if pass_gesture=="YÜKSEK": return "HAVADAN PAS"
	if pass_gesture=="DIŞ": return "DIŞ PAS"
	if pass_gesture=="UZAKLAŞTIR": return "UZAKLAŞTIR"
	return "SERT PAS" if pass_hold>=HARD_PASS_SECONDS else "PAS"

func touch(id: int, pos: Vector2, pressed: bool, input_event_us:int=0) -> void:
	if is_instance_valid(game) and game.has_method("pause_menu_open") and game.pause_menu_open():
		if not pressed: cancel_finger(id)
		return
	if is_instance_valid(match_analysis_overlay):
		if not pressed:
			down_touch_ids.erase(id)
			blocked_touch_ids.erase(id)
		return
	if is_instance_valid(game) and game.has_method("replay_running") and game.replay_running():
		if pressed:
			if down_touch_ids.has(id) or blocked_touch_ids.has(id): return
			if replay_angle_rect().has_point(pos):
				game.match_replay.cycle_angle()
			elif replay_pause_rect().has_point(pos):
				game.match_replay.toggle_paused()
			elif replay_speed_rect().has_point(pos):
				game.match_replay.cycle_speed()
			elif replay_timeline_rect().grow(8.0).has_point(pos):
				replay_seek_finger=id
				replay_seek(pos)
			else: game.skip_replay()
			queue_redraw()
			down_touch_ids[id]=true
			blocked_touch_ids[id]=true
		else:
			if replay_seek_finger==id: replay_seek_finger=-1
			down_touch_ids.erase(id)
			blocked_touch_ids.erase(id)
		return
	var is_piece:=sync_input_mode()
	if pressed:
		if blocked_touch_ids.has(id) or down_touch_ids.has(id):
			return
		down_touch_ids[id]=true
		queue_redraw() # discrete touch feedback; drag redraws are budgeted
	else:
		down_touch_ids.erase(id)
		queue_redraw()
		if blocked_touch_ids.erase(id):
			return
	if not pressed:
		if piece_release(id): return
		if id==pass_finger:
			update_pass_gesture(pos)
			update_pass_hold(0.0)
			if not pass_cancelled and not defensive() and not (is_instance_valid(game) and game.finished):
				pass_power=clampf(maxf(pass_hold,float(Time.get_ticks_usec()-pass_pressed_us)*0.000001)/FULL_PASS_SECONDS,0.20,1.0)
				kick_input_axis=movement()
				var preserve_axis:=kick_input_axis.length()<=0.12 and stick_id==-1 and pass_release_us>0 and Time.get_ticks_usec()-pass_release_us<=120000
				if preserve_axis: kick_input_axis=last_pass_axis
				capture_kick_axis()
				if preserve_axis:
					kick_world_axis=pass_release_world
					kick_world_actions[actions.size()]=pass_release_world
				var action:="LOB" if pass_gesture in ["YÜKSEK","ARA LOB","UZAKLAŞTIR"] else ("ARA PAS" if pass_kind=="ARA PAS" else ("SERT PAS" if held_pass_action()=="SERT PAS" else "PAS"))
				append_touch_action(action,input_event_us,pass_gesture,pass_power)
			reset_pass_hold()
		if id==cross_id:
			cross_id=-1
			var displacement:=pos-gesture_origin
			# A release position is an actual sample even if the OS coalesced
			# every drag event. No imaginary path is inferred.
			gesture_cancelled=displacement.length()>swipe_cancel_radius
			if not gesture_cancelled:
				style=swipe(displacement,true)
			if not gesture_cancelled:
				cross_power=maxf(0.20,charged_hold(cross_hold,cross_pressed_us,0.0,Time.get_ticks_usec()))
				kick_input_axis=movement()
				var preserve_axis:=kick_input_axis.length()<=0.12 and stick_id==-1 and cross_release_us>0 and Time.get_ticks_usec()-cross_release_us<=120000
				if preserve_axis: kick_input_axis=last_cross_axis
				capture_kick_axis()
				if preserve_axis:
					kick_world_axis=cross_release_world
					kick_world_actions[actions.size()]=cross_release_world
				append_touch_action("ORTA",input_event_us,style)
			else:
				style=""
			cross_pressed_us=0
			gesture_cancelled=false
		if id == shot_finger:
			# A release on the target itself also cancels if the platform did
			# not deliver the final drag. Only real drag events sweep a path;
			# a release elsewhere is not evidence of an intermediate swipe.
			try_cancel_shot_at(pos,false)
			if not gesture_cancelled: style=swipe(pos-gesture_origin,false)
			shot_finger = -1
			shot_last_position=Vector2.INF
			if not gesture_cancelled:
				shot_power=maxf(0.20,charged_hold(shot_hold,shot_pressed_us,0.0,Time.get_ticks_usec()))
				var shot_axis:=camera_pitch_axis(movement())
				if shot_axis.length()<=0.12 and stick_id==-1 and shot_axis_release_us>0 and Time.get_ticks_usec()-shot_axis_release_us<=120000:
					shot_axis=shot_release_axis
				kick_world_actions[actions.size()]=shot_axis
				if style=="GÜÇ" and shot_power>=0.82: style="POWER"
				append_touch_action("ŞUT",input_event_us,style)
			else:
				style=""
			shot_pressed_us=0
			gesture_cancelled=false
			queue_redraw()
		if id == stick_id:
			# Preserve the final directed sample even when both fingers lift
			# within one rendering/physics frame.
			var final_axis:=movement()
			if pass_finger!=-1 and final_axis.length()>0.12:
				last_pass_axis=final_axis
				pass_release_world=camera_pitch_axis(final_axis)
				pass_release_us=Time.get_ticks_usec()
			if cross_id!=-1 and final_axis.length()>0.12:
				last_cross_axis=final_axis
				cross_release_world=camera_pitch_axis(final_axis)
				cross_release_us=Time.get_ticks_usec()
			if shot_finger!=-1 and movement().length()>0.12:
				shot_release_axis=camera_pitch_axis(movement())
				shot_axis_release_us=Time.get_ticks_usec()
			stick_id = -1
			axis = Vector2.ZERO
		fingers.erase(id)
		sprint = fingers.values().has("DEPAR")
		return
	if is_instance_valid(game) and "lan_mode" in game and game.lan_mode and lan_switch_rect().has_point(pos):
		append_touch_action("DEĞİŞTİR",input_event_us)
		return
	if is_instance_valid(game) and game.has_method("analysis_report_available") and game.analysis_report_available() and match_analysis_button_rect().has_point(pos):
		open_match_analysis()
		return
	if is_instance_valid(game) and game.has_method("replay_available") and game.replay_available() and replay_button_rect().has_point(pos):
		game.start_replay()
		return
	if telemetry_button().has_point(pos):
		toggle_telemetry()
		return
	if career_button().has_point(pos):
		if game:
			game.back_request()
		else:
			get_tree().call_deferred("change_scene_to_file","res://creator.tscn")
		return
	if camera_button().has_point(pos):
		cycle_live_camera()
		return
	if is_instance_valid(game) and game.finished:
		if finish_button().has_point(pos): append_touch_action("PAS",input_event_us)
		return
	if is_piece:
		piece_press(id,pos)
		return
	if game and not game.on_field:
		return
	if shot_cancel_visible() and shot_cancel_hit(pos):
		blocked_touch_ids[id]=true
		return
	var action:=action_at(pos)
	var fixed:bool=bool(touch_geometry.get("analog_fixed",false))
	var custom:bool=bool(touch_geometry.get("custom",false))
	var analog_hit:=pos.distance_to(analog_home)<=analog_radius() if fixed else (pos.x>=inset and pos.x < size.x*0.45 and pos.y > size.y*0.35 and pos.y<=size.y-safe_bottom)
	if stick_id==-1 and analog_hit and (not custom or not occupied_action_at(pos)):
		stick_id=id
		stick_origin=analog_home if fixed else pos
		axis=Vector2.ZERO
		return
	if action=="": return
	if action=="TOPA KOŞ" and fingers.values().has("TOPA KOŞ"): return
	# Only one pending kick gesture at a time; stick and sprint still work
	# concurrently, while an accidental second kick finger cannot double-fire.
	if action in ["PAS","ARA PAS","ORTA","ŞUT","ÇALIM"] and (pass_finger!=-1 or cross_id!=-1 or shot_finger!=-1): return
	if action=="ÇALIM" and fingers.values().has("ÇALIM"): return
	fingers[id]=action
	if action=="DEPAR":
		sprint=true
	elif action=="PAS" or (action=="ARA PAS" and not requesting_pass()):
		pass_finger=id
		pass_kind=action
		pass_hold=0.0
		pass_pressed_us=Time.get_ticks_usec()
		pass_origin=pos
		last_pass_axis=movement()
		pass_release_world=Vector3.ZERO
		pass_release_us=0
		pass_cancelled=false
		pass_request_at_press=requesting_pass()
		pass_haptic_sent=false
		pass_gesture=""
	elif action in ["ORTA","ŞUT"]:
		if cross_id==-1 and shot_finger==-1:
			gesture_origin=pos
			style=""
			gesture_cancelled=false
			if action=="ORTA":
				cross_id=id
				cross_hold=0.0
				cross_pressed_us=Time.get_ticks_usec()
				last_cross_axis=movement()
				cross_release_world=Vector3.ZERO
				cross_release_us=0
			else:
				shot_finger=id
				shot_release_axis=Vector3.ZERO
				shot_axis_release_us=0
				shot_last_position=pos
				shot_hold=0.0
				shot_pressed_us=Time.get_ticks_usec()
	elif action in ["İSTE","ORTA İSTE"]:
		append_touch_action(action,input_event_us)
	elif action not in ["BASKI","TOPA KOŞ"]:
		if action in ["ARA PAS","ÇALIM"]:
			kick_input_axis=movement()
			capture_kick_axis()
		append_touch_action(action,input_event_us)

func cancel_finger(id:int) -> void:
	sync_input_mode()
	down_touch_ids.erase(id)
	blocked_touch_ids.erase(id)
	if id==piece_fire_id:
		piece_fire_id=-1
	if id==piece_aim_id:
		piece_aim_id=-1
	if id==piece_contact_id:
		piece_contact_id=-1
	if id==pass_finger:
		reset_pass_hold()
	if id==shot_finger:
		shot_finger=-1
		shot_pressed_us=0
		shot_hold=0.0
		shot_last_position=Vector2.INF
	if id==cross_id:
		cross_id=-1
		cross_pressed_us=0
		cross_hold=0.0
	if id==stick_id:
		stick_id=-1
		axis=Vector2.ZERO
	fingers.erase(id)
	sprint=fingers.values().has("DEPAR")
	if shot_finger==-1 and cross_id==-1:
		gesture_cancelled=false
		style=""

func movement() -> Vector2:
	if sync_input_mode() and not piece_user_can_move(): return Vector2.ZERO
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var v:=(axis+keys).limit_length()
	return v.normalized()*maxf(0,(v.length()-touch_deadzone)/maxf(0.01,1.0-touch_deadzone))

var mode := 0
var modes := ControlPreferences.CAMERA_MODES
var default_camera_mode:=ControlPreferences.DEFAULT_CAMERA_MODE
var game: Node3D
var redraw_time := 0.0
var hud_redraw_requests:=0

func hud_redraw_due(dt:float,responsive:bool)->bool:
	var interval:=1.0/(60.0 if responsive else 30.0)
	redraw_time+=maxf(0.0,dt)
	if redraw_time+0.00000001<interval: return false
	# Preserve residual time at 90 Hz and irregular render intervals. Drop
	# missed redraws rather than catching up with duplicate work after a stall.
	redraw_time=maxf(0.0,redraw_time-floorf((redraw_time+0.00000001)/interval)*interval)
	return true

func charged_hold(previous:float,pressed_us:int,dt:float,now_us:int)->float:
	var elapsed:=float(maxi(0,now_us-pressed_us))*0.000001/0.8 if pressed_us>0 else 0.0
	return clampf(maxf(previous+maxf(0.0,dt)/0.8,elapsed),0.0,1.0)
var inset := 30.0
var safe_top := 0.0
var safe_bottom := 0.0
var next_safe_area_us:=0
var telemetry_enabled := false
# Optional measurement, allocated only after explicit opt-in. Completed
# results live in DeviceProbe RAM across two matches, never in career saves.
var device_probe:DeviceProbe
var adaptive_graphics:AdaptiveGraphics
var adaptive_last_us:=0
var device_rate_previous:=Vector2i(1,1)
var device_focus_lost:=false
var device_paused:=false
const FRAME_WINDOW := 180
var frame_ms := PackedFloat32Array()
var frame_cursor := 0
var telemetry_elapsed := 0.0
var telemetry_last_tick := 0
var telemetry_p95 := 0.0
var panel_styles: Dictionary = {}

func top_pill(index:int)->Rect2:
	var widths:=[87.0,124.0,145.0]
	var gap:=9.0*top_scale
	var right:=size.x-inset
	var x:=right
	for j in range(2,index-1,-1):
		x-=widths[j]*top_scale
		if j>index: x-=gap
	return Rect2(x,safe_top+70.0*top_scale,widths[index]*top_scale,38.0*top_scale)

# Keep the active pitch view and directional input in the same basis even
# when a camera button and a pass release are delivered within one tick.
func cycle_live_camera()->void:
	mode=(mode+1)%ControlPreferences.CAMERA_MODES.size()
	if is_instance_valid(game) and game.has_method("live_camera_changed"):
		game.live_camera_changed()
	queue_redraw()

func camera_button() -> Rect2:
	return top_pill(0)

func career_button() -> Rect2:
	return top_pill(1)

func telemetry_button() -> Rect2:
	return top_pill(2)

func toggle_telemetry() -> void:
	telemetry_enabled = not telemetry_enabled
	DeviceProbe.session_opt_in=telemetry_enabled
	if not telemetry_enabled: DeviceProbe.benchmark_active=false
	reset_telemetry_window()
	if telemetry_enabled:
		begin_device_match()
	else:
		device_probe=null
	queue_redraw()

func reset_telemetry_window()->void:
	frame_ms.clear()
	frame_cursor=0
	telemetry_elapsed=0.0
	telemetry_p95=0.0
	telemetry_last_tick=0

func begin_device_match()->void:
	if not telemetry_enabled or not is_instance_valid(game) or game.finished: return
	device_probe=DeviceProbe.new(game.clock,match_seconds(),Engine.max_fps)
	reset_telemetry_window()

func device_match_finished()->void:
	if not telemetry_enabled or device_probe==null or device_probe.completed: return
	if not is_instance_valid(game): return
	if adaptive_graphics!=null:
		device_probe.quality_switches=adaptive_graphics.switches
		device_probe.final_scale=get_viewport().scaling_3d_scale
	device_probe.finalize(game.clock,game.score)
	telemetry_last_tick=0
	queue_redraw()

func device_measurement_gap()->void:
	adaptive_last_us=0
	if adaptive_graphics!=null: adaptive_graphics.reset_window()
	telemetry_last_tick=0
	if device_probe!=null: device_probe.note_gap()

func device_process_frame(now_override:int=0)->void:
	if not is_instance_valid(game) or device_focus_lost or device_paused: return
	if game.finished:
		device_match_finished()
		return
	if device_probe==null or device_probe.completed or game.clock+0.20<device_probe.last_clock:
		begin_device_match()
	if device_probe==null: return
	var now:=now_override if now_override>0 else Time.get_ticks_usec()
	if telemetry_last_tick>0:
		var interval:int=now-telemetry_last_tick
		if interval>0:
			record_frame(interval/1000000.0)
			device_probe.frame_us(interval,device_rate_previous.x,device_rate_previous.y)
	telemetry_last_tick=now
	device_rate_previous=Vector2i(game.rate,game.bench_effective_rate)
	device_probe.last_clock=game.clock
	if now>=device_probe.next_draw_us:
		var draw_count:int=0
		if DisplayServer.get_name()!="headless":
			draw_count=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		device_probe.draw_counter(now,draw_count)
		device_probe.engine_monitor(Performance.get_monitor(Performance.TIME_PROCESS),Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))

func kick_power(action_index:int,action:String)->float:
	var fallback:=shot_power if action=="ŞUT" else (cross_power if action=="ORTA" else pass_power)
	return float(kick_power_actions.get(action_index,fallback))

func kick_style(action_index:int)->String:
	# Legacy/direct fixture injection has a global style but no queued
	# snapshot. Production touch actions always store an exact style.
	return str(kick_style_actions.get(action_index,style))

func append_touch_action(action:String,input_event_us:int,action_style:String="",action_power:float=-1.0)->void:
	if action in ["PAS","SERT PAS","ARA PAS","LOB","ORTA","ŞUT"]:
		var fallback:=0.5 if action in ["ARA PAS","LOB"] else kick_power(-1,action)
		kick_power_actions[actions.size()]=clampf(action_power,0.0,1.0) if action_power>=0.0 else fallback
		kick_style_actions[actions.size()]=action_style
	if telemetry_enabled and device_probe!=null and input_event_us>0:
		device_probe.queue_action(actions.size(),action,input_event_us)
	actions.append(action)

func device_action_read(index:int,action:String)->void:
	# Called exactly on normal gameplay action dispatch, not on shot contact
	# or display presentation. No wall timer reads unless a real touch token exists.
	if device_probe!=null and device_probe.has_action(index):
		device_probe.consume_action(index,action,Time.get_ticks_usec())

func device_discard_actions()->void:
	if device_probe!=null: device_probe.discard_actions()

func clear_actions()->void:
	actions.clear()
	kick_input_captured=false
	kick_input_axis=Vector2.ZERO
	kick_world_captured=false
	kick_world_axis=Vector3.ZERO
	kick_world_actions.clear()
	kick_power_actions.clear()
	kick_style_actions.clear()
	if telemetry_enabled: device_discard_actions()

func record_frame(dt: float) -> void:
	if frame_ms.size()<FRAME_WINDOW:
		frame_ms.append(dt*1000.0)
	else:
		frame_ms[frame_cursor]=dt*1000.0
		frame_cursor=(frame_cursor+1)%FRAME_WINDOW
	telemetry_elapsed+=dt
	if telemetry_elapsed>=0.5 and frame_ms.size()>0:
		var ordered := frame_ms.duplicate()
		ordered.sort()
		telemetry_p95=ordered[clampi(ceili(ordered.size()*0.95)-1,0,ordered.size()-1)]
		telemetry_elapsed=0.0

func telemetry_lines() -> PackedStringArray:
	var ai_count := 0
	var ball_count := 0
	var audio_count := 0
	var shot := "—"
	if is_instance_valid(game):
		ball_count=1 if is_instance_valid(game.ball) and not game.ball.freeze else 0
		for p in game.players:
			if is_instance_valid(p) and p!=game.user and not p.discipline_dismissed and game.is_physics_processing():
				ai_count+=1
		if is_instance_valid(game.sounds):
			for player in game.sounds.voices.values():
				if is_instance_valid(player) and player.playing:
					audio_count+=1
		var deviation: Variant = game.get("last_shot_deviation_deg") if "last_shot_deviation_deg" in game else null
		if deviation is float and deviation>=0.0:
			shot="%.1f°" % deviation
	return PackedStringArray([
		"%d FPS   •   p95 %s ms" % [Engine.get_frames_per_second(),"%.1f" % telemetry_p95 if telemetry_p95>0 else "—"],
		"Top %d   •   AI %d   •   Ses %d" % [ball_count,ai_count,audio_count],
		"Son şut sapması: "+shot])

func draw_telemetry() -> void:
	var rect := Rect2(size.x-inset-280,telemetry_button().end.y+9,280,109 if device_probe!=null else 84)
	panel(rect,Color("081727ef"))
	var lines := telemetry_lines()
	for j in range(lines.size()):
		label_at(lines[j],rect.position+Vector2(rect.size.x*0.5,16+j*25),16,Color("#c9f7f3"))
	if device_probe!=null:
		var message:="Maç ölçümü • %d kare"%device_probe.frames.samples
		if device_probe.completed: message="Maç ölçümü tamamlandı"
		label_at(message,rect.position+Vector2(rect.size.x*0.5,90),14,Color("#6df1ca"))

func layout_context()->String:
	return ("keeper" if is_instance_valid(game) and is_instance_valid(game.user) and game.user.is_keeper else "defense") if defensive() else "attack"

func on_hud_resized()->void:
	if not down_touch_ids.is_empty(): clear_input()
	layout()

func apply_safe_padding(next:Vector3)->bool:
	if Vector3(inset,safe_top,safe_bottom).is_equal_approx(next): return false
	inset=next.x
	safe_top=next.y
	safe_bottom=next.z
	return true

func refresh_android_insets()->void:
	update_safe_padding(ScreenInsets.live_match_padding(size))

func update_safe_padding(padding:Vector3)->void:
	if not apply_safe_padding(padding): return
	# System bars, cutout and orientation can change without a canvas resize.
	# Quarantine an existing drag before moving the controls underneath it.
	if not down_touch_ids.is_empty(): clear_input()
	layout()

func layout() -> void:
	if OS.get_name()=="Android":
		apply_safe_padding(ScreenInsets.live_match_padding(size))
	if size.x<=0 or size.y<=0:
		return
	var usable:=Vector2(size.x-inset*2,size.y-safe_top-safe_bottom)
	hud_scale=clampf(minf(usable.y/756.0,usable.x/1235.0),0.52,1.18)
	# More readable broadcast text on wide phones. Width bound leaves
	# breathing room between all three header groups even at 16:9.
	top_scale=clampf(minf(usable.y/680.0+0.055,usable.x/1160.0),0.52,1.10)
	touch_layout_mode=layout_context()
	var safe_rect:=Rect2(Vector2(inset,safe_top),usable)
	# Turnovers switch context often; resolve only once per actual display,
	# safe area, size preference and profile. No per-frame layout search.
	var stamp:=str([safe_rect,hud_scale,top_scale,button_scale,touch_layout_profile])
	if stamp!=touch_layout_stamp:
		touch_layout_stamp=stamp
		touch_layout_cache.clear()
	if not touch_layout_cache.has(touch_layout_mode):
		touch_layout_cache[touch_layout_mode]=TouchLayout.resolve(safe_rect,hud_scale,top_scale,button_scale,touch_layout_profile,touch_layout_mode)
	touch_geometry=touch_layout_cache[touch_layout_mode]
	var centers:Dictionary=touch_geometry.centers
	for key in btns: btns[key]=Vector2(centers[key])/size
	analog_home=centers["ANALOG"]
	var chase_radius:=button_radius("TOPA KOŞ")
	chase_button=Rect2(Vector2(centers["TOPA KOŞ"])-Vector2.ONE*chase_radius,Vector2.ONE*chase_radius*2.0)
	var skill_radius:=button_radius("ÇALIM")
	skill_button=Rect2(Vector2(centers["ÇALIM"])-Vector2.ONE*skill_radius,Vector2.ONE*skill_radius*2.0)
	shot_cancel_radius=touch_geometry.cancel_radius
	shot_cancel_min_travel=100.0*hud_scale
	shot_cancel_center=touch_geometry.cancel
	layout_bench_speed_button()
	queue_redraw()

func button_radius(key:String)->float:
	return float(touch_geometry.get("radii",{}).get(key,float(TouchLayout.RADII.get(key,56.0))*hud_scale*button_scale))

func control_alpha(key:String)->float:
	return float(touch_geometry.get("alpha",{}).get(key,1.0))

func control_tint(color:Color,key:String)->Color:
	color.a*=control_alpha(key)
	return color

func analog_radius()->float:
	return float(touch_geometry.get("radii",{}).get("ANALOG",110.0*hud_scale))

func analog_travel()->float:
	return 72.0*analog_radius()/maxf(1.0,110.0*hud_scale)

func skill_available()->bool:
	return is_instance_valid(game) and "restart" in game and game.on_field and not game.finished and game.restart=="" and game.carrier==game.user and not defensive() and not (game.has_method("replay_running") and game.replay_running())

func occupied_action_at(pos:Vector2)->bool:
	if pos.distance_to(chase_button.get_center())<=chase_button.size.x*0.5: return true
	if not defensive() and pos.distance_to(skill_button.get_center())<=skill_button.size.x*0.5: return true
	for key in btns:
		if pos.distance_to(btns[key]*size)<=button_radius(key): return true
	return false

func circle_button_visible(key:String)->bool:
	if not is_instance_valid(game) or not ("restart" in game): return true
	if key=="ORTA": return circle_button_enabled(key)
	if key=="ŞUT" and requesting_pass() and game.restart=="":
		return game.intended_receiver==game.user and game.receive_window>0.0
	return true

func circle_button_enabled(key:String)->bool:
	if key=="ORTA":
		return hud_state()==HUDState.ATTACK and (not is_instance_valid(game) or not ("restart" in game) or (game.on_field and not game.finished and ((game.restart=="" and is_instance_valid(game.carrier)) or (game.restart=="Santra" and is_instance_valid(game.taker) and game.taker.team==game.user.team))))
	return true

func action_at(pos:Vector2)->String:
	if touch_layout_mode!=layout_context(): layout()
	if not defensive() and pos.distance_to(skill_button.get_center())<=skill_button.size.x*0.5:
		return "ÇALIM" if skill_available() else ""
	# Reserve this independent hit box even when the user owns the ball:
	# tapping the disabled button cannot leak into a neighboring action.
	if chase_button.has_point(pos):
		return "TOPA KOŞ" if chase_available() and pos.distance_to(chase_button.get_center())<=chase_button.size.x*0.5 else ""
	var nearest:=""
	var closest:=INF
	for key in btns:
		var distance:float=pos.distance_to(btns[key]*size)
		var radius:=button_radius(key)
		if distance<=radius and distance/maxf(radius,1.0)<closest:
			closest=distance/maxf(radius,1.0)
			nearest=key
	if nearest=="" or not circle_button_enabled(nearest) or not circle_button_visible(nearest): return ""
	return action_for(nearest)

func analog_center()->Vector2:
	return stick_origin if stick_id!=-1 else analog_home

func radar_rect()->Rect2:
	var extent:=Vector2(270,158)*hud_scale
	return Rect2(Vector2(size.x*0.5,size.y-safe_bottom-113.0*hud_scale)-extent*0.5,extent)

func broadcast_atmosphere()->String:
	var mode_name:String=str(game.get("atmosphere_mode")) if is_instance_valid(game) and "atmosphere_mode" in game else "day"
	return mode_name if mode_name in ["day","sunset","night"] else "day"

# StyleBoxFlat stores integer border widths. Scale only the daylight card,
# compensating its size, corner radius and shadow in local coordinates.
const DAY_PANEL_SCALE:=1.5
var day_card:StyleBoxFlat

func daylight_card()->StyleBoxFlat:
	if day_card==null:
		day_card=BroadcastTheme.get_stylebox("panel","BroadcastDay").duplicate()
		day_card.set_corner_radius_all(6)
		day_card.shadow_offset/=DAY_PANEL_SCALE
		day_card.shadow_size=1
		day_card.border_color=Color(0.64,0.74,0.84,0.66)
	return day_card

func broadcast_panel(rect:Rect2,active:bool=false)->void:
	var weather:=broadcast_atmosphere()
	if weather=="day" and not active:
		draw_set_transform(rect.position,0.0,Vector2.ONE*DAY_PANEL_SCALE)
		draw_style_box(daylight_card(),Rect2(Vector2.ZERO,rect.size/DAY_PANEL_SCALE))
		draw_set_transform(Vector2.ZERO)
		return
	var panel_type:="BroadcastSelected" if active else ("BroadcastNight" if weather=="night" else ("BroadcastSunset" if weather=="sunset" else "BroadcastDay"))
	draw_style_box(BroadcastTheme.get_stylebox("panel",panel_type),rect)

func hud_font_size(base:float,scale:float)->int:
	return maxi(10,roundi(base*scale))

# Layout/measurement cache is presentation-only. The text, font weight, requested
# size and exact width limit are all part of the key, so a resize, new label or
# career profile cannot reuse stale dimensions. The bounded cache is per HUD.
const HUD_TEXT_CACHE_LIMIT:=512
var hud_text_cache:Dictionary={}

func hud_text_metrics(t:String,px:int,bold:bool=false,max_width:float=0.0)->Vector2:
	var key:=[t,px,bold,max_width]
	if hud_text_cache.has(key): return hud_text_cache[key]
	var font:Font=HudBold if bold else HudRegular
	var actual:=px
	var w:=font.get_string_size(t,0,-1,actual).x
	if max_width>0:
		while actual>9 and w>max_width:
			actual-=1
			w=font.get_string_size(t,0,-1,actual).x
	var measured:=Vector2(w,actual)
	if hud_text_cache.size()>=HUD_TEXT_CACHE_LIMIT: hud_text_cache.clear()
	hud_text_cache[key]=measured
	return measured

func hud_text(t:String,center:Vector2,px:int,c:Color=Color.WHITE,bold:bool=false,max_width:float=0.0)->void:
	var font:Font=HudBold if bold else HudRegular
	var measured:=hud_text_metrics(t,px,bold,max_width)
	var actual:=int(measured.y)
	draw_string(font,center+Vector2(-measured.x*0.5,actual*0.35),t,0,-1,actual,c)

func player_display_name()->String:
	if not is_instance_valid(game) or not is_instance_valid(game.user): return "Futbolcu"
	var identity:Dictionary=game.user.identity
	var full:=(str(identity.get("first",""))+" "+str(identity.get("last",""))).strip_edges()
	return full.left(24) if full!="" else "Futbolcu"

func lan_switch_rect()->Rect2:
	return Rect2(profile_rect().position+Vector2(148,80)*top_scale,Vector2(199,33)*top_scale)

func current_possession_label()->Array:
	if not is_instance_valid(game) or not is_instance_valid(game.user): return ["BOŞ TOP",Color("#b7c6d3")]
	if game.finished: return ["MAÇ SONU",Color("#b7c6d3")]
	if game.user_dismissed: return ["OYUN DIŞI",Color("#ff8989")]
	if game.career_match and not game.on_field: return ["YEDEK",Color("#b7c6d3")]
	if not is_instance_valid(game.carrier): return ["BOŞ TOP",Color("#d6c576")]
	if game.carrier==game.user: return ["TOP SENDE",Color("#54dfae")]
	if game.carrier.team==game.user.team: return ["TAKIMINDA",Color("#78c9f4")]
	return ["RAKİPTE",Color("#ff8989")]

func possession_share()->Vector2:
	var total:float=float(hud_possession_seconds[0])+float(hud_possession_seconds[1])
	if total<=0.0: return Vector2(-1,-1)
	var left:float=float(hud_possession_seconds[0])/total
	return Vector2(left,1.0-left)

func profile_rect()->Rect2:
	return Rect2(Vector2(inset,safe_top+62.0*top_scale),Vector2(347,67)*top_scale)

func career_status_rect()->Rect2:
	var rows:=1 if not is_instance_valid(game) or not game.on_field else (3 if telemetry_enabled else 2)
	var height:=28.0+24.0*(rows-1)
	return Rect2(profile_rect().position+Vector2(0,120)*top_scale,Vector2(275,height)*top_scale)

func bench_speed_rect()->Rect2:
	# Place the native spectator control below its actual career card, not
	# over the possession badge. Use the same safe-area and shared scale.
	var card:=career_status_rect()
	var available:=maxf(0.0,size.x-inset-card.position.x)
	var extent:=Vector2(minf(available,maxf(184.0,card.size.x)),maxf(48.0,46.0*top_scale))
	var origin:=Vector2(card.position.x,card.end.y+maxf(8.0,10.0*top_scale))
	return Rect2(origin,extent)

func layout_bench_speed_button()->void:
	if not is_instance_valid(game) or not "speed_button" in game or not is_instance_valid(game.speed_button): return
	var button:Button=game.speed_button
	if not button.visible: return
	var rect:=bench_speed_rect()
	button.position=rect.position
	button.custom_minimum_size=Vector2.ZERO
	button.add_theme_font_size_override("font_size",maxi(14,hud_font_size(18.0,top_scale)))
	button.size=rect.size

func score_rect(mid:Vector2)->Rect2:
	return Rect2(mid-Vector2(185,27.5)*top_scale,Vector2(370,55)*top_scale)

func top_mid()->Vector2:
	return Vector2(size.x*0.5,safe_top+89.5*top_scale)

func clear_input() -> void:
	replay_seek_finger=-1
	chase_key_blocked=Input.is_physical_key_pressed(KEY_V)
	reset_pass_hold()
	for id in down_touch_ids:
		blocked_touch_ids[id]=true
	piece_fire_id=-1
	piece_aim_id=-1
	piece_contact_id=-1
	style=""
	cross_id=-1
	fingers.clear()
	clear_actions()
	axis=Vector2.ZERO
	stick_id=-1
	shot_finger=-1
	shot_last_position=Vector2.INF
	sprint=false
	shot_hold=0
	shot_pressed_us=0
	cross_hold=0.0
	cross_pressed_us=0
	last_cross_axis=Vector2.ZERO
	cross_release_world=Vector3.ZERO
	cross_release_us=0
	shot_release_axis=Vector3.ZERO
	shot_axis_release_us=0
	gesture_cancelled=false

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if not device_focus_lost and not device_paused and telemetry_enabled: device_measurement_gap()
		device_focus_lost=true
		clear_input()
		down_touch_ids.clear()
		blocked_touch_ids.clear()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or what==NOTIFICATION_WM_WINDOW_FOCUS_IN:
		device_focus_lost=false
		telemetry_last_tick=0
		live_last_us=0
	elif what==NOTIFICATION_PAUSED:
		if not device_paused and not device_focus_lost and telemetry_enabled: device_measurement_gap()
		device_paused=true
	elif what==NOTIFICATION_UNPAUSED:
		device_paused=false
		telemetry_last_tick=0
		live_last_us=0

func panel(rect:Rect2,c:Color) -> void:
	if not panel_styles.has(c):
		var box_style:=StyleBoxFlat.new()
		box_style.bg_color=c
		box_style.set_corner_radius_all(12)
		panel_styles[c]=box_style
	draw_style_box(panel_styles[c],rect)

func label_at(t:String,center:Vector2,px:int,c:=Color.WHITE) -> void:
	hud_text(t,center,px,c)

func radar_point(pos:Vector3) -> Vector2:
	return radar_point_in_rect(pos,radar_rect().grow(-8.0*hud_scale))

func radar_point_in_rect(pos:Vector3,rect:Rect2)->Vector2:
	# Horizontal pitch in all camera modes. Blue's attacking direction -Z
	# maps toward the right goal, actual lateral X maps top/bottom.
	var uv:=Vector2(-pos.z/105.0,pos.x/68.0).clamp(Vector2(-0.5,-0.5),Vector2(0.5,0.5))
	return rect.get_center()+uv*rect.size

func draw_star(at:Vector2,radius:float,tint:Color)->void:
	var points:=PackedVector2Array()
	for i in range(10):
		var angle:float=-PI*0.5+i*PI/5.0
		points.append(at+Vector2(cos(angle),sin(angle))*radius*(1.0 if i%2==0 else 0.44))
	draw_colored_polygon(points,tint)

var radar_batch:=HudPrimitives.new()

func radar() -> void:
	var outer:=radar_rect()
	var pitch_rect:=outer.grow(-8.0*hud_scale)
	broadcast_panel(outer)
	radar_batch.begin()
	# Sprite includes the SVG stroke's two-reference-unit antialias gutter.
	radar_batch.quad(pitch_rect.grow(2.0*hud_scale),HudPrimitives.PITCH)
	for p in game.players:
		if p.discipline_dismissed: continue
		var at:=radar_point_in_rect(p.position,pitch_rect)
		radar_batch.quad(HudPrimitives.centered(at,12.0*hud_scale),HudPrimitives.BLUE if p.team==0 else HudPrimitives.RED)
	var ball_at:=radar_point_in_rect(game.ball.position,pitch_rect)
	radar_batch.quad(HudPrimitives.centered(ball_at,12.0*hud_scale),HudPrimitives.BALL)
	if game.on_field:
		var star_at:=radar_point_in_rect(game.user.position,pitch_rect)
		radar_batch.quad(HudPrimitives.centered(star_at,12.0*hud_scale),HudPrimitives.STAR)
	draw_mesh(radar_batch.finish(),HudPrimitives.TEXTURE)

# Same normalized physical input power as the eventual release event; no
# additional interpolation or a fictional speed. 20% is the actual minimum.
func live_charge()->Dictionary:
	if not is_instance_valid(game) or game.finished or not game.on_field or defensive(): return {}
	if piece_active() and piece_fire_id!=-1 and is_instance_valid(game.taker) and game.taker==game.user:
		return {"charge":clampf(set_piece_power,0.2,1.0),"caption":set_piece_style.capitalize(),"style":set_piece_style}
	if (requesting_pass() and shot_finger==-1) or (game.restart!="" and game.taker!=game.user): return {}
	if shot_finger!=-1 and not gesture_cancelled:
		var selected:=style
		if selected=="" and game.has_method("manual_air_shot_style"): selected=game.manual_air_shot_style(game.user)
		var charge:=clampf(shot_hold,0.20,1.0)
		if selected=="GÜÇ" and charge>=0.82: selected="POWER"
		var label:="Havadan Şut" if charge>=0.4 else "Yerden Şut"
		if selected!="": label={"PLASE":"Plase","AŞIRT":"Aşırtma","GÜÇ":"Sert Şut","POWER":"Güçlü Şut","DIŞ":"Dış Şut","VOLE":"Vole","YARIM VOLE":"Yarım Vole","RÖVEŞATA":"Röveşata","KAFA":"Kafa"}.get(selected,selected.capitalize())
		return {"charge":charge,"caption":label,"style":selected}
	if cross_id!=-1 and not gesture_cancelled:
		return {"charge":clampf(cross_hold,0.20,1.0),"caption":{"YÜKSEK":"Yüksek Orta","SERT":"Sert / Alçak Orta","KAVİS":"Falsolu Orta"}.get(style,"Orta"),"style":style}
	if pass_finger!=-1 and not pass_cancelled and not pass_request_at_press:
		var kind:=held_pass_action()
		return {"charge":clampf(pass_hold/FULL_PASS_SECONDS,0.20,1.0),"caption":{"PAS":"Pas","SERT PAS":"Sert Pas","ARA PAS":"Ara Pas","HAVADAN PAS":"Havadan Pas","HAVADAN ARA":"Havadan Ara Pas","DIŞ PAS":"Dış Ayak Pas","UZAKLAŞTIR":"Uzaklaştır"}.get(kind,kind),"style":pass_gesture}
	return {}

func field_overlay_point(actor:Node3D,height:float)->Vector2:
	if not is_instance_valid(game) or not is_instance_valid(actor) or not is_instance_valid(game.camera): return Vector2.INF
	var world:=actor.global_position+Vector3.UP*height
	if game.camera.is_position_behind(world): return Vector2.INF
	var point:Vector2=game.camera.unproject_position(world)
	var safe:=Rect2(Vector2(inset,safe_top+122*top_scale),size-Vector2(inset*2,safe_top+safe_bottom+142*top_scale))
	return point if safe.has_point(point) else Vector2.INF

func carrier_identity(actor:Node3D)->Dictionary:
	if not is_instance_valid(actor): return {}
	var data:Dictionary=actor.identity.duplicate()
	var listed: int=game.players.find(actor)
	var role:=str(data.get("role",""))
	if actor.is_keeper: role="GK"
	elif role.is_empty() and listed>=0: role=["ST","LW","RW","CM","CM","DM","LB","CB","CB","RB","GK"][listed%11]
	if role.is_empty(): role="CM"
	data.role=role
	var name:=(str(data.get("first",""))+" "+str(data.get("last",""))).strip_edges()
	# AI roster without personal names is honestly identified by actual shirt
	# number; do not invent identity or modify the underlying skills.
	if name.is_empty() or str(data.get("last",""))=="Takım": name="No %d"%actor.jersey_number
	return {"name":name.left(18),"role":role,"gen":Profile.rating(data),"team":actor.team}

func draw_carrier_identity()->void:
	if not is_instance_valid(game) or not ("restart" in game) or game.finished or not is_instance_valid(game.carrier): return
	var actor:Node3D=game.carrier
	var point:=field_overlay_point(actor,2.42)
	if not point.is_finite(): return
	var data:=carrier_identity(actor)
	if data.is_empty(): return
	var sc:=clampf(top_scale,0.60,0.92)
	var line:="%s | %s | %d GEN"%[data.name,data.role,data.gen]
	var width:=clampf(float(hud_text_metrics(line,hud_font_size(12,sc),true,190*sc).x)+16*sc,92*sc,202*sc)
	var r:=Rect2(point-Vector2(width*0.5,18*sc),Vector2(width,22*sc))
	if r.position.x<inset or r.end.x>size.x-inset: return
	draw_rect(r,Color("#10212cdb"))
	var tint:=Color("#6ac4ff") if int(data.team)==0 else Color("#ff868d")
	draw_rect(Rect2(r.position,Vector2(2.5*sc,r.size.y)),tint)
	hud_text(line,r.get_center()+Vector2(1,0),hud_font_size(12,sc),Color.WHITE,true,r.size.x-9*sc)

# Shoulder camera can place the boots just above the minimap. Keep the
# small feedback block readable, shifting it only enough to avoid the radar.
func player_charge_bar(at:Vector2)->Rect2:
	var sc:=clampf(top_scale,0.65,1.0)
	var width:=103*sc
	var r:=Rect2(at+Vector2(-width*0.5,8*sc),Vector2(width,9*sc))
	var radar:=radar_rect()
	var complete:=Rect2(r.position+Vector2(-27*sc,-2*sc),Vector2(157,36)*sc)
	if radar.intersects(complete):
		r.position.y=minf(r.position.y,radar.position.y-36*sc)
	return r

func draw_player_charge()->void:
	var data:=live_charge()
	if data.is_empty(): return
	var at:=field_overlay_point(game.user,0.035)
	if not at.is_finite(): return
	var sc:=clampf(top_scale,0.65,1.0)
	var r:=player_charge_bar(at)
	var width:=r.size.x
	var charge:float=data.charge
	# Dark rim + thin filled bar follows exact charge, disappearing on release.
	broadcast_panel(r.grow(3*sc))
	draw_rect(r,Color("#506274"))
	var tint:=power_color(charge,false)
	draw_rect(Rect2(r.position,Vector2(r.size.x*charge,r.size.y)),tint)
	var caption:="%s • %d%%"%[str(data.caption).to_upper(),roundi(charge*100)]
	var caption_width:=maxf(width,154*sc)
	var label_rect:=Rect2(r.get_center()+Vector2(-caption_width*0.5,10*sc),Vector2(caption_width,19*sc))
	broadcast_panel(label_rect)
	hud_text(caption,label_rect.get_center(),hud_font_size(12,sc),Color.WHITE,true,label_rect.size.x-6*sc)

func draw_receiver_lock()->void:
	if not is_instance_valid(game) or not ("pending_kick" in game) or not is_instance_valid(game.camera): return
	var mate:CharacterBody3D=null
	if game.pending_kick.get("actor")==game.user and game.pending_kick.get("pass_intent",{}).get("target_lock",false):
		mate=game.pending_kick.get("receiver")
	elif game.pass_awaited and game.release_player==game.user and game.last_pass_intent.get("target_lock",false):
		mate=game.intended_receiver
	if not is_instance_valid(mate): return
	var point:=mate.global_position+Vector3.UP*2.18
	if game.camera.is_position_behind(point): return
	var at:Vector2=game.camera.unproject_position(point)
	if not Rect2(Vector2.ZERO,size).has_point(at): return
	var wing:=Vector2(7,-5)*hud_scale
	var mark:=PackedVector2Array([at+Vector2(-wing.x,wing.y),at,at+wing])
	draw_polyline(mark,Color("#10222ce6"),5.0*hud_scale,true)
	draw_polyline(mark,MINT,2.5*hud_scale,true)

func ball_indicator() -> void:
	if not is_instance_valid(game) or not game.camera or not game.ball:
		return
	var point:Vector3=game.ball.global_position
	var screen:Vector2=game.camera.unproject_position(point)
	var behind:bool=game.camera.is_position_behind(point)
	var safe:=Rect2(Vector2(inset,125+safe_top),size-Vector2(inset*2,260+safe_top+safe_bottom))
	if not behind and safe.has_point(screen):
		return
	var delta:=screen-size*0.5
	if behind:
		delta=-delta
	if delta.length_squared()<0.01:
		delta=Vector2.UP
	var direction:=delta.normalized()
	var horizontal:float=(safe.size.x*0.5)/maxf(absf(direction.x),0.001)
	var vertical:float=(safe.size.y*0.5)/maxf(absf(direction.y),0.001)
	var at:=safe.get_center()+direction*minf(horizontal,vertical)
	var cross:=direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([at+direction*10,at-direction*9+cross*6,at-direction*9-cross*6]),Color("#ffdd75"))

func primitive_sprite(center:Vector2,extent:float,region:Rect2,tint:Color=Color.WHITE)->void:
	draw_texture_rect_region(HudPrimitives.TEXTURE,HudPrimitives.centered(center,extent),region,tint)

func draw_analog()->void:
	var center:=analog_center()
	var r:=analog_radius()
	primitive_sprite(center,r*1.04,HudPrimitives.ANALOG,control_tint(Color.WHITE,"ANALOG"))
	primitive_sprite(center+axis*r*0.43,r*0.45,HudPrimitives.KNOB,control_tint(Color.WHITE,"ANALOG"))

func circle_caption(key:String,action:String,active:bool)->String:
	if key=="ORTA": return action
	var teammate:bool=not defensive() and is_instance_valid(game) and is_instance_valid(game.carrier) and game.carrier!=game.user and game.carrier.team==game.user.team
	var caption:="İSTE" if key=="PAS" and teammate else action
	if key in ["PAS","ARA PAS"] and active and action==pass_kind and pass_finger!=-1: caption=held_pass_action()
	if key=="ARA PAS" and teammate: caption="KOŞU İSTE"
	if key=="ŞUT" and teammate: caption="ŞUT" if circle_button_visible(key) else "İSTE"
	if key=="ŞUT" and is_instance_valid(game) and game.has_method("can_request_header") and game.can_request_header(game.user): caption="KAFA"
	if active and style!="" and action in ["ŞUT","ORTA"] and caption!="KAFA": caption=style
	return caption

func draw_circle_action(key:String)->void:
	if not circle_button_visible(key): return
	var enabled:=circle_button_enabled(key)
	var action:=action_for(key)
	var pressed:=enabled and fingers.values().has(action)
	var center:Vector2=btns[key]*size
	var feedback:=float(press_visual.get(key,1.0)) if feel_preset=="Akıcı" else (ControlPreferences.press_scale(feel_preset) if pressed else 1.0)
	var r:=button_radius(key)*feedback
	primitive_sprite(center,r*1.16,HudPrimitives.body_region(broadcast_atmosphere(),enabled,pressed),control_tint(Color.WHITE,key))
	if key=="ŞUT" and not defensive():
		primitive_sprite(center,r*1.16,HudPrimitives.SHOT_RING,control_tint(Color.WHITE if enabled else Color(1,1,1,0.48),key))
		# A live arc mirrors the physically accepted hold, not decoration or an invented power.
		if pressed and not gesture_cancelled:
			var charge:=clampf(shot_hold,0.20,1.0)
			draw_arc(center,r*1.015,-PI*0.5,-PI*0.5+TAU*charge,40,control_tint(power_color(charge),key),maxf(2.0,3.0*hud_scale),true)

	elif key=="DEPAR":
		primitive_sprite(center,r*1.16,HudPrimitives.SPRINT_RING,control_tint(Color.WHITE if enabled else Color(1,1,1,0.48),key))

	var caption:=circle_caption(key,action,pressed)
	var icon_name:=caption if ICONS.has(caption) else action
	var ink:=Color("#eff7f9") if enabled else Color("#8da4b1a6")
	if pressed: ink=Color.WHITE
	ink=control_tint(ink,key)
	var icon_size:=r*0.86
	var texture:Texture2D=ICONS.get(icon_name,ICONS["ŞUT"])
	var at:=center-Vector2(0,r*0.19)
	draw_texture_rect(texture,Rect2(at-Vector2.ONE*icon_size*0.5,Vector2.ONE*icon_size),false,ink)
	hud_text(caption,center+Vector2(0,r*0.46),hud_font_size(16 if caption.length()<9 else 12.5,r/float(TouchLayout.RADII[key])),ink,true,r*1.75)

func draw_chase_button()->void:
	if not chase_available(): return
	var enabled:=chase_available()
	var held:=enabled and fingers.values().has("TOPA KOŞ")
	var center:=chase_button.get_center()
	var feedback:=float(press_visual.get("TOPA KOŞ",1.0)) if feel_preset=="Akıcı" else (ControlPreferences.press_scale(feel_preset) if held else 1.0)
	var r:=button_radius("TOPA KOŞ")*feedback
	# Identical circular skin/size vocabulary to ŞUT, not a text pill.
	primitive_sprite(center,r*1.16,HudPrimitives.body_region(broadcast_atmosphere(),enabled,held),control_tint(Color.WHITE,"TOPA KOŞ"))
	var ink:=control_tint(Color.WHITE if held else (Color("#eff7f9") if enabled else Color("#8da4b1a6")),"TOPA KOŞ")
	var icon_size:=Vector2.ONE*r*0.86
	var at:=center-Vector2(0,r*0.19)
	draw_texture_rect(ICONS["TOPA KOŞ"],Rect2(at-icon_size*0.5,icon_size),false,ink)
	hud_text("TOPA KOŞ",center+Vector2(0,r*0.46),hud_font_size(16,r/61.0),ink,true,r*1.75)

func draw_skill_button()->void:
	if not skill_available(): return
	var enabled:bool=skill_available() and float(game.skill_move_cooldown)<=0.0 and game.user.stamina>=0.16
	var held:=fingers.values().has("ÇALIM")
	var center:=skill_button.get_center()
	var r:=button_radius("ÇALIM")*(ControlPreferences.press_scale(feel_preset) if held else 1.0)
	primitive_sprite(center,r*1.16,HudPrimitives.body_region(broadcast_atmosphere(),enabled,held),control_tint(Color.WHITE,"ÇALIM"))
	var ink:=control_tint(Color.WHITE if held else (Color("#eff7f9") if enabled else Color("#8da4b1a6")),"ÇALIM")
	var icon_size:=Vector2.ONE*r*0.86
	draw_texture_rect(ICONS["ÇALIM"],Rect2(center-Vector2(0,r*0.19)-icon_size*0.5,icon_size),false,ink)
	hud_text("ÇALIM",center+Vector2(0,r*0.46),hud_font_size(16,r/46.0),ink,true,r*1.75)
	if float(game.skill_move_cooldown)>0.0:
		var recovery:=1.0-clampf(float(game.skill_move_cooldown)/1.15,0.0,1.0)
		draw_arc(center,r*0.96,-PI*0.5,-PI*0.5+TAU*recovery,24,Color("#65ddcf"),2.5*hud_scale,true)

func draw_shot_cancel_target()->void:
	if not shot_cancel_visible(): return
	var start:Vector2=btns["ŞUT"]*size
	var heading:=(shot_cancel_center-start).normalized()
	var from:=start+heading*button_radius("ŞUT")*1.22
	var to:=shot_cancel_center-heading*(shot_cancel_radius+6.0*hud_scale)
	var red:=Color("#ff747c")
	# Small, readable dashed guide to the real hitbox, only during charge.
	for i in range(5):
		draw_line(from.lerp(to,float(i)/5.0),from.lerp(to,(float(i)+0.50)/5.0),Color(1.0,0.45,0.48,0.67),maxf(1.2,2.0*hud_scale),true)
	var arrow:=heading*8.0*hud_scale
	var side:=heading.orthogonal()*5.0*hud_scale
	draw_colored_polygon(PackedVector2Array([to,to-arrow+side,to-arrow-side]),red)
	var fill:=Color("#87363cea") if gesture_cancelled else Color("#291f2df2")
	draw_circle(shot_cancel_center,shot_cancel_radius,fill,true,-1,true)
	draw_arc(shot_cancel_center,shot_cancel_radius-1.0,0.0,TAU,48,red,maxf(1.5,2.6*hud_scale),true)
	var icon_size:=Vector2.ONE*shot_cancel_radius*0.75
	var icon_at:=shot_cancel_center-Vector2(0,shot_cancel_radius*0.21)
	draw_texture_rect(ICONS["İPTAL"],Rect2(icon_at-icon_size*0.5,icon_size),false,Color.WHITE if gesture_cancelled else red)
	hud_text("İPTAL",shot_cancel_center+Vector2(0,shot_cancel_radius*0.46),hud_font_size(13,hud_scale*button_scale),Color.WHITE,true,shot_cancel_radius*1.72)
	hud_text("İPTAL EDİLDİ" if gesture_cancelled else "BURAYA SÜRÜKLE",shot_cancel_center+Vector2(0,shot_cancel_radius+10.0*hud_scale),hud_font_size(12,hud_scale),red,true,132.0*hud_scale)

func draw_player_avatar(at:Vector2,r:float)->void:
	var identity:Dictionary=game.user.identity if is_instance_valid(game) and is_instance_valid(game.user) else {}
	var skin:Color=[Color("#bd845d"),Color("#936143"),Color("#e0ae89"),Color("#734b36")][clampi(int(identity.get("skin",2)),0,3)]
	var hair:Color=[Color("#29201b"),Color("#70503b"),Color("#73452e"),Color("#4d3521")][clampi(int(identity.get("hair_color",0)),0,3)]
	var shirt:Color=game.user.shirt if is_instance_valid(game) and is_instance_valid(game.user) else Color("#2982c9")
	draw_circle(at,r,Color("#263b50"),true,-1,true)
	draw_circle(at+Vector2(0,r*0.31),r*0.57,shirt,true,-1,true)
	draw_circle(at+Vector2(0,-r*0.12),r*0.40,skin,true,-1,true)
	draw_rect(Rect2(at+Vector2(-r*0.13,r*0.11),Vector2(r*0.26,r*0.27)),skin)
	if int(identity.get("hair",0))!=3:
		draw_arc(at+Vector2(0,-r*0.19),r*0.36,PI,TAU,18,hair,r*0.16,true)
	draw_arc(at,r,0,TAU,30,Color("#7d9db05b"),1,true)

func sky_label_rect(status:bool)->Rect2:
	var sc:=top_scale
	var width:=(204.0 if status else 90.0)*sc
	return Rect2(size.x-inset-width if status else inset,safe_top+29*sc,width,28*sc)

func draw_profile_card()->void:
	var rect:=profile_rect()
	var sc:=top_scale
	broadcast_panel(sky_label_rect(false))
	hud_text(str(ProjectSettings.get_setting("application/config/brand_name","FUTBOL")),sky_label_rect(false).get_center(),hud_font_size(19,sc),CYAN,true)
	broadcast_panel(rect)
	var avatar:=rect.position+Vector2(32,33.5)*sc
	draw_player_avatar(avatar,21*sc)
	var number:=int(game.user.jersey_number) if is_instance_valid(game) and is_instance_valid(game.user) else 9
	var name_text:="%d • %s"%[number,player_display_name()]
	hud_text(name_text,rect.position+Vector2(190,22)*sc,hud_font_size(18,sc),Color.WHITE,true,248*sc)
	var identity:Dictionary=game.user.identity if is_instance_valid(game) and is_instance_valid(game.user) else {}
	var role:=str(ROLE_NAMES.get(str(identity.get("role","ST")),str(identity.get("role","ST"))))
	var gen:=Profile.rating(identity)
	var role_rect:=Rect2(rect.position+Vector2(194,37)*sc,Vector2(143,22)*sc)
	broadcast_panel(role_rect)
	hud_text("%s • %d GEN"%[role,gen],role_rect.get_center(),hud_font_size(13.5,sc),Color("#d5e4eb"),true,role_rect.size.x-7*sc)
	var stamina_value:float=clampf(float(game.user.stamina),0,1) if is_instance_valid(game) and is_instance_valid(game.user) else stamina
	var a:=rect.position+Vector2(68,48)*sc
	var b:=rect.position+Vector2(183,48)*sc
	draw_line(a,b,Color("#304857"),8*sc,true)
	if stamina_value>0.0:
		draw_line(a,a.lerp(b,stamina_value),Color("#15b981") if stamina_value>0.25 else Color("#e7ac5c"),8*sc,true)
	var current:=current_possession_label()
	var badge:=Rect2(rect.position+Vector2(0,80)*sc,Vector2(139,33)*sc)
	broadcast_panel(badge,current[0]=="TOP SENDE")
	var dot:=badge.position+Vector2(15,16.5)*sc
	draw_circle(dot,6*sc,Color(current[1],0.24),true,-1,true)
	draw_circle(dot,4*sc,current[1],true,-1,true)
	hud_text(current[0],badge.get_center()+Vector2(7*sc,0),hud_font_size(14,sc),Color.WHITE,true,badge.size.x-26*sc)
	if is_instance_valid(game) and "lan_mode" in game and game.lan_mode:
		var change:=lan_switch_rect()
		broadcast_panel(change,true)
		hud_text("OYUNCU DEĞİŞTİR",change.get_center(),hud_font_size(14,sc),Color.WHITE,true,change.size.x-10*sc)

func draw_runtime_status()->void:
	var sc:=top_scale
	var strip:=sky_label_rect(true)
	broadcast_panel(strip)
	var right:=strip.end.x-7*sc
	var y:=strip.get_center().y
	var fps:=Engine.get_frames_per_second()
	var fps_text:="%d FPS"%fps if fps>0 else "— FPS"
	var ms_text:="%.1f ms"%live_frame_ms if live_frame_ms>0.0 else "— ms"
	hud_text(fps_text+" • "+ms_text,Vector2(right-122*sc,y),hud_font_size(15,sc),Color("#accedc"),false,136*sc)
	var battery_at:=Vector2(right-42*sc,y)
	draw_rect(Rect2(battery_at-Vector2(11,5)*sc,Vector2(18,10)*sc),Color("#b6c4d0"),false,1)
	draw_rect(Rect2(battery_at+Vector2(8,-2)*sc,Vector2(2,4)*sc),Color("#b6c4d0"))
	if battery_percent>=0:
		draw_rect(Rect2(battery_at-Vector2(9,3)*sc,Vector2(14.0*battery_percent/100.0,6)*sc),Color("#8aadb6"))
	hud_text("%d%%"%battery_percent if battery_percent>=0 else "—",Vector2(right-14*sc,y),hud_font_size(14,sc),Color("#b6c4d0"),false,40*sc)
	var items:=[camera_button(),career_button(),telemetry_button()]
	for i in range(items.size()):
		var r:Rect2=items[i]
		broadcast_panel(r,i==2 and telemetry_enabled)
	var c:=camera_button().get_center()
	hud_text(ControlPreferences.CAMERA_LABELS[clampi(mode,0,ControlPreferences.CAMERA_LABELS.size()-1)],c-Vector2(6*sc,0),hud_font_size(14,sc),Color.WHITE,true,camera_button().size.x-20*sc)
	var arrow:=camera_button().end-Vector2(12,19)*sc
	draw_colored_polygon(PackedVector2Array([arrow+Vector2(-4,-2)*sc,arrow+Vector2(4,-2)*sc,arrow+Vector2(0,4)*sc]),Color("#a3b6c6"))
	var pause_caption:="DURAKLAT"
	if is_instance_valid(game) and game.lan_mode: pause_caption="MENÜ"
	elif is_instance_valid(game) and game.finished: pause_caption="KARİYERİM" if game.career_match else "ANA MENÜ"
	hud_text(pause_caption,career_button().get_center()-Vector2(8*sc,0),hud_font_size(14,sc),Color.WHITE,true,career_button().size.x-22*sc)
	var hamburger:=career_button().end-Vector2(14,19)*sc
	if pause_caption=="DURAKLAT":
		for j in [-3,3]: draw_line(hamburger+Vector2(j,-5)*sc,hamburger+Vector2(j,5)*sc,Color("#a3b6c6"),2.0,true)
	else:
		for j in [-1,0,1]: draw_line(hamburger+Vector2(-5,j*4)*sc,hamburger+Vector2(5,j*4)*sc,Color("#a3b6c6"),1.2,true)
	hud_text("PERFORMANS",telemetry_button().get_center()-Vector2(8*sc,0),hud_font_size(14,sc),MINT if telemetry_enabled else Color.WHITE,true,telemetry_button().size.x-22*sc)
	var bolt:=telemetry_button().end-Vector2(14,19)*sc
	draw_texture_rect(ICONS["DEPAR"],Rect2(bolt-Vector2(7,9)*sc,Vector2(14,18)*sc),false,MINT if telemetry_enabled else Color("#a5b9c8"))

func summary_visible()->bool:
	var duration:=GOAL_SECONDS if summary_title.begins_with("GOL") else SHOT_SECONDS
	return not last_summary.is_empty() and summary_total_age<duration

func message_rect(mid:Vector2,wide:bool=false)->Rect2:
	var extent:=Vector2(minf((390 if wide else 290)*top_scale,size.x-2*inset),30*top_scale)
	return Rect2(mid+Vector2(0,82*top_scale)-extent*0.5,extent)

func draw_incoming_toast(mid:Vector2)->void:
	if not is_instance_valid(game): return
	var incoming:bool=game.intended_receiver==game.user and is_instance_valid(game.user) and game.receive_window>0
	if not game.finished and not incoming and not piece_active() and summary_visible():
		draw_shot_summary(mid)
		return
	var message:=live_notice(incoming)
	if message=="": return
	var rect:=message_rect(mid,message==DEFENSE_HELP)
	broadcast_panel(rect)
	hud_text(message,rect.get_center(),hud_font_size(15,top_scale),MINT if incoming else Color.WHITE,true,rect.size.x-12*top_scale)

func live_notice(incoming:bool)->String:
	var message:="PAS SANA GELİYOR" if incoming else (toast_text if toast_age<NOTICE_SECONDS else "")
	if game.finished and game.match_abandoned_by_discipline:
		message="MAÇ TATİL EDİLDİ • 7 OYUNCU ALTI"
	elif game.finished:
		message="MAÇ SONU" if not game.career_match else ("SONUÇ KAYDEDİLDİ" if game.result_saved else "KAYIT BAŞARISIZ • TEKRAR DENE")
	elif message=="" and defensive() and not game.user.is_keeper and defense_tip_age<2.6:
		message=DEFENSE_HELP
	return message

var career_task_cache:Dictionary={}
var career_task_cache_key:=""

func draw_career_status(mid:Vector2)->void:
	if not is_instance_valid(game) or not game.career_match: return
	var minutes:=roundi(float(game.career_stats.seconds)*90/240)
	var grade:=Career.rating(game.career_stats,game.user.identity.get("role","ST"),signi(game.score[0]-game.score[1])) if game.on_field else 0.0
	var sc:=top_scale
	var e:Dictionary=game.career_stats
	var r:=career_status_rect()
	broadcast_panel(r)
	var summary:="%d dk • %.1f puan"%[minutes,grade] if game.on_field else "YEDEK • Giriş %d. dk"%roundi(game.sub_at*90/match_seconds())
	if not game.on_field and ("user_dismissed" in game) and game.user_dismissed:
		summary="OYUN DIŞI • Kırmızı kart"
	if Career.session.get("kind","")=="trial": summary+=" • Baraj %.2f"%float(Career.club(Career.session.club).get("threshold",6.25))
	hud_text(summary,r.position+Vector2(r.size.x*0.5,14*sc),hud_font_size(13,sc),MINT,false,r.size.x-12*sc)
	if game.on_field:
		var role:String=game.user.identity.get("role","ST")
		var kind:String=game.match_kind
		var key:=role+":"+kind
		if key!=career_task_cache_key:
			career_task_cache_key=key
			career_task_cache=Career.RoleForm.assignment(role,kind)
		var position:=Career.RoleForm.position_rating(e)
		var position_text:="…" if position<0 else str(position)
		hud_text("Konum %s • %s %d/%d"%[position_text,career_task_cache.short,Career.RoleForm.count(career_task_cache,e),career_task_cache.target],r.position+Vector2(r.size.x*0.5,38*sc),hud_font_size(12,sc),Color("#b9cad6"),false,r.size.x-12*sc)
	if game.on_field and telemetry_enabled:
		hud_text("PAS %d/%d • Kilit %d • İsabet %d • Ofs %d"%[e.pass_completed,e.pass_attempts,e.key_passes,e.on_target,e.offsides],r.position+Vector2(r.size.x*0.5,62*sc),hud_font_size(12,sc),Color("#b9cad6"),false,r.size.x-8*sc)

func finish_button()->Rect2:
	var extent:=Vector2(minf(290*top_scale,size.x-2*inset),48*top_scale)
	return Rect2(Vector2(size.x*0.5,size.y-safe_bottom-42*top_scale)-extent*0.5,extent)

func match_analysis_button_rect()->Rect2:
	var extent:=Vector2(minf(290*top_scale,size.x-2*inset),40*top_scale)
	return Rect2(Vector2(size.x*0.5,size.y-safe_bottom-96*top_scale)-extent*0.5,extent)

func open_match_analysis()->bool:
	if not is_instance_valid(game) or not game.has_method("analysis_report_available") or not game.analysis_report_available() or is_instance_valid(match_analysis_overlay): return false
	var report:Dictionary=game.analysis_report()
	if report.is_empty(): return false
	clear_input()
	match_analysis_overlay=MatchAnalysisView.new()
	match_analysis_overlay.configure(report)
	match_analysis_overlay.closed.connect(func():match_analysis_overlay=null)
	match_analysis_overlay.replay_requested.connect(func():
		close_match_analysis()
		game.start_replay()
	)
	add_child(match_analysis_overlay)
	return true

func close_match_analysis()->bool:
	if not is_instance_valid(match_analysis_overlay): return false
	match_analysis_overlay.close()
	clear_input()
	return true

func draw_finish_button()->void:
	var r:=finish_button()
	broadcast_panel(r,true)
	var caption:="ANA MENÜYE DÖN" if "lan_mode" in game and game.lan_mode else "YENİDEN OYNA"
	if game.career_match: caption="KARİYERİME DÖN" if game.result_saved else "KAYDI TEKRAR DENE"
	hud_text(caption,r.get_center(),hud_font_size(18,top_scale),MINT,true,r.size.x-12*top_scale)

func replay_button_rect()->Rect2:
	var extent:=Vector2(minf(170*top_scale,size.x-2*inset),34*top_scale)
	return Rect2(Vector2(size.x*0.5,top_mid().y+118*top_scale)-extent*0.5,extent)

func replay_angle_rect()->Rect2:
	return Rect2(Vector2(inset,safe_top+24*top_scale),Vector2(132,40)*top_scale)

func replay_timeline_rect()->Rect2:
	var sc:=top_scale
	var width:=minf(520.0*sc,maxf(100.0,size.x-2*inset-240.0*sc))
	return Rect2(Vector2((size.x-width)*0.5,size.y-safe_bottom-46.0*sc),Vector2(width,30.0*sc))

func replay_pause_rect()->Rect2:
	var r:=replay_timeline_rect()
	return Rect2(Vector2(r.position.x-112.0*top_scale-8.0*top_scale,r.position.y),Vector2(112,30)*top_scale)

func replay_speed_rect()->Rect2:
	var r:=replay_timeline_rect()
	return Rect2(Vector2(r.end.x+8.0*top_scale,r.position.y),Vector2(94,30)*top_scale)

func replay_seek(pos:Vector2)->void:
	var rect:=replay_timeline_rect()
	game.match_replay.seek_fraction((pos.x-rect.position.x)/maxf(1.0,rect.size.x))
	queue_redraw()

func replay_event_detail()->String:
	var data:Dictionary=game.match_replay.clip_context
	var result:=str(data.get("time",""))
	if data.has("team"):
		var ids:=broadcast_team_ids()
		var side:int=clampi(int(data.team),0,1)
		var fallback:="MAV" if side==0 else "KIR"
		var name:=Identity.short_for(ids[side],fallback)
		if "analysis_team_names" in game: name=game.analysis_team_names[side]
		result+=" • "+name
	if data.has("distance_m") and data.has("speed_kmh"):
		result+=" • %.1f m • %.0f km/sa"%[float(data.distance_m),float(data.speed_kmh)]
	return result

func draw_replay_overlay()->void:
	var sc:=top_scale
	var width:=minf(410*sc,maxf(80,size.x-2*inset-282*sc))
	var r:=Rect2(Vector2((size.x-width)*0.5,safe_top+20*sc),Vector2(width,64*sc))
	broadcast_panel(r,true)
	var actor_name:=str(game.match_replay.clip_context.get("actor_name",""))
	var title:="TEKRAR • "+str(game.match_replay.clip_title)
	if actor_name!="": title+=" • "+actor_name
	hud_text(title,r.position+Vector2(width*0.5,17*sc),hud_font_size(17,sc),MINT,true,r.size.x-12*sc)
	var detail:=replay_event_detail()
	hud_text(detail,r.position+Vector2(width*0.5,43*sc),hud_font_size(13,sc),Color("#cbdde6"),true,r.size.x-12*sc)
	var angle:=replay_angle_rect()
	broadcast_panel(angle,true)
	hud_text("AÇI • "+str(game.match_replay.ANGLE_LABELS[game.match_replay.angle_index]),angle.get_center(),hud_font_size(13,sc),Color.WHITE,true,angle.size.x-8*sc)
	var skip:=Rect2(Vector2(size.x-inset-132*sc,safe_top+24*sc),Vector2(132,40)*sc)
	broadcast_panel(skip,true)
	hud_text("GEÇ  ▸",skip.get_center(),hud_font_size(16,sc),Color.WHITE,true)
	var timeline:=replay_timeline_rect()
	var progress:float=game.match_replay.progress()
	broadcast_panel(timeline)
	var bar:=Rect2(timeline.position+Vector2(10,17)*sc,Vector2(timeline.size.x-20*sc,4*sc))
	draw_rect(bar,Color("#344657"))
	draw_rect(Rect2(bar.position,Vector2(bar.size.x*progress,bar.size.y)),MINT)
	draw_circle(bar.position+Vector2(bar.size.x*progress,bar.size.y*0.5),5.0*sc,Color.WHITE,true,-1,true)
	var duration:float=game.match_replay.playback_duration
	hud_text("%.1f / %.1f sn"%[progress*duration,duration],timeline.position+Vector2(timeline.size.x*0.5,7*sc),hud_font_size(10,sc),Color("#cbdde6"),false)
	var pause:=replay_pause_rect()
	broadcast_panel(pause,game.match_replay.paused)
	hud_text("DEVAM  ▸" if game.match_replay.paused else "DURAKLAT",pause.get_center(),hud_font_size(13,sc),Color.WHITE,true,pause.size.x-8*sc)
	var speed:=replay_speed_rect()
	broadcast_panel(speed,game.match_replay.speed_index!=0)
	hud_text("HIZ %.1f×"%float(game.match_replay.SPEEDS[game.match_replay.speed_index]),speed.get_center(),hud_font_size(13,sc),Color.WHITE,true,speed.size.x-8*sc)

func _draw() -> void:
	if is_instance_valid(game) and game.has_method("replay_running") and game.replay_running():
		draw_replay_overlay()
		return
	draw_critical_tint()
	var match_finished:bool=is_instance_valid(game) and game.finished
	if not match_finished:
		ball_indicator()
		draw_receiver_lock()
		draw_carrier_identity()
		draw_player_charge()
	if match_finished:
		draw_finish_button()
		if game.has_method("analysis_report_available") and game.analysis_report_available():
			var analysis_rect:=match_analysis_button_rect()
			broadcast_panel(analysis_rect,true)
			hud_text("MAÇ ANALİZİ  ▸",analysis_rect.get_center(),hud_font_size(16,top_scale),MINT,true)
	elif piece_active():
		draw_set_piece()
	elif not game or game.on_field:
		draw_analog()
		for key in btns: draw_circle_action(key)
		draw_chase_button()
		draw_skill_button()
		draw_shot_cancel_target()
	var mid:=top_mid()+Vector2(0,banner_offset)*top_scale
	draw_broadcast(mid)
	draw_profile_card()
	draw_runtime_status()
	draw_incoming_toast(mid)
	draw_career_status(mid)
	if is_instance_valid(game) and game.has_method("replay_available") and game.replay_available():
		var replay_rect:=replay_button_rect()
		broadcast_panel(replay_rect,true)
		hud_text("TEKRAR • "+str(game.match_replay.clip_title),replay_rect.get_center(),hud_font_size(13,top_scale),MINT,true,replay_rect.size.x-12*top_scale)
	if telemetry_enabled and not (is_instance_valid(game) and game.finished and device_probe!=null and device_probe.completed):
		draw_telemetry()
	if game and not piece_active() and not match_finished: radar()
	if telemetry_enabled and is_instance_valid(game) and game.finished and device_probe!=null and device_probe.completed:
		draw_device_match_summary()

func device_summary_rect()->Rect2:
	var available:=Vector2(maxf(80,size.x-inset*2-20),maxf(80,size.y-safe_top-safe_bottom-28))
	var card_size:=Vector2(minf(850,available.x),minf(350,available.y))
	return Rect2(Vector2(size.x*0.5,(safe_top+size.y-safe_bottom)*0.5)-card_size*0.5,card_size)

func device_result_lines(report:Dictionary)->PackedStringArray:
	var f:Dictionary=report.frames
	var t:Dictionary=report.touch
	var fps:="%.1f"%float(f.average_fps) if int(f.samples)>0 else "—"
	var slow:="%%%0.1f"%float(report.missed_budget_pct) if int(f.samples)>0 else "—"
	var draw:="—" if int(report.draw_samples)<=0 else "%.0f / %d (%d)"%[float(report.draw_mean),int(report.draw_max),int(report.draw_samples)]
	var text_touch:="— (aksiyon örneği yok)" if int(t.samples)==0 else "%s ms (%d)"%[DeviceProbe.percentile_text(float(t.p95_ms)),int(t.samples)]
	var lines:=PackedStringArray([
		"%d FPS HEDEF • %d-%d • %d dk"%[int(report.target_fps),int(report.score[0]),int(report.score[1]),int(report.duration_s)/60],
		"Ort. FPS %s • p95 %s ms"%[fps,DeviceProbe.percentile_text(float(f.p95_ms))],
		"p99 %s ms • geç kare %s"%[DeviceProbe.percentile_text(float(f.p99_ms)),slow],
		"%d kare • %.1f / %.1f sn"%[int(f.samples),float(f.total_s),float(report.wall_elapsed_s)],
		"Başlangıç %.1f sn • kapsam %%%.1f"%[float(report.start_clock),float(report.coverage_pct)],
		"Dokunma olayı->fizik p95 "+text_touch,
		"Çizim ort./maks. "+draw,
		"Kesinti %d • 3B %d%% • değişim %d"%[int(report.gaps),roundi(float(report.final_scale)*100.0),int(report.quality_switches)] ])
	if int(report.get("script_ticks",{}).get("samples",0))>0:
		lines.append("Betik %.1f • takım %.1f • anim. %.1f ms"%[float(report.script_ticks.mean_ms),float(report.team_ms_tick),float(report.animation_ms_tick)])
		if int(report.get("engine_monitor_samples",0))>0:
			lines.append("Motor işlem/fizik %.1f / %.1f ms"%[float(report.engine_process_ms),float(report.engine_physics_ms)])
		var rates:Dictionary=report.get("effective_rates",{})
		var labels:=PackedStringArray()
		for r in [1,2,3,4]:
			if rates.has(r):
				var wall:float=float(rates[r].wall_s)
				var seconds:float=float(report.get("simulated_seconds",{}).get(r,0.0))
				labels.append("%d×: %.0f FPS/~%.1f×"%[r,float(rates[r].fps),seconds/wall] if wall>=1.0 and seconds>0.0 else "%d×: %.0f FPS"%[r,float(rates[r].fps)])
		lines.append("  •  ".join(labels))
	return lines

func draw_device_match_summary()->void:
	var history:=DeviceProbe.benchmark_history() if DeviceProbe.benchmark_active else DeviceProbe.history()
	if history.is_empty(): history=DeviceProbe.history()
	if history.is_empty(): return
	var rect:=device_summary_rect()
	panel(rect,Color("#071625f5"))
	var scale:=minf(rect.size.x/850.0,rect.size.y/300.0)
	var font_px:=maxi(9,roundi((13 if history.size()==3 else 17)*clampf(scale,0.55,1.0)))
	var line_h:=rect.size.y/14.0
	var mint:=Color("#6df1ca")
	label_at("FPS KARŞILAŞTIRMA • TAM MAÇ" if DeviceProbe.benchmark_active else "CİHAZ TESTİ • MAÇ SONU",rect.position+Vector2(rect.size.x*0.5,line_h*0.8),roundi(font_px*1.28),mint)
	var width:=rect.size.x/float(history.size())
	for i in range(history.size()):
		var x:=rect.position.x+width*(float(i)+0.5)
		var lines:=device_result_lines(history[i])
		if i>0: draw_line(Vector2(rect.position.x+width*i,rect.position.y+line_h*1.6),Vector2(rect.position.x+width*i,rect.position.y+line_h*11.2),Color("#43596c"),1)
		for j in range(lines.size()):
			label_at(lines[j],Vector2(x,rect.position.y+line_h*(2.0+j*0.92)),font_px,mint if j==0 else Color.WHITE)
	var footer:=maxi(9,roundi(font_px*0.82))
	label_at("Geç kare: hedef sürenin %120 üstü • dokunma ölçümü ekran gecikmesi değil.",Vector2(rect.get_center().x,rect.position.y+line_h*12.0),footer,Color("#bfd3d6"))
	label_at("Isı sensörü ölçülmedi: telefon ısısını elle bildir. Ekran görüntüsü al.",Vector2(rect.get_center().x,rect.position.y+line_h*13.0),footer,Color("#e5c78c"))

## Presentation-only response. "Dengeli" retains original immediate 0.94
## press transform; Akıcı smooths it, Sert has firmer immediate visual feedback.
func update_presentation(dt:float)->void:
	var held_actions:=fingers.values()
	for k in btns.keys()+["TOPA KOŞ"]:
		var active:=held_actions.has(action_for(k))
		var target:=ControlPreferences.press_scale(feel_preset) if active else 1.0
		if feel_preset=="Akıcı":
			press_visual[k]=lerpf(float(press_visual.get(k,1.0)),target,1.0-exp(-dt*15.0))
		else:
			press_visual[k]=target
	critical_visual=lerpf(critical_visual,critical_tint_strength(),1.0-exp(-dt*3.0))
	summary_age+=dt
	summary_total_age+=dt
	if is_instance_valid(game) and "shot_summary" in game:
		var data:Variant=game.shot_summary
		if data is Dictionary and data.is_empty() and not last_summary.is_empty():
			last_summary.clear()
			summary_total_age=100.0
			summary_title=""
		if data is Dictionary and not data.is_empty() and data.has("serial"):
			var changed:bool=last_summary.is_empty() or data.get("serial")!=last_summary.get("serial") or data.get("result")!=last_summary.get("result")
			if changed:
				if last_summary.get("serial")!=data.get("serial"): summary_total_age=0.0
				last_summary=data.duplicate(true)
				summary_age=0.0
				summary_title=shot_result_title(str(data.get("result","")))

func match_seconds()->int:
	# Preserve the existing presentation contract for lightweight fixtures
	# and older callers that provide only the original match clock.
	return MatchDuration.valid_seconds(game.match_duration_seconds) if is_instance_valid(game) and "match_duration_seconds" in game else MatchDuration.DEFAULT_SECONDS

func critical_tint_strength()->float:
	if not is_instance_valid(game) or not ("critical_atmosphere" in game):
		return 0.0
	if game.finished or MatchDuration.reference_clock(game.regulation_clock() if game.has_method("regulation_clock") else game.clock,match_seconds())<200.0 or absi(int(game.score[0])-int(game.score[1]))>1:
		return 0.0
	return clampf(float(game.critical_atmosphere),0.0,1.0)

func draw_critical_tint()->void:
	if critical_visual<0.005: return
	# A subtle four-edge gradient; the central playable field stays untouched.
	var strength:=Color(0.30,0.12,0.06,critical_visual*0.15)
	var clear:=Color(0.30,0.12,0.06,0.0)
	var w:=size.x
	var h:=size.y
	var d:=minf(30.0,h*0.05)
	for quad in [
		[Vector2(0,0),Vector2(w,0),Vector2(w,d),Vector2(0,d)],
		[Vector2(w,h),Vector2(0,h),Vector2(0,h-d),Vector2(w,h-d)],
		[Vector2(0,h),Vector2(0,0),Vector2(d,0),Vector2(d,h)],
		[Vector2(w,0),Vector2(w,h),Vector2(w-d,h),Vector2(w-d,0)]
	]:
		draw_polygon(PackedVector2Array(quad),PackedColorArray([strength,strength,clear,clear]))

func shot_result_title(result:String)->String:
	# Turkish uppercase I/i conversion differs between system locales.
	var key:=result.to_lower().replace("ı","i").replace("ş","s").replace("ü","u")
	match key:
		"goal","gol": return "GOL • ŞUT ÖZETİ"
		"save","saved","kurtaris": return "KURTARIŞ • ŞUT ÖZETİ"
		"post","direk": return "DİREK • ŞUT ÖZETİ"
		"miss","off_target","out","aut","disari": return "AUT • ŞUT ÖZETİ"
		"blocked","blok": return "BLOK • ŞUT ÖZETİ"
		"control","top kontrolu": return "TOP KONTROLÜ • ŞUT ÖZETİ"
		"corner": return "KORNER • ŞUT ÖZETİ"
		"throw": return "TAÇ • ŞUT ÖZETİ"
		"interrupted": return "OYUN DURDU • ŞUT ÖZETİ"
	return "SON ŞUT • ÖZET"

func summary_lines(data:Dictionary)->PackedStringArray:
	if data.is_empty(): return PackedStringArray()
	var speed:=maxf(0,float(data.get("speed_kmh",0)))
	var distance:=maxf(0,float(data.get("distance_m",0)))
	var spin:=float(data.get("spin",0))
	var technique:=str(data.get("style","")).strip_edges()
	if technique=="": technique="Normal"
	var curve:="Falso yok" if absf(spin)<0.15 else "Falso %+.1f"%spin
	var quality_text:="xG benzeri tahmin: —"
	if data.has("quality") and (data.quality is float or data.quality is int):
		quality_text="xG benzeri tahmin ≈ %.2f (geometri)"%clampf(float(data.quality),0.0,1.0)
	var team:="Mavi" if int(data.get("team",0))==0 else "Kırmızı"
	return PackedStringArray([
		"%s • %.1f m • %.0f km/sa (%.0f mph)"%[team,distance,speed,speed/1.609344],
		"%s • %s"%[technique.left(18),curve],
		quality_text])

func compact_shot()->String:
	return "%s  •  %.1f m  •  %.0f km/sa"%[summary_title.get_slice(" • ",0),maxf(0,last_summary.get("distance_m",0)),maxf(0,last_summary.get("speed_kmh",0))]

func draw_shot_summary(mid:Vector2)->void:
	if not summary_visible(): return
	var rect:=message_rect(mid)
	broadcast_panel(rect)
	var accent:=MINT if int(last_summary.get("team",0))==0 else Color("#ffaaaa")
	hud_text(compact_shot(),rect.get_center(),hud_font_size(15,top_scale),accent,true,rect.size.x-12*top_scale)

func power_color(power:float,cancelled:bool=false) -> Color:
	if cancelled: return Color("#ff7979")
	if power<0.34: return Color("#00e676")
	if power<0.72: return Color("#f2cf66")
	return Color("#f3a94c")

func technique_color(technique:String,power:float) -> Color:
	match technique:
		"PLASE": return Color("#38bdf8")
		"GÜÇ","POWER","SERT": return Color("#f97316")
		"DIŞ": return Color("#a855f7")
		"YÜKSEK","AŞIRT": return Color("#facc15")
	return power_color(power)

func score_poly(origin:Vector2,points:Array,color:Color)->void:
	var polygon:=PackedVector2Array()
	for point in points: polygon.append(origin+Vector2(point)*top_scale)
	draw_colored_polygon(polygon,color)

func broadcast_team_ids()->Array[String]:
	if is_instance_valid(game) and "lan_mode" in game and game.lan_mode: return game.lan_team_ids
	if not is_instance_valid(game) or not game.career_match:
		return ["",""]
	var own:=str(Career.session.get("country","Türkiye")) if Career.session.get("kind","")=="national" else str(Career.session.get("club",""))
	return [own,str(Career.session.get("opponent",""))]

func draw_team_crest(art:Texture2D,center:Vector2,extent:float)->void:
	if art==null: return
	var intrinsic:=art.get_size()
	var fitted:=intrinsic*(extent/maxf(intrinsic.x,intrinsic.y))
	draw_texture_rect(art,Rect2(center-fitted*0.5,fitted),false)

func draw_broadcast(mid:Vector2) -> void:
	var sc:=top_scale
	var rect:=score_rect(mid)
	var at:=rect.position
	broadcast_panel(rect)
	var ids:=broadcast_team_ids()
	var home:=Identity.short_for(ids[0],"MAV")
	var away:=Identity.short_for(ids[1],"KIR")
	var home_art:=Identity.texture_for(ids[0])
	var away_art:=Identity.texture_for(ids[1])
	var home_color:=Identity.color_for(ids[0],Color("#244eae"))
	var away_color:=Identity.color_for(ids[1],Color("#ac353b"))
	if is_instance_valid(game) and "lan_mode" in game and game.lan_mode:
		home_color=game.lan_team_colors[0]; away_color=game.lan_team_colors[1]
	var elapsed:=0
	var clock_text:=""
	var half_label:="1. YARI"
	var scores:=[0,0]
	if is_instance_valid(game):
		elapsed=clampi(roundi(game.clock*90/match_seconds()*60),0,5400)
		if game.has_method("match_clock_text"): clock_text=game.match_clock_text()
		half_label="MAÇ SONU" if game.finished else ("2. YARI" if game.half else "1. YARI")
		scores=game.score
		if game.career_match and ids[1].is_empty():
			away="RAK"
	# Score plates use actual club colors; ensure two close colors remain legible.
	if Vector3(home_color.r,home_color.g,home_color.b).distance_to(Vector3(away_color.r,away_color.g,away_color.b))<0.23:
		away_color=away_color.lerp(Color("#34445b"),0.68)
	# Trapezoidal team plates, dark score slots and centered time strip.
	score_poly(at,[Vector2(9,1),Vector2(80,1),Vector2(94,54),Vector2(9,54),Vector2(1,47),Vector2(1,8)],home_color.darkened(0.16))
	score_poly(at,[Vector2(80,1),Vector2(131,1),Vector2(146,54),Vector2(94,54)],home_color.darkened(0.55))
	score_poly(at,[Vector2(132,1),Vector2(239,1),Vector2(224,54),Vector2(146,54)],Color("#101c2c"))
	score_poly(at,[Vector2(239,1),Vector2(291,1),Vector2(277,54),Vector2(224,54)],away_color.darkened(0.55))
	score_poly(at,[Vector2(291,1),Vector2(361,1),Vector2(369,8),Vector2(369,47),Vector2(361,54),Vector2(277,54)],away_color.darkened(0.16))
	draw_line(at+Vector2(12,3)*sc,at+Vector2(358,3)*sc,Color(0.87,0.95,1.0,0.24),1.1*sc,true)
	draw_line(at+Vector2(7,4)*sc,at+Vector2(7,51)*sc,home_color.lightened(0.38),5*sc,true)
	draw_line(at+Vector2(363,4)*sc,at+Vector2(363,51)*sc,away_color.lightened(0.38),5*sc,true)
	if home_art!=null: draw_team_crest(home_art,at+Vector2(27,27)*sc,29*sc)
	if away_art!=null: draw_team_crest(away_art,at+Vector2(340,27)*sc,29*sc)
	hud_text(home,at+Vector2(57 if home_art!=null else 45,27)*sc,hud_font_size(17 if home_art!=null else 21,sc),Color.WHITE,true,(38 if home_art!=null else 72)*sc)
	hud_text(away,at+Vector2(306 if away_art!=null else 324,27)*sc,hud_font_size(17 if away_art!=null else 21,sc),Color.WHITE,true,(38 if away_art!=null else 72)*sc)
	var score_color:=Color("#ffe6a1") if score_flash>0 else Color.WHITE
	hud_text(str(scores[0]),at+Vector2(109,28)*sc,hud_font_size(34,sc),score_color,true)
	hud_text(str(scores[1]),at+Vector2(260,28)*sc,hud_font_size(34,sc),score_color,true)
	if clock_text.is_empty(): clock_text="%02d:%02d"%[elapsed/60,elapsed%60]
	hud_text(clock_text,at+Vector2(185,19)*sc,hud_font_size(18 if clock_text.length()>5 else 23,sc),Color.WHITE,true)
	hud_text(half_label,at+Vector2(185,41)*sc,hud_font_size(13,sc),Color("#d4e3ec"),true)
	if is_instance_valid(game):
		for team in [0,1]:
			var booked:int=game.discipline_yellow_totals[team]
			var sent_off:int=game.discipline_red_totals[team]
			if booked+sent_off==0: continue
			var cards_at:=at+Vector2(4.0 if team==0 else 275.0,58)*sc
			var cards_box:=Rect2(cards_at,Vector2(91,23)*sc)
			broadcast_panel(cards_box)
			draw_rect(Rect2(cards_at+Vector2(7,5)*sc,Vector2(8,13)*sc),Color("#f5ce62"))
			hud_text(str(booked),cards_at+Vector2(27,11.5)*sc,hud_font_size(13,sc),Color.WHITE,true)
			draw_rect(Rect2(cards_at+Vector2(46,5)*sc,Vector2(8,13)*sc),Color("#f15a62"))
			hud_text(str(sent_off),cards_at+Vector2(68,11.5)*sc,hud_font_size(13,sc),Color.WHITE,true)
	var poss_rect:=Rect2(at+Vector2(99,55)*sc,Vector2(172,29)*sc)
	broadcast_panel(poss_rect)
	var shares:=possession_share()
	var left_text:=home+" —"
	var right_text:="— "+away
	var blue_percent:=0
	if shares.x>=0:
		blue_percent=roundi(shares.x*100.0)
		left_text="%s %%%d"%[home,blue_percent]
		right_text="%%%d %s%s"%[100-blue_percent,away,"*" if hud_possession_start>0.1 else ""]
	var center:=poss_rect.get_center()
	hud_text(left_text,center-Vector2(43,2)*sc,hud_font_size(14,sc),Color("#8ab9f6"),true,80*sc)
	hud_text(right_text,center+Vector2(43,-2)*sc,hud_font_size(14,sc),Color("#f28b8b"),true,80*sc)
	var bar:=Rect2(poss_rect.position+Vector2(9,23)*sc,Vector2(154,3)*sc)
	draw_rect(bar,Color("#364659"))
	if shares.x>=0:
		draw_rect(Rect2(bar.position,Vector2(bar.size.x*shares.x,bar.size.y)),Color("#5096f5"))
		draw_rect(Rect2(bar.position+Vector2(bar.size.x*shares.x,0),Vector2(bar.size.x*shares.y,bar.size.y)),Color("#e25a62"))

func draw_glass(rect:Rect2,active:bool,strong:bool=false) -> void:
	var key:="%s:%s"%[active,strong]
	if not action_boxes.has(key):
		var outer:=StyleBoxFlat.new()
		outer.bg_color=Color("#126d65ed") if active else Color("#0b202de8")
		outer.border_color=Color("#7bf5df") if strong or active else Color("#9db9cb")
		outer.set_border_width_all(2)
		outer.set_corner_radius_all(23)
		outer.shadow_color=Color(0,0,0,0.38)
		outer.shadow_size=3
		outer.shadow_offset=Vector2(0,3)
		var inner:=StyleBoxFlat.new()
		inner.bg_color=Color(0,0,0,0)
		inner.border_color=Color(1,1,1,0.22)
		inner.set_border_width_all(1)
		inner.set_corner_radius_all(18)
		action_boxes[key]=[outer,inner]
	draw_style_box(action_boxes[key][0],rect)
	draw_style_box(action_boxes[key][1],rect.grow(-5))

func power_strip(rect:Rect2,power:float,tint:Color) -> void:
	draw_rect(rect,Color("#07141f"))
	draw_rect(Rect2(rect.position,Vector2(rect.size.x*clampf(power,0.0,1.0),rect.size.y)),tint)

func action_mark(action:String,c:Vector2,tint:Color,scale_factor:float=1.0) -> void:
	var texture:Texture2D=ICONS.get(action,ICONS["ŞUT"])
	var icon_size:=Vector2.ONE*40.0*scale_factor
	draw_texture_rect(texture,Rect2(c-icon_size/2.0,icon_size),false,tint)

func piece_active() -> bool:
	return hud_state()==HUDState.SET_PIECE

func piece_user_can_move()->bool:
	return is_instance_valid(game) and game.has_method("can_restart_user_move") and game.can_restart_user_move()

func piece_movement_center()->Vector2:
	return Vector2(inset+82,maxf(safe_top+154,size.y-safe_bottom-300.0))

func piece_contact_center() -> Vector2:
	return Vector2(inset+112,size.y-safe_bottom-124)

func action_hit_radius()->float:
	return 58.0*button_scale

func piece_fire_rect() -> Rect2:
	var center:=Vector2(size.x-inset-72,size.y-safe_bottom-101)
	var extent:=Vector2(124,110)*button_scale
	return Rect2(center-extent*0.5,extent)

func piece_style_rect(index:int) -> Rect2:
	var width:=minf(112.0,(size.x-inset*2-330.0)/4.0-8.0)
	var mid:=size.x*0.5
	return Rect2(mid-(width+8)*2+index*(width+8)+4,size.y-safe_bottom-100,width,54)

func piece_press(id:int,pos:Vector2) -> void:
	if piece_user_can_move() and stick_id==-1 and pos.distance_to(piece_movement_center())<=62.0:
		stick_id=id
		stick_origin=pos
		axis=Vector2.ZERO
		return
	for i in range(SET_PIECE_STYLES.size()):
		if piece_style_rect(i).has_point(pos):
			set_piece_style=SET_PIECE_STYLES[i]
			game.set_piece_style(set_piece_style)
			return
	if pos.distance_to(piece_contact_center())<=66.0 and piece_contact_id==-1:
		piece_contact_id=id
		piece_update_contact(pos)
		return
	if piece_fire_rect().has_point(pos):
		if piece_fire_id==-1:
			piece_fire_id=id
			set_piece_power=0.2
			game.set_piece_power(set_piece_power)
		return
	if piece_aim_id==-1 and Rect2(Vector2(inset,114+safe_top),size-Vector2(inset*2,232+safe_top+safe_bottom)).has_point(pos):
		piece_aim_id=id
		game.set_piece_aim(Vector2.ZERO)

func piece_update_contact(pos:Vector2) -> void:
	set_piece_contact=((pos-piece_contact_center())/60.0).limit_length()
	game.set_piece_contact(set_piece_contact)

func piece_drag(id:int,pos:Vector2,relative:Vector2) -> void:
	if id==stick_id and piece_user_can_move():
		axis=((pos-stick_origin)/54.0).limit_length()
	elif id==piece_contact_id:
		piece_update_contact(pos)
	elif id==piece_aim_id:
		game.set_piece_aim(relative)

func piece_release(id:int) -> bool:
	if id==piece_fire_id:
		piece_fire_id=-1
		if piece_active():
			game.set_piece_power(set_piece_power)
			game.set_piece_fire()
		return true
	if id==piece_contact_id:
		piece_contact_id=-1
		return true
	if id==piece_aim_id:
		piece_aim_id=-1
		return true
	return false

func draw_set_piece() -> void:
	var mint:=Color("#6df1ca")
	if piece_user_can_move():
		var center:=piece_movement_center()
		var r:=52.0
		primitive_sprite(center,r*1.04,HudPrimitives.ANALOG)
		primitive_sprite(center+axis*r*0.43,r*0.45,HudPrimitives.KNOB)
		label_at("KOŞU",center+Vector2(0,66),13,mint)

	var contact:=piece_contact_center()
	panel(Rect2(contact-Vector2(94,102),Vector2(188,194)),Color("#081727df"))
	label_at("TEMAS NOKTASI",contact+Vector2(0,-81),14,mint)
	draw_circle(contact,60,Color("#cad7dc"))
	draw_arc(contact,60,0,TAU,64,Color("#eff9ff"),2,true)
	draw_arc(contact,43,0,TAU,40,Color("#82939f"),1,true)
	draw_line(contact-Vector2(60,0),contact+Vector2(60,0),Color("#71848f"),1,true)
	draw_line(contact-Vector2(0,60),contact+Vector2(0,60),Color("#71848f"),1,true)
	var dot:=contact+set_piece_contact*60.0
	draw_circle(dot,9,Color("#153242"))
	draw_circle(dot,5,mint)
	label_at("Sürükle: falso / yükseklik",contact+Vector2(0,78),13,Color.WHITE)
	for i in range(SET_PIECE_STYLES.size()):
		var rect:=piece_style_rect(i)
		var selected:=set_piece_style==SET_PIECE_STYLES[i]
		draw_glass(rect,selected,selected)
		label_at(SET_PIECE_STYLES[i],rect.get_center(),16,mint if selected else Color.WHITE)
	var fire:=piece_fire_rect()
	if piece_fire_id!=-1:
		fire=Rect2(fire.get_center()-fire.size*0.47,fire.size*0.94)
	draw_glass(fire,piece_fire_id!=-1,true)
	action_mark("ŞUT",fire.get_center()-Vector2(0,18)*button_scale,mint,button_scale)
	label_at("VUR",fire.get_center()+Vector2(0,16)*button_scale,roundi(20*button_scale))
	power_strip(Rect2(fire.position+Vector2(15,fire.size.y-16),Vector2(fire.size.x-30,6)),set_piece_power,power_color(set_piece_power))
	label_at("GÜÇ %d%%"%roundi(set_piece_power*100),fire.get_center()-Vector2(0,68),16,mint)
	var zone:=""
	if is_instance_valid(game) and "set_piece_runs" in game and is_instance_valid(game.set_piece_runs):
		zone=game.set_piece_runs.selected_name()
	label_at("DURAN TOP • "+("HEDEF "+zone if zone!="" else "Nişan almak için sahayı sürükle"),Vector2(size.x*0.5,size.y-safe_bottom-126),16,mint)

func _exit_tree()->void:
	if adaptive_graphics!=null and is_instance_valid(get_viewport()):
		adaptive_graphics.restore(get_viewport())
