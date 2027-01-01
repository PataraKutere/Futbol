extends Control
signal event_selected(index:int)
const Analysis=preload("res://scripts/player_match_analysis.gd")
const TEXT=Color("#eaf1fc")
const LINE=Color("#a0cdb9")
var data:Dictionary={}
var mode:="heat"
var selected:=-1

func _ready()->void:
	custom_minimum_size=Vector2(260,210)
	mouse_filter=Control.MOUSE_FILTER_PASS
	resized.connect(queue_redraw)

func pitch_rect()->Rect2:
	var w:=minf(size.x-20.0,(size.y-20.0)*105.0/68.0)
	w=maxf(20.0,w)
	var h:=w*68.0/105.0
	return Rect2((size-Vector2(w,h))*0.5,Vector2(w,h))

# Horizontal mobile layout: opponent goal on the right; world x is
# vertical and negative z is the controlled player's attacking direction.
func project(world:Array,field:Rect2)->Vector2:
	return field.position+Vector2(clampf(0.5-float(world[1])/105.0,0,1)*field.size.x,clampf(0.5+float(world[0])/68.0,0,1)*field.size.y)

func result_color(result:String)->Color:
	match result:
		"complete","goal": return Color("#6effab")
		"intercepted","blocked": return Color("#ff827c")
		"save","post","deflected","corner": return Color("#ffcf69")
		"miss","out","offside": return Color("#d4a3ff")
		_: return Color("#b2bdca")

func arrow(from:Vector2,to:Vector2,tint:Color,width:float)->void:
	draw_line(from,to,tint,width,true)
	var dir:=(to-from).normalized()
	if from.distance_to(to)>9.0:
		var p:=dir.orthogonal()
		draw_colored_polygon(PackedVector2Array([to,to-dir*7+p*3.3,to-dir*7-p*3.3]),tint)

func _gui_input(event:InputEvent)->void:
	if mode=="heat" or data.is_empty(): return
	if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		var at:Vector2=event.position
		var field:=pitch_rect()
		if not field.grow(12.0).has_point(at): return
		var rows:Array=data.passes if mode=="pass" else data.shots
		var closest:=-1
		var distance:=18.0
		for i in rows.size():
			for key in ["origin","end"]:
				if rows[i][key].is_empty(): continue
				var gap:=at.distance_to(project(rows[i][key],field))
				if gap<distance: distance=gap; closest=i
		if closest>=0:
			event_selected.emit(closest)
			accept_event()

func _draw()->void:
	if data.is_empty() or size.x<21 or size.y<21: return
	var field:=pitch_rect()
	draw_rect(field,Color("#183f38"))
	for i in 8:
		if i%2==0: draw_rect(Rect2(field.position+Vector2(field.size.x*i/8.0,0),Vector2(field.size.x/8.0,field.size.y)),Color("#1e4b41"))
	if mode=="heat":
		var peak:=0.0
		for value in data.heat: peak=maxf(peak,float(value))
		for z in range(Analysis.GRID_Z):
			for x in range(Analysis.GRID_X):
				var v:=float(data.heat[z*Analysis.GRID_X+x])
				if v<=0.0: continue
				var cell:=Rect2(field.position+Vector2(float(Analysis.GRID_Z-z-1)/Analysis.GRID_Z*field.size.x,float(x)/Analysis.GRID_X*field.size.y),Vector2(field.size.x/Analysis.GRID_Z,field.size.y/Analysis.GRID_X))
				var ratio:=sqrt(v/maxf(0.001,peak))
				var tint:=Color("#277d86").lerp(Color("#ffbf43"),ratio)
				draw_rect(cell.grow(-0.35),tint)
	# Regulation geometry, no additional render viewport or shader.
	draw_rect(field,LINE,false,1.5)
	draw_line(Vector2(field.get_center().x,field.position.y),Vector2(field.get_center().x,field.end.y),LINE,1.3)
	draw_arc(field.get_center(),field.size.x*9.15/105.0,0,TAU,40,LINE,1.2,true)
	draw_circle(field.get_center(),2.0,LINE)
	for side in [-1,1]:
		var own_x:=field.position.x if side<0 else field.end.x
		var dir:float=-side
		for depth_width in [Vector2(16.5,40.32),Vector2(5.5,18.32)]:
			var dx:float=field.size.x*depth_width.x/105.0
			var dy:float=field.size.y*depth_width.y/68.0
			draw_rect(Rect2(Vector2(minf(own_x,own_x+dir*dx),field.get_center().y-dy*0.5),Vector2(dx,dy)),LINE,false,1.1)
		var penalty:=Vector2(own_x+dir*field.size.x*11.0/105.0,field.get_center().y)
		draw_circle(penalty,1.6,LINE)
		draw_line(Vector2(own_x,field.get_center().y-3.66*field.size.y/68.0),Vector2(own_x,field.get_center().y+3.66*field.size.y/68.0),Color.WHITE,2.5)
	if mode=="heat": return
	var rows:Array=data.passes if mode=="pass" else data.shots
	for i in range(rows.size()):
		var row:Dictionary=rows[i]
		if selected>=0 and i!=selected: continue
		var from:=project(row.origin,field)
		var tint:=result_color(row.result)
		if selected<0: tint.a=0.72
		# A hollow dashed line is the command's intended target; it is
		# never drawn as a successful flight. The solid line ends at the
		# actual contact/control/whistle location, not at the intended point.
		if not row.aim.is_empty() and (selected>=0 or rows.size()<=16):
			var target:=project(row.aim,field)
			draw_dashed_line(from,target,Color(0.87,0.92,0.98,0.48),1.1,5.0)
			draw_circle(target,3.6,Color("#dfe8f4"),false,1.1,true)
		if not row.end.is_empty():
			var to:=project(row.end,field)
			arrow(from,to,tint,2.2 if selected>=0 else 1.4)
			draw_circle(to,3.7 if row.result=="goal" else 2.6,tint)
		if not row.post.is_empty() and row.result!="post":
			draw_circle(project(row.post,field),3.8,Color("#ffcf69"),false,1.5,true)
		draw_circle(from,3.2,tint)
