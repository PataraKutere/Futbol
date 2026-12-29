extends Control
const Career=preload("res://scripts/career.gd")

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
	return defensive() and (fingers.values().has("BASKI") or Input.is_physical_key_pressed(KEY_V))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	resized.connect(layout)
	layout()

func _process(dt: float) -> void:
	if shot_finger != -1:
		shot_hold = minf(1.0,shot_hold+dt/0.8)
	redraw_time+=dt
	if redraw_time>=0.033 or shot_finger!=-1 or stick_id!=-1:
		redraw_time=0
		queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch(event.index,event.position,event.pressed)
	elif event is InputEventScreenDrag:
		if event.index==shot_finger or event.index==cross_id:
			var new_style:=swipe(event.position-gesture_origin,event.index==cross_id)
			if style!=new_style and new_style!="" and OS.get_name()=="Android": Input.vibrate_handheld(22)
			style=new_style
		if event.index == stick_id:
			axis = ((event.position-stick_origin)/72.0).limit_length()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				shot_power = 0.55
				actions.append("ŞUT")
			KEY_L:
				if not defensive(): actions.append("LOB")
			KEY_C: mode=(mode+1)%3
			KEY_E: actions.append("MÜDAHALE" if defensive() else "PAS")
			KEY_Q: actions.append("KAY" if defensive() else "ARA PAS")
			KEY_F: actions.append("MÜDAHALE")
			KEY_X: actions.append("KAY")
			KEY_R: actions.append("RESET")

func touch(id: int, pos: Vector2, pressed: bool) -> void:
	if not pressed:
		if id==cross_id:
			cross_id=-1
			actions.append("ORTA")
		if id == shot_finger:
			shot_power = maxf(0.20,shot_hold)
			shot_finger = -1
			actions.append("ŞUT")
		if id == stick_id:
			stick_id = -1
			axis = Vector2.ZERO
		fingers.erase(id)
		sprint = fingers.values().has("DEPAR")
		return
	if Rect2(size.x-inset-144,73,144,38).has_point(pos):
		if game:
			game.suspend_match()
		else:
			get_tree().call_deferred("change_scene_to_file","res://creator.tscn")
		return
	if camera_button().has_point(pos):
		mode=(mode+1)%3
		return
	if game and game.career_match and not game.on_field:
		return
	if pos.x < size.x*0.45 and pos.y > size.y*0.35 and stick_id == -1:
		stick_id = id
		stick_origin = pos
		axis = Vector2.ZERO
		return
	for name in btns:
		if name=="LOB" and (defensive() or (game and game.carrier!=game.user)): continue
		var center: Vector2 = btns[name]*size
		if pos.distance_to(center) < 57.0:
			var action := action_for(name)
			fingers[id] = action
			if action == "DEPAR":
				sprint = true
			elif action=="ORTA" and shot_finger==-1:
				cross_id=id
				gesture_origin=pos
				style=""
			elif action == "ŞUT" and cross_id==-1:
				if shot_finger == -1:
					gesture_origin=pos
					style=""
					shot_finger = id
					shot_hold = 0.0
			elif action != "BASKI":
				actions.append(action)
			return

func movement() -> Vector2:
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var v:=(axis+keys).limit_length()
	return v.normalized()*maxf(0,(v.length()-0.1)/0.9)

var mode := 0
var modes := ["Takip","Yayın","Omuz"]
var game: Node3D
var redraw_time := 0.0
var inset := 30.0

func camera_button() -> Rect2:
	return Rect2(size.x-inset-144,16,144,50)

func layout() -> void:
	if OS.get_name()=="Android":
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if screen.x>0 and safe.size.x>0:
			inset=maxf(30,maxi(safe.position.x,screen.x-safe.end.x)*size.x/screen.x+12)
	var anchor:=Vector2(size.x-inset-62,size.y-78)
	for k in btns:
		var offsets={"LOB":Vector2(-290,-84),"PAS":Vector2(-171,-22),"ARA PAS":Vector2(-178,-139),"ŞUT":Vector2(-52,-133),"DEPAR":Vector2.ZERO}
		btns[k]=(anchor+Vector2(offsets[k]))/size

func clear_input() -> void:
	style=""
	cross_id=-1
	fingers.clear()
	actions.clear()
	axis=Vector2.ZERO
	stick_id=-1
	shot_finger=-1
	sprint=false
	shot_hold=0

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		clear_input()

func panel(rect:Rect2,c:Color) -> void:
	var style:=StyleBoxFlat.new()
	style.bg_color=c
	style.set_corner_radius_all(12)
	draw_style_box(style,rect)

func label_at(t:String,center:Vector2,px:int,c:=Color.WHITE) -> void:
	var font:=ThemeDB.fallback_font
	draw_string(font,center+Vector2(-font.get_string_size(t,0,-1,px).x/2,px*0.35),t,0,-1,px,c)

func radar_point(pos:Vector3) -> Vector2:
	var uv:=Vector2(pos.x/68,pos.z/105)
	if mode==1:
		uv=Vector2(-uv.y,uv.x)
	return Vector2(size.x/2,size.y-74)+uv.clamp(Vector2(-0.5,-0.5),Vector2(0.5,0.5))*Vector2(178,108)

func radar() -> void:
	var mid:=Vector2(size.x/2,size.y-74)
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
	var safe:=Rect2(Vector2(30,125),size-Vector2(60,260))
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
	ball_indicator()
	var mint:=Color("#6df1ca")
	var navy:=Color("081727df")
	if not game or not game.career_match or game.on_field:
		var origin:=stick_origin if stick_id!=-1 else Vector2(inset+122,size.y-126)
		draw_circle(origin,78,Color("06182765"))
		draw_arc(origin,78,0,TAU,52,Color("ffffff85"),2,true)
		draw_circle(origin+axis*49,30,Color("e1fffaca"))
		for k in btns:
			if k=="LOB" and (defensive() or (game and game.carrier!=game.user)): continue
			var center:Vector2=btns[k]*size
			var context_action := action_for(k)
			var active:=fingers.values().has(context_action)
			var strong:bool=k=="ŞUT"
			draw_circle(center,51 if strong else 47,Color("117e70dc") if active else Color("08172794"))
			draw_arc(center,51 if strong else 47,0,TAU,48,mint if strong else Color("ffffffaa"),2,true)
			if strong and shot_finger!=-1:
				label_at(style if style!="" else ("HAVADAN" if shot_hold>=0.4 else "YERDEN"),center+Vector2(0,-72),16,mint)
				draw_arc(center,56,-PI/2,-PI/2+TAU*shot_hold,42,Color("#ffcc62"),6,true)
			var caption:String="İSTE" if k=="PAS" and possession=="Takımında" else context_action
			if k=="ARA PAS" and possession=="Takımında": caption="KOŞU İSTE"
			if active and style!="" and context_action in ["ŞUT","ORTA"]: caption=style
			label_at(caption,center+Vector2(0,14),14)
			action_mark(context_action,center-Vector2(0,11),Color.WHITE if active else mint)
	var mid:=Vector2(size.x/2,40)
	panel(Rect2(mid-Vector2(194,23),Vector2(388,46)),navy)
	label_at(hud,mid-Vector2(0,8) if game and game.career_match else mid,18)
	draw_circle(mid-Vector2(131,0),6,Color("#54deff"))
	draw_circle(mid+Vector2(131,0),6,Color("#ff7474"))
	panel(camera_button(),navy)
	label_at(modes[mode]+"   ⇄",camera_button().get_center(),18,mint)
	panel(Rect2(size.x-inset-144,73,144,38),navy)
	label_at("Kariyerim" if game and game.career_match else "Futbolcum",Vector2(size.x-inset-72,92),16)
	panel(Rect2(inset,16,189,60),navy)
	label_at(str(game.user.jersey_number if game else 9)+"   •   "+possession,Vector2(inset+94,37),17)
	draw_rect(Rect2(inset+14,58,161,6),Color("#3d5160"))
	draw_rect(Rect2(inset+14,58,161*stamina,6),mint if stamina>0.25 else Color.ORANGE)
	if game and not game.user.identity.is_empty():
		var identity:Dictionary=game.user.identity
		panel(Rect2(inset,82,189,32),navy)
		label_at(str(identity.last).left(13)+" • "+str(identity.role),Vector2(inset+94,98),16)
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
			panel(Rect2(inset,120,189,58),navy)
			label_at("Pas %d/%d • Kilit %d" % [e.pass_completed,e.pass_attempts,e.key_passes],Vector2(inset+94,137),14)
			label_at("İsabet %d • Kayıp %d • Ofs %d" % [e.on_target,e.losses,e.offsides],Vector2(inset+94,160),13)
		label_at(summary if game.on_field else "YEDEK • Oyuna giriş %d. dk" % roundi(game.sub_at*90/240),mid+Vector2(0,11),14,mint)
	if status!="" and not status.begins_with("Test maçı") and (not game or game.restart=="" or game.wait_time>0):
		panel(Rect2(mid+Vector2(-186,33),Vector2(372,38)),navy)
		label_at(status,mid+Vector2(0,52),17)
	if game:
		radar()

func action_mark(action:String,c:Vector2,tint:Color) -> void:
	match action:
		"ŞUT":
			for r in [6,14]: draw_arc(c,r,0,TAU,32,tint,2,true)
			for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]: draw_line(c+d*10,c+d*18,tint,2,true)
		"DEPAR":
			draw_colored_polygon(PackedVector2Array([c+Vector2(2,-17),c+Vector2(-11,3),c+Vector2(-2,3),c+Vector2(-5,17),c+Vector2(12,-4),c+Vector2(3,-4),c+Vector2(8,-17)]),tint)
		"PAS":
			draw_circle(c+Vector2(10,0),7,tint)
			for i in [-1,0,1]: draw_line(c+Vector2(-19+abs(i)*4,i*5),c+Vector2(-1,i*5),tint,2,true)
		"LOB","ORTA":
			draw_arc(c+Vector2(0,7),15,PI,TAU,24,tint,2.5,true)
			draw_circle(c+Vector2(15,7),4,tint)
			if action=="ORTA": draw_line(c+Vector2(-15,10),c+Vector2(19,10),tint,2)
		"ARA PAS":
			for i in [-1,1]: draw_circle(c+Vector2(0,i*11),5,tint,false,2,true)
			draw_dashed_line(c-Vector2(18,0),c+Vector2(18,0),tint,3,5)
		"KAY":
			draw_circle(c+Vector2(-10,-10),4,tint)
			draw_polyline(PackedVector2Array([c+Vector2(-10,-4),c+Vector2(-3,7),c+Vector2(17,7)]),tint,4,true)
			draw_line(c-Vector2(18,-13),c+Vector2(12,13),tint,2)
		"BASKI":
			draw_circle(c,5,tint)
			for i in [-1,1]: draw_arc(c,14,i*PI/2-1,i*PI/2+1,16,tint,3,true)
		_:
			draw_polyline(PackedVector2Array([c+Vector2(-13,-11),c+Vector2(0,-15),c+Vector2(13,-11),c+Vector2(10,6),c+Vector2(0,15),c+Vector2(-10,6),c+Vector2(-13,-11)]),tint,2.5,true)
