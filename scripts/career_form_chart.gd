extends Control
## Static CanvasItem chart: draws only when ledger or layout changes.
const League=preload("res://scripts/league.gd")
const FONT=preload("res://assets/hud/fonts/Inter-MenuRegular.ttf")
const BOLD=preload("res://assets/hud/fonts/Inter-MenuBold.ttf")
const TEXT=Color("#eaf1fc")
const MUTED=Color("#9bafc8")
const MINT=Color("#63f1ad")
const GOLD=Color("#e9c76e")
var tracker:Dictionary={}
var goal:=6.5

func _ready()->void:
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size=Vector2(0,172)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	resized.connect(queue_redraw)

func setup(value:Dictionary,target_grade:float)->void:
	tracker=value.duplicate(true)
	goal=clampf(target_grade,0.0,10.0)
	queue_redraw()

func _draw_text_center(text:String,at:Vector2,color:Color=TEXT,bold:bool=false)->void:
	var font:Font=BOLD if bold else FONT
	var px:=12
	var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(font,at-Vector2(width*0.5,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw()->void:
	if tracker.is_empty() or size.x<120.0: return
	var area:=Rect2(Vector2(30,12),Vector2(size.x-48,size.y-43))
	if area.size.y<60: return
	var start:=int(tracker.get("start_week",1))
	var end:=League.WEEKS
	var columns:=maxi(1,end-start+1)
	var dx:=area.size.x/float(columns)
	for level in [0,5,10]:
		var y:=area.end.y-area.size.y*float(level)/10.0
		draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),Color(0.34,0.47,0.60,0.38),1.0,true)
		draw_string(FONT,Vector2(2,y+4),str(level),HORIZONTAL_ALIGNMENT_LEFT,-1,12,MUTED)
	var goal_y:=area.end.y-area.size.y*goal/10.0
	draw_dashed_line(Vector2(area.position.x,goal_y),Vector2(area.end.x,goal_y),GOLD,1.2,7.0,true)
	var by_week:Dictionary={}
	for entry in tracker.get("entries",[]): by_week[int(entry.week)]=entry
	var previous:=Vector2.ZERO
	var previous_week:=-99
	for week in range(start,end+1):
		var x:=area.position.x+(float(week-start)+0.5)*dx
		if dx>=24.0 or week==start or week==end or week%2==0:
			_draw_text_center(str(week),Vector2(x,size.y-10),MUTED)
		if not by_week.has(week): continue
		var entry:Dictionary=by_week[week]
		var grade:=float(entry.grade)
		if grade<3.0:
			var mark:="H" if entry.kind=="forfeit" else ("D" if entry.kind=="rest" else ("R" if entry.kind=="reserve_skip" else ("Y" if float(entry.seconds)<1.0 else ("K" if float(entry.seconds)<25.0 else "?"))))
			_draw_text_center(mark,Vector2(x,area.end.y-4),MUTED)
			continue
		var point:=Vector2(x,area.end.y-area.size.y*grade/10.0)
		if previous_week==week-1:
			draw_line(previous,point,MINT,2.5,true)
		# Different-role performances remain actual form but do not count
		# towards the locked seasonal role target.
		var tone:=MINT if entry.role==tracker.role else Color("#b49ef6")
		draw_circle(point,4.2,tone,true,-1.0,true)
		if dx>=38.0:
			_draw_text_center("%.1f"%grade,point+Vector2(0,-9),tone,true)
		previous=point
		previous_week=week
