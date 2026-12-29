extends Control

var axis := Vector2.ZERO
var sprint := false
var actions: Array[String] = []
var fingers: Dictionary = {}
var stick_id := -1
var stick_origin := Vector2.ZERO
var btns := {"PAS":Vector2(0.79,0.79),"ŞUT":Vector2(0.92,0.69),"DEPAR":Vector2(0.92,0.91),"ARA PAS":Vector2(0.79,0.55)}
var hud := ""
var status := ""
var stamina := 1.0
var shot_hold := 0.0
var shot_power := 0.5
var shot_finger := -1
var possession := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(dt: float) -> void:
	if shot_finger != -1:
		shot_hold = minf(1.0,shot_hold+dt/0.8)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch(event.index,event.position,event.pressed)
	elif event is InputEventScreenDrag:
		if event.index == stick_id:
			axis = ((event.position-stick_origin)/72.0).limit_length()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				shot_power = 0.55
				actions.append("ŞUT")
			KEY_E: actions.append("PAS")
			KEY_Q: actions.append("ARA PAS")
			KEY_R: actions.append("RESET")

func touch(id: int, pos: Vector2, pressed: bool) -> void:
	if not pressed:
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
	if pos.x < size.x*0.45 and pos.y > size.y*0.35 and stick_id == -1:
		stick_id = id
		stick_origin = pos
		axis = Vector2.ZERO
		return
	for name in btns:
		var center: Vector2 = btns[name]*size
		if pos.distance_to(center) < 57.0:
			fingers[id] = name
			if name == "DEPAR":
				sprint = true
			elif name == "ŞUT":
				if shot_finger == -1:
					shot_finger = id
					shot_hold = 0.0
			else:
				actions.append(name)
			return

func movement() -> Vector2:
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	return (axis+keys).limit_length()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var origin := stick_origin if stick_id != -1 else Vector2(size.x*0.15,size.y*0.77)
	draw_circle(origin,76,Color(0.03,0.09,0.14,0.52))
	draw_arc(origin,76,0,TAU,48,Color(0.8,0.9,1,0.5),2,true)
	draw_circle(origin+axis*47,30,Color(0.85,0.93,1,0.55))
	for name in btns:
		var center: Vector2 = btns[name]*size
		draw_circle(center,48,Color(0.04,0.12,0.2,0.68))
		draw_arc(center,48,0,TAU,40,Color(0.7,0.87,1,0.8),2,true)
		if name == "ŞUT" and shot_finger != -1:
			draw_arc(center,53,-PI/2,-PI/2+TAU*shot_hold,40,Color("#f5bb53"),6,true)
		var caption: String = "İSTE" if name=="PAS" and possession=="Takımında" else name
		var w := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		draw_string(font,center+Vector2(-w/2,7),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color.WHITE)
	draw_rect(Rect2(Vector2(size.x/2-150,14),Vector2(300,56)),Color(0.03,0.09,0.15,0.9))
	var w := font.get_string_size(hud,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
	draw_string(font,Vector2(size.x/2-w/2,49),hud,HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color.WHITE)
	draw_rect(Rect2(20,20,145,10),Color(0.08,0.12,0.16,0.9))
	draw_rect(Rect2(20,20,145*stamina,10),Color("#4ee5a1"))
	draw_string(font,Vector2(20,52),"DAYANIKLILIK",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
	draw_string(font,Vector2(20,80),status,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color.WHITE)

	draw_string(font,Vector2(20,106),possession,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#b5ebd4"))
