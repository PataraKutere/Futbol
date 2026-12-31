extends Control
## Lightweight, live target zone and actual sample position for onboarding.
var sample:=0.0
var low:=0.0
var high:=1.0
var target_ready:=false
func _ready()->void:
	custom_minimum_size=Vector2(120,34)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func set_position_sample(value:float,target_min:float,target_max:float,is_ready:bool)->void:
	sample=clampf(value,0.0,1.0)
	low=clampf(target_min,0.0,1.0)
	high=clampf(target_max,low,1.0)
	target_ready=is_ready
	queue_redraw()
func _draw()->void:
	var left:=12.0
	var width:=maxf(1.0,size.x-24.0)
	var y:=size.y*0.5-6.0
	draw_rect(Rect2(left,y,width,12),Color("#233b4b"))
	draw_rect(Rect2(left+width*low,y,maxf(1.0,width*(high-low)),12),Color("#4ce0a0") if target_ready else Color("#287f63"))
	draw_line(Vector2(left+sample*width,y-6),Vector2(left+sample*width,y+18),Color("#fff3bf"),3.0,true)
	draw_circle(Vector2(left+sample*width,y-7),4.0,Color("#fff3bf"))
