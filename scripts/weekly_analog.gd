extends Control
## One actual continuous input surface, no directional button emulation.
var vector:=Vector2.ZERO
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func sample(position:Vector2)->Vector2:
	var r:=minf(size.x,size.y)*0.39
	var delta:=position-get_global_rect().get_center()
	var ratio:=delta/maxf(r,1.0)
	if ratio.length()<0.10: return Vector2.ZERO
	return ratio.limit_length(1.0)
func show_vector(value:Vector2)->void:
	if vector.distance_to(value)>0.002:
		vector=value
		queue_redraw()
func _draw()->void:
	var c:=size*0.5
	var r:=minf(size.x,size.y)*0.39
	draw_circle(c,r+8,Color("#142b38d9"))
	draw_arc(c,r+5,0,TAU,48,Color("#8db7bcaf"),2,true)
	draw_circle(c,r,Color("#354b57ba"))
	for d in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		var p:Vector2=c+d*(r-9)
		draw_colored_polygon(PackedVector2Array([p+d*5,p-d*4+d.orthogonal()*5,p-d*4-d.orthogonal()*5]),Color("#c1dce0ca"))
	draw_circle(c+vector*r*0.64,r*0.43,Color("#b2e0d9dd"))
	draw_arc(c+vector*r*0.64,r*0.43,0,TAU,40,Color("#e2fff0"),2,true)
