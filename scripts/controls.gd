extends Control
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const ControlPreferences=preload("res://scripts/control_preferences.gd")
const MatchDuration=preload("res://scripts/match_duration.gd")
const DeviceProbe=preload("res://scripts/device_match_probe.gd")
const ICONS={
	"ŞUT":preload("res://assets/hud/shot.svg"),
	"PAS":preload("res://assets/hud/pass.svg"),
	"ARA PAS":preload("res://assets/hud/through.svg"),
	"DEPAR":preload("res://assets/hud/sprint.svg"),
	"LOB":preload("res://assets/hud/lob.svg"),
	"ORTA":preload("res://assets/hud/cross.svg"),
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
var piece_active_last:=false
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


var action_boxes:Dictionary={}


var axis := Vector2.ZERO
var sprint := false
var actions: Array[String] = []
var fingers: Dictionary = {}
var stick_id := -1
var stick_origin := Vector2.ZERO
var btns := {"LOB":Vector2(0.7,0.6),"PAS":Vector2(0.79,0.79),"ŞUT":Vector2(0.92,0.69),"DEPAR":Vector2(0.92,0.91),"ARA PAS":Vector2(0.79,0.55)}
var hud := ""
var status := ""
var stamina := 1.0
var shot_hold := 0.0
var shot_power := 0.5
var style:=""
var gesture_origin:=Vector2.ZERO
var cross_id:=-1
var cross_hold:=0.0
var cross_power:=0.5
var touch_deadzone:=0.10
var swipe_cancel_radius:=155.0
var gesture_cancelled:=false
var toast_text:=""
var toast_age:=0.0
var last_status:=""
var score_flash:=0.0
var last_score:=""
var banner_offset:=-28.0
var toast_offset:=-12.0
var toast_tween:Tween

func swipe(offset:Vector2,crossing:bool) -> String:
	if offset.length()<34: return ""
	if not crossing and offset.y< -45 and absf(offset.x)>45: return "AŞIRT"
	if absf(offset.x)>absf(offset.y): return "" if crossing else "DIŞ"
	if crossing: return "SERT" if offset.y>0 else "YÜKSEK"
	return "PLASE" if offset.y>0 else "GÜÇ"

var shot_finger := -1
var possession := ""
# Buttons keep their touch positions while their labels/actions follow team possession.
func defensive() -> bool:
	return is_instance_valid(game) and game.defense_active()

func action_for(button: String) -> String:
	if not defensive():
		if button=="ARA PAS" and game and game.carrier==game.user and absf(game.user.position.x)>17 and game.user.position.z< -22: return "ORTA"
		return button
	match button:
		"PAS": return "BASKI"
		"ARA PAS": return "KAY"
		"ŞUT": return "KURTAR" if game.user.is_keeper else "MÜDAHALE"
	return button

func pressing() -> bool:
	if sync_input_mode(): return false
	return defensive() and (fingers.values().has("BASKI") or Input.is_physical_key_pressed(KEY_V))


func _ready() -> void:
	button_scale=ControlPreferences.button_scale()
	feel_preset=ControlPreferences.get_preset()
	camera_response_rate=ControlPreferences.camera_response(feel_preset)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	resized.connect(layout)
	layout()
	var banner:=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	banner.tween_property(self,"banner_offset",0.0,0.32)
	if DeviceProbe.session_opt_in:
		telemetry_enabled=true
		begin_device_match()

# Mode is synchronized before input dispatch, rather than one frame later.
# A finger held across a mode transition remains quarantined until RELEASE.
func sync_input_mode() -> bool:
	var is_piece:=piece_active()
	if is_piece!=piece_active_last:
		clear_input()
		piece_active_last=is_piece
		if is_piece:
			set_piece_style="PLASE"
			set_piece_contact=Vector2.ZERO
			set_piece_power=0.2
	return is_piece

func _process(dt: float) -> void:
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
		device_process_frame()
	if shot_finger != -1:
		shot_hold = minf(1.0,shot_hold+dt/0.8)
	if cross_id!=-1:
		cross_hold=minf(1.0,cross_hold+dt/0.8)
	if status!=last_status:
		last_status=status
		if status!="" and not status.begins_with("Test maçı"):
			toast_text=status
			toast_age=0.0
			if toast_tween and toast_tween.is_valid(): toast_tween.kill()
			toast_offset=-12.0
			toast_tween=create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			toast_tween.tween_property(self,"toast_offset",0.0,0.23)
	toast_age+=dt
	if is_instance_valid(game):
		var score_state:="%d:%d"%[game.score[0],game.score[1]]
		if last_score!="" and score_state!=last_score:
			score_flash=0.7
		last_score=score_state
	score_flash=maxf(0,score_flash-dt)
	redraw_time+=dt
	if redraw_time>=0.033 or shot_finger!=-1 or stick_id!=-1 or cross_id!=-1:
		redraw_time=0
		queue_redraw()

func _input(event: InputEvent) -> void:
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
		if event.index==shot_finger or event.index==cross_id:
			var displacement:Vector2=event.position-gesture_origin
			gesture_cancelled=displacement.length()>swipe_cancel_radius
			var new_style:="İPTAL" if gesture_cancelled else swipe(displacement,event.index==cross_id)
			if style!=new_style and new_style!="" and OS.get_name()=="Android": Input.vibrate_handheld(22)
			style=new_style
		if event.index == stick_id:
			axis = ((event.position-stick_origin)/72.0).limit_length()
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
				actions.append("ŞUT")
			KEY_L:
				if not defensive(): actions.append("LOB")
			KEY_C: mode=(mode+1)%3
			KEY_F3: toggle_telemetry()
			KEY_E: actions.append("MÜDAHALE" if defensive() else "PAS")
			KEY_Q: actions.append("KAY" if defensive() else "ARA PAS")
			KEY_F: actions.append("MÜDAHALE")
			KEY_X: actions.append("KAY")
			KEY_R: actions.append("RESET")

func touch(id: int, pos: Vector2, pressed: bool, input_event_us:int=0) -> void:
	var is_piece:=sync_input_mode()
	if pressed:
		if blocked_touch_ids.has(id) or down_touch_ids.has(id):
			return
		down_touch_ids[id]=true
	else:
		down_touch_ids.erase(id)
		if blocked_touch_ids.erase(id):
			return
	if not pressed:
		if piece_release(id): return
		if id==cross_id:
			cross_id=-1
			if not gesture_cancelled:
				cross_power=maxf(0.20,cross_hold)
				append_touch_action("ORTA",input_event_us)
			gesture_cancelled=false
		if id == shot_finger:
			shot_power = maxf(0.20,shot_hold)
			shot_finger = -1
			if not gesture_cancelled:
				append_touch_action("ŞUT",input_event_us)
			gesture_cancelled=false
		if id == stick_id:
			stick_id = -1
			axis = Vector2.ZERO
		fingers.erase(id)
		sprint = fingers.values().has("DEPAR")
		return
	if telemetry_button().has_point(pos):
		toggle_telemetry()
		return
	if career_button().has_point(pos):
		if game:
			game.suspend_match()
		else:
			get_tree().call_deferred("change_scene_to_file","res://creator.tscn")
		return
	if camera_button().has_point(pos):
		mode=(mode+1)%3
		return
	if is_piece:
		piece_press(id,pos)
		return
	if game and game.career_match and not game.on_field:
		return
	if pos.x>=inset and pos.x < size.x*0.45 and pos.y > size.y*0.35 and pos.y<=size.y-safe_bottom and stick_id == -1:
		stick_id = id
		stick_origin = pos
		axis = Vector2.ZERO
		return
	# Choose the nearest action center, not dictionary order if hit zones overlap.
	var nearest:=""
	var closest:=action_hit_radius()
	for name in btns:
		if name=="LOB" and (defensive() or (game and game.carrier!=game.user)): continue
		var distance:=pos.distance_to(btns[name]*size)
		if distance<closest:
			closest=distance
			nearest=name
	if nearest=="":
		return
	var action:=action_for(nearest)
	fingers[id]=action
	if action=="DEPAR":
		sprint=true
	elif action in ["ORTA","ŞUT"]:
		if cross_id==-1 and shot_finger==-1:
			gesture_origin=pos
			style=""
			gesture_cancelled=false
			if action=="ORTA":
				cross_id=id
				cross_hold=0.0
			else:
				shot_finger=id
				shot_hold=0.0
	elif action!="BASKI":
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
	if id==shot_finger:
		shot_finger=-1
	if id==cross_id:
		cross_id=-1
	if id==stick_id:
		stick_id=-1
		axis=Vector2.ZERO
	fingers.erase(id)
	sprint=fingers.values().has("DEPAR")
	if shot_finger==-1 and cross_id==-1:
		gesture_cancelled=false
		style=""

func movement() -> Vector2:
	if sync_input_mode(): return Vector2.ZERO
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var v:=(axis+keys).limit_length()
	return v.normalized()*maxf(0,(v.length()-touch_deadzone)/maxf(0.01,1.0-touch_deadzone))

var mode := 0
var modes := ["Takip","Yayın","Omuz"]
var game: Node3D
var redraw_time := 0.0
var inset := 30.0
var safe_top := 0.0
var safe_bottom := 0.0
var telemetry_enabled := false
# Optional measurement, allocated only after explicit opt-in. Completed
# results live in DeviceProbe RAM across two matches, never in career saves.
var device_probe:DeviceProbe
var device_focus_lost:=false
var device_paused:=false
const FRAME_WINDOW := 180
var frame_ms := PackedFloat32Array()
var frame_cursor := 0
var telemetry_elapsed := 0.0
var telemetry_last_tick := 0
var telemetry_p95 := 0.0
var panel_styles: Dictionary = {}

func camera_button() -> Rect2:
	return Rect2(size.x-inset-144,16+safe_top,144,50)

func career_button() -> Rect2:
	return Rect2(size.x-inset-144,73+safe_top,144,38)

func telemetry_button() -> Rect2:
	return Rect2(size.x-inset-144,118+safe_top,144,38)

func toggle_telemetry() -> void:
	telemetry_enabled = not telemetry_enabled
	DeviceProbe.session_opt_in=telemetry_enabled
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
	device_probe=DeviceProbe.new(game.clock,match_seconds())
	reset_telemetry_window()

func device_match_finished()->void:
	if not telemetry_enabled or device_probe==null or device_probe.completed: return
	if not is_instance_valid(game): return
	device_probe.finalize(game.clock,game.score)
	telemetry_last_tick=0
	queue_redraw()

func device_measurement_gap()->void:
	telemetry_last_tick=0
	if device_probe!=null: device_probe.note_gap()

func device_process_frame()->void:
	if not is_instance_valid(game) or device_focus_lost or device_paused: return
	if game.finished:
		device_match_finished()
		return
	if device_probe==null or device_probe.completed or game.clock+0.20<device_probe.last_clock:
		begin_device_match()
	if device_probe==null: return
	var now:=Time.get_ticks_usec()
	if telemetry_last_tick>0:
		var interval:int=now-telemetry_last_tick
		if interval>0:
			record_frame(interval/1000000.0)
			device_probe.frame_us(interval)
	telemetry_last_tick=now
	device_probe.last_clock=game.clock
	if now>=device_probe.next_draw_us:
		var draw_count:int=0
		if DisplayServer.get_name()!="headless":
			draw_count=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		device_probe.draw_counter(now,draw_count)

func append_touch_action(action:String,input_event_us:int)->void:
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
			if is_instance_valid(p) and p!=game.user and game.is_physics_processing():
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
	var rect := Rect2(size.x-inset-280,164+safe_top,280,109 if device_probe!=null else 84)
	panel(rect,Color("081727ef"))
	var lines := telemetry_lines()
	for j in range(lines.size()):
		label_at(lines[j],rect.position+Vector2(rect.size.x*0.5,16+j*25),16,Color("#c9f7f3"))
	if device_probe!=null:
		var message:="Maç ölçümü • %d kare"%device_probe.frames.samples
		if device_probe.completed: message="Maç ölçümü tamamlandı"
		label_at(message,rect.position+Vector2(rect.size.x*0.5,90),14,Color("#6df1ca"))

func layout() -> void:
	if OS.get_name()=="Android":
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if screen.x>0 and screen.y>0 and safe.size.x>0 and safe.size.y>0:
			inset=maxf(30,maxi(safe.position.x,screen.x-safe.end.x)*size.x/screen.x+12)
			safe_top=maxf(0,safe.position.y)*size.y/screen.y
			safe_bottom=maxf(0,screen.y-safe.end.y)*size.y/screen.y
	if size.x<=0 or size.y<=0:
		return
	var anchor:=Vector2(size.x-inset-62,size.y-safe_bottom-78)
	for k in btns:
		var offsets={"LOB":Vector2(-290,-84),"PAS":Vector2(-171,-22),"ARA PAS":Vector2(-178,-139),"ŞUT":Vector2(-52,-133),"DEPAR":Vector2.ZERO}
		btns[k]=(anchor+Vector2(offsets[k]))/size

func clear_input() -> void:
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
	sprint=false
	shot_hold=0
	cross_hold=0.0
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
	elif what==NOTIFICATION_PAUSED:
		if not device_paused and not device_focus_lost and telemetry_enabled: device_measurement_gap()
		device_paused=true
	elif what==NOTIFICATION_UNPAUSED:
		device_paused=false
		telemetry_last_tick=0

func panel(rect:Rect2,c:Color) -> void:
	if not panel_styles.has(c):
		var box_style:=StyleBoxFlat.new()
		box_style.bg_color=c
		box_style.set_corner_radius_all(12)
		panel_styles[c]=box_style
	draw_style_box(panel_styles[c],rect)

func label_at(t:String,center:Vector2,px:int,c:=Color.WHITE) -> void:
	var font:=ThemeDB.fallback_font
	draw_string(font,center+Vector2(-font.get_string_size(t,0,-1,px).x/2,px*0.35),t,0,-1,px,c)

func radar_point(pos:Vector3) -> Vector2:
	var uv:=Vector2(pos.x/68,pos.z/105)
	if mode==1:
		uv=Vector2(-uv.y,uv.x)
	return Vector2(size.x/2,size.y-safe_bottom-74)+uv.clamp(Vector2(-0.5,-0.5),Vector2(0.5,0.5))*Vector2(178,108)

func radar() -> void:
	var mid:=Vector2(size.x/2,size.y-safe_bottom-74)
	var ink:=Color(1,1,1,0.42)
	panel(Rect2(mid-Vector2(98,62),Vector2(196,124)),Color("081e2ac2"))
	draw_rect(Rect2(mid-Vector2(89,54),Vector2(178,108)),ink,false,1)
	var halfline:=Vector2(0,54) if mode==1 else Vector2(89,0)
	draw_line(mid-halfline,mid+halfline,ink,1)
	draw_arc(mid,13,0,TAU,24,ink,1)
	for p in game.players:
		var point:=radar_point(p.position)
		if p==game.user:
			draw_arc(point,6,0,TAU,16,Color.WHITE,1.5)
		draw_circle(point,3.3,Color("#54deff") if p.team==0 else Color("#ff7474"))
	draw_circle(radar_point(game.ball.position),3.1,Color("#ffe169"))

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

func _draw() -> void:
	draw_critical_tint()
	ball_indicator()
	var mint:=Color("#6df1ca")
	var navy:=Color("081727df")
	if piece_active():
		draw_set_piece()
	elif not game or not game.career_match or game.on_field:
		var origin:=stick_origin if stick_id!=-1 else Vector2(inset+122,size.y-safe_bottom-126)
		draw_circle(origin,78,Color("06182765"))
		draw_arc(origin,78,0,TAU,52,Color("ffffff85"),2,true)
		draw_circle(origin+axis*49,30,Color("e1fffaca"))
		for k in btns:
			if k=="LOB" and (defensive() or (game and game.carrier!=game.user)): continue
			var center:Vector2=btns[k]*size
			var context_action := action_for(k)
			var active:=fingers.values().has(context_action)
			var strong:bool=k=="ŞUT"
			var press_factor:=float(press_visual.get(k,1.0)) if feel_preset=="Akıcı" else (ControlPreferences.press_scale(feel_preset) if active else 1.0)
			var scale_factor:=button_scale*press_factor
			var button_size:=Vector2(104,96)*scale_factor if strong else Vector2(94,90)*scale_factor
			draw_glass(Rect2(center-button_size*0.5,button_size),active,strong)
			if (strong and shot_finger!=-1) or (k=="ARA PAS" and cross_id!=-1):
				var cross:bool=k=="ARA PAS"
				var power:=cross_hold if cross else shot_hold
				var caption_power:=style if style!="" else ("ORTA" if cross else ("HAVADAN" if shot_hold>=0.4 else "YERDEN"))
				var color:=power_color(power,gesture_cancelled) if gesture_cancelled or style=="" else technique_color(style,power)
				label_at("%s • %d%%"%[caption_power,roundi(power*100)],center+Vector2(0,-68*button_scale),16,color)
				power_strip(Rect2(center+Vector2(-44,-52)*button_scale,Vector2(88,5)*button_scale),power,color)
				if style=="PLASE" or style=="DIŞ":
					var curl_color:=technique_color(style,power)
					power_strip(Rect2(center+Vector2(-44,48)*button_scale,Vector2(88,4)*button_scale),power,curl_color)
			var caption:String="İSTE" if k=="PAS" and possession=="Takımında" else context_action
			if k=="ARA PAS" and possession=="Takımında": caption="KOŞU İSTE"
			if strong and is_instance_valid(game) and game.has_method("can_request_header") and game.can_request_header(game.user):
				caption="KAFA"
			if active and style!="" and context_action in ["ŞUT","ORTA"] and caption!="KAFA": caption=style
			label_at(caption,center+Vector2(0,23)*scale_factor,roundi((15 if caption.length()>8 else 17)*scale_factor))
			var icon_name:=caption if ICONS.has(caption) else context_action
			action_mark(icon_name,center-Vector2(0,10)*scale_factor,Color.WHITE if active else mint,scale_factor)
	var mid:=Vector2(size.x/2,40+safe_top)
	draw_broadcast(mid+Vector2(0,banner_offset))
	panel(camera_button(),navy)
	label_at(modes[mode]+"   ⇄",camera_button().get_center(),18,mint)
	panel(career_button(),navy)
	label_at("Kariyerim" if game and game.career_match else ("Ana Menü" if game and game.experimental_first_touch else "Futbolcum"),career_button().get_center(),16)
	panel(telemetry_button(),navy)
	label_at("Performans ✓" if telemetry_enabled else "Performans",telemetry_button().get_center(),15,mint)
	if telemetry_enabled and not (is_instance_valid(game) and game.finished and device_probe!=null and device_probe.completed):
		draw_telemetry()
	panel(Rect2(inset,16+safe_top,189,60),navy)
	label_at(str(game.user.jersey_number if game else 9)+"   •   "+possession,Vector2(inset+94,37+safe_top),17)
	draw_rect(Rect2(inset+14,58+safe_top,161,6),Color("#3d5160"))
	draw_rect(Rect2(inset+14,58+safe_top,161*stamina,6),mint if stamina>0.25 else Color.ORANGE)
	if game and not game.user.identity.is_empty():
		var identity:Dictionary=game.user.identity
		panel(Rect2(inset,82+safe_top,189,32),navy)
		label_at(str(identity.last).left(13)+" • "+str(identity.role),Vector2(inset+94,98+safe_top),16)
	if game and game.career_match:
		var minutes:=roundi(float(game.career_stats.seconds)*90/240)
		var grade:=0.0
		if game.on_field:
			grade=Career.rating(game.career_stats,game.user.identity.get("role","ST"),signi(game.score[0]-game.score[1]))
		var summary:="%d dk • %.1f puan" % [minutes,grade]
		if Career.session.get("kind","")=="trial":
			summary+=" • Baraj %.2f" % float(Career.club(Career.session.club).get("threshold",6.25))
		if game.on_field:
			var e:Dictionary=game.career_stats
			panel(Rect2(inset,120+safe_top,189,58),navy)
			label_at("Pas %d/%d • Kilit %d" % [e.pass_completed,e.pass_attempts,e.key_passes],Vector2(inset+94,137+safe_top),14)
			label_at("İsabet %d • Kayıp %d • Ofs %d" % [e.on_target,e.losses,e.offsides],Vector2(inset+94,160+safe_top),13)
		label_at(summary if game.on_field else "YEDEK • Oyuna giriş %d. dk" % roundi(game.sub_at*90/match_seconds()),mid+Vector2(0,31),14,mint)
	if toast_text!="" and (toast_age<3.2 or (is_instance_valid(game) and game.finished)):
		var at:=mid+Vector2(0,59+toast_offset)
		panel(Rect2(at-Vector2(186,19),Vector2(372,38)),navy)
		draw_rect(Rect2(at-Vector2(186,19),Vector2(4,38)),mint)
		label_at(toast_text.left(44),at,17)
	if game and not piece_active():
		radar()
	if not piece_active():
		draw_shot_summary(mid)
	if telemetry_enabled and is_instance_valid(game) and game.finished and device_probe!=null and device_probe.completed:
		draw_device_match_summary()

func device_summary_rect()->Rect2:
	var available:=Vector2(maxf(80,size.x-inset*2-20),maxf(80,size.y-safe_top-safe_bottom-28))
	var card_size:=Vector2(minf(850,available.x),minf(300,available.y))
	return Rect2(Vector2(size.x*0.5,(safe_top+size.y-safe_bottom)*0.5)-card_size*0.5,card_size)

func device_result_lines(report:Dictionary)->PackedStringArray:
	var f:Dictionary=report.frames
	var t:Dictionary=report.touch
	var fps:="%.1f"%float(f.average_fps) if int(f.samples)>0 else "—"
	var slow:="%%%0.1f"%float(f.slow_pct) if int(f.samples)>0 else "—"
	var draw:="—" if int(report.draw_samples)<=0 else "%.0f / %d (%d)"%[float(report.draw_mean),int(report.draw_max),int(report.draw_samples)]
	var text_touch:="— (aksiyon örneği yok)" if int(t.samples)==0 else "%s ms (%d)"%[DeviceProbe.percentile_text(float(t.p95_ms)),int(t.samples)]
	return PackedStringArray([
		"%d. MAÇ • %d-%d • %d dk"%[int(report.id),int(report.score[0]),int(report.score[1]),int(report.duration_s)/60],
		"Ort. FPS %s • p95 %s ms"%[fps,DeviceProbe.percentile_text(float(f.p95_ms))],
		"p99 %s ms • >20 ms %s"%[DeviceProbe.percentile_text(float(f.p99_ms)),slow],
		"%d kare • %.1f sn ölçüm"%[int(f.samples),float(f.total_s)],
		"Başlangıç %.1f sn • kapsam %%%.1f"%[float(report.start_clock),float(report.coverage_pct)],
		"Dokunma olayı->fizik p95 "+text_touch,
		"Çizim ort./maks. "+draw,
		"Kesinti %d • ölçülmeyen aksiyon %d"%[int(report.gaps),int(report.dropped_touch_actions)] ])

func draw_device_match_summary()->void:
	var history:=DeviceProbe.history()
	if history.is_empty(): return
	var rect:=device_summary_rect()
	panel(rect,Color("#071625f5"))
	var scale:=minf(rect.size.x/850.0,rect.size.y/300.0)
	var font_px:=maxi(9,roundi(17*clampf(scale,0.55,1.0)))
	var line_h:=rect.size.y/12.0
	var mint:=Color("#6df1ca")
	label_at("CİHAZ TESTİ • MAÇ SONU",rect.position+Vector2(rect.size.x*0.5,line_h*0.8),roundi(font_px*1.28),mint)
	var width:=rect.size.x/float(history.size())
	for i in range(history.size()):
		var x:=rect.position.x+width*(float(i)+0.5)
		var lines:=device_result_lines(history[i])
		if i>0: draw_line(Vector2(rect.position.x+width*i,rect.position.y+line_h*1.6),Vector2(rect.position.x+width*i,rect.position.y+line_h*9.2),Color("#43596c"),1)
		for j in range(lines.size()):
			label_at(lines[j],Vector2(x,rect.position.y+line_h*(2.0+j*0.92)),font_px,mint if j==0 else Color.WHITE)
	var footer:=maxi(9,roundi(font_px*0.82))
	label_at("Uygulama kare döngüsü / aksiyon olayı -> fizik okuması; ekran gecikmesi değil.",Vector2(rect.get_center().x,rect.position.y+line_h*10.0),footer,Color("#bfd3d6"))
	label_at("Isı sensörü ölçülmedi: telefon ısısını elle bildir. Ekran görüntüsü al.",Vector2(rect.get_center().x,rect.position.y+line_h*11.0),footer,Color("#e5c78c"))

## Presentation-only response. "Dengeli" retains original immediate 0.94
## press transform; Akıcı smooths it, Sert has firmer immediate visual feedback.
func update_presentation(dt:float)->void:
	for k in btns:
		var active:=fingers.values().has(action_for(k))
		var target:=ControlPreferences.press_scale(feel_preset) if active else 1.0
		if feel_preset=="Akıcı":
			press_visual[k]=lerpf(float(press_visual.get(k,1.0)),target,1.0-exp(-dt*15.0))
		else:
			press_visual[k]=target
	critical_visual=lerpf(critical_visual,critical_tint_strength(),1.0-exp(-dt*3.0))
	summary_age+=dt
	if is_instance_valid(game) and "shot_summary" in game:
		var data:Variant=game.shot_summary
		if data is Dictionary and not data.is_empty() and data.has("serial"):
			var changed:bool=last_summary.is_empty() or data.get("serial")!=last_summary.get("serial") or data.get("result")!=last_summary.get("result")
			if changed:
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
	if game.finished or MatchDuration.reference_clock(game.clock,match_seconds())<200.0 or absi(int(game.score[0])-int(game.score[1]))>1:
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

func draw_shot_summary(mid:Vector2)->void:
	if last_summary.is_empty(): return
	var is_goal:=summary_title.begins_with("GOL")
	var duration:=5.5 if is_goal else 3.8
	if summary_age>=duration: return
	var lines:=summary_lines(last_summary)
	if lines.is_empty(): return
	var at:=mid+Vector2(0,119)
	var rect:=Rect2(at-Vector2(210,21),Vector2(420,97))
	panel(rect,Color("#0b202ee8"))
	var accent:=Color("#6df1ca") if int(last_summary.get("team",0))==0 else Color("#ff9d9d")
	draw_rect(Rect2(rect.position,Vector2(4,rect.size.y)),accent)
	label_at(summary_title,at,17,accent)
	for i in range(lines.size()):
		label_at(lines[i],at+Vector2(0,23+i*20),14 if i==2 else 16,Color("#d9ebe9") if i==2 else Color.WHITE)

func power_color(power:float,cancelled:bool=false) -> Color:
	if cancelled: return Color("#ff7979")
	if power<0.34: return Color("#71ecd0")
	if power<0.72: return Color("#ffd063")
	return Color("#ff8a50")

func technique_color(technique:String,power:float) -> Color:
	match technique:
		"PLASE": return Color("#38bdf8")
		"GÜÇ","SERT": return Color("#f97316")
		"DIŞ": return Color("#a855f7")
		"YÜKSEK","AŞIRT": return Color("#facc15")
	return power_color(power)

func draw_broadcast(mid:Vector2) -> void:
	if not game:
		panel(Rect2(mid-Vector2(194,24),Vector2(388,48)),Color("#081727ed"))
		label_at(hud,mid,18)
		return
	var minutes:=clampi(roundi(game.clock*90/match_seconds()*60),0,5400)
	var home:="MAV"
	var away:="KIR"
	if game.career_match:
		var club:Dictionary=Career.club(str(Career.session.get("club","")))
		home=str(club.get("short",str(club.get("name","MAV")).left(3).to_upper())).left(7)
		var opponent:=League.opponent(str(Career.session.get("opponent","")))
		away=str(Career.session.get("short",opponent.get("short","RAK"))).left(7)
	var ink:=Color("#081727ed")
	panel(Rect2(mid-Vector2(194,24),Vector2(388,48)),ink)
	draw_rect(Rect2(mid-Vector2(194,24),Vector2(5,48)),Color("#54deff"))
	draw_rect(Rect2(mid+Vector2(189,-24),Vector2(5,48)),Color("#ff7474"))
	label_at(home,mid-Vector2(140,0),18,Color("#b4efff"))
	label_at(away,mid+Vector2(140,0),18,Color("#ffd2d2"))
	label_at("%02d:%02d"%[minutes/60,minutes%60],mid-Vector2(0,12),12,Color("#6df1ca"))
	var score_ink:=Color("#ffdb7a") if score_flash>0 else Color.WHITE
	label_at("%d  :  %d"%[game.score[0],game.score[1]],mid+Vector2(0,9),25,score_ink)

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
	return is_instance_valid(game) and game.has_method("set_piece_active") and game.set_piece_active()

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
	if id==piece_contact_id:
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
