extends RefCounted
## Converts Android's physical-pixel safe rectangle to game canvas units.
## Callers supply their minimum visual margins; touch positions and HUD use
## the same margin rather than applying a second physical-pixel offset.
static func padding(viewport_extent:Vector2,screen_extent:Vector2i,safe:Rect2i,minimum:Vector4,extra:Vector4)->Vector4:
	if not viewport_extent.is_finite() or viewport_extent.x<=0.0 or viewport_extent.y<=0.0 or screen_extent.x<=0 or screen_extent.y<=0:
		return minimum
	if (viewport_extent.x>viewport_extent.y and screen_extent.x<screen_extent.y) or (viewport_extent.x<viewport_extent.y and screen_extent.x>screen_extent.y):
		return minimum
	# A resume/orientation event can transiently report the previous display
	# geometry. Do not squeeze all controls into an impossible strip.
	var screen:=Rect2i(Vector2i.ZERO,screen_extent)
	var clipped:=screen.intersection(safe)
	if not clipped.has_area() or clipped.size.x<screen_extent.x*0.5 or clipped.size.y<screen_extent.y*0.5:
		return minimum
	var scale:=viewport_extent/Vector2(screen_extent)
	return Vector4(
		maxf(minimum.x,float(clipped.position.x)*scale.x+extra.x),
		maxf(minimum.y,float(clipped.position.y)*scale.y+extra.y),
		maxf(minimum.z,float(screen_extent.x-clipped.end.x)*scale.x+extra.z),
		maxf(minimum.w,float(screen_extent.y-clipped.end.y)*scale.y+extra.w))

static func live_padding(viewport_extent:Vector2,minimum:Vector4,extra:Vector4)->Vector4:
	if OS.get_name()!="Android": return minimum
	return padding(viewport_extent,DisplayServer.screen_get_size(),DisplayServer.get_display_safe_area(),minimum,extra)

# The live match uses its largest lateral margin symmetrically so the pitch
# overlay, joystick, top center score and minimap remain on the same center.
static func match_padding(viewport_extent:Vector2,screen_extent:Vector2i,safe:Rect2i)->Vector3:
	var p:=padding(viewport_extent,screen_extent,safe,Vector4(30,0,30,0),Vector4(12,0,12,0))
	return Vector3(maxf(p.x,p.z),p.y,p.w)

static func live_match_padding(viewport_extent:Vector2)->Vector3:
	if OS.get_name()!="Android": return Vector3(30,0,0)
	return match_padding(viewport_extent,DisplayServer.screen_get_size(),DisplayServer.get_display_safe_area())

static func geometry_stamp(screen_extent:Vector2i,safe:Rect2i)->String:
	return str([screen_extent,safe.position,safe.size])

static func display_stamp()->String:
	return geometry_stamp(DisplayServer.screen_get_size(),DisplayServer.get_display_safe_area()) if OS.get_name()=="Android" else ""
