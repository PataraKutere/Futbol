extends RefCounted
## Translate a fixed perspective view, never tilt/zoom it, to keep the
## controlled athlete and nearby ball in real unobstructed HUD space.

static func obstacles(h)->Array[Rect2]:
	var result:Array[Rect2]=[]
	var sc:float=h.top_scale
	var profile:Rect2=h.profile_rect()
	result.append(profile)
	result.append(Rect2(profile.position+Vector2(0,80)*sc,Vector2(139,33)*sc))
	if h.game.career_match: result.append(h.career_status_rect())
	var mid:Vector2=h.top_mid()+Vector2(0,h.banner_offset)*sc
	var score:Rect2=h.score_rect(mid)
	result.append(Rect2(score.position,Vector2(score.size.x,84.0*sc)))
	# Reserve the small toast slot even between notices so it can appear
	# without moving the camera abruptly when an actual pass/shot occurs.
	result.append(h.message_rect(mid,true))
	for item in [h.sky_label_rect(false),h.sky_label_rect(true),h.camera_button(),h.career_button(),h.telemetry_button(),h.radar_rect()]:
		result.append(item)
	if h.game.on_field and not h.piece_active():
		var analog:Vector2=h.analog_center()
		var analog_r:float=h.analog_radius()*1.12
		result.append(Rect2(analog-Vector2.ONE*analog_r,Vector2.ONE*analog_r*2.0))
		for key in h.btns:
			if not h.circle_button_visible(key): continue
			var center:Vector2=h.btns[key]*h.size
			var radius:float=h.button_radius(key)*1.16
			result.append(Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.0))
		if h.chase_available(): result.append(h.chase_button.grow(6.0*h.hud_scale))
		if h.skill_available(): result.append(h.skill_button.grow(6.0*h.hud_scale))
		if h.shot_cancel_visible():
			var r:float=h.shot_cancel_radius
			result.append(Rect2(h.shot_cancel_center-Vector2.ONE*r,Vector2.ONE*r*2.0))
	if "lan_mode" in h.game and h.game.lan_mode: result.append(h.lan_switch_rect())
	return result

static func footprint(camera:Camera3D,actor:Node3D,ball:Node3D,h)->Rect2:
	var ratio:Vector2=h.size/camera.get_viewport().get_visible_rect().size
	var origin:=actor.global_position
	var center:=origin+Vector3.UP*1.0
	if camera.is_position_behind(center): return Rect2()
	var r:=Rect2(camera.unproject_position(origin)*ratio,Vector2.ZERO)
	for point in [origin+Vector3.UP*2.18,center+camera.global_basis.x*0.43,center-camera.global_basis.x*0.43]:
		r=r.expand(camera.unproject_position(point)*ratio)
	# Near ball and its player are one composition; a distant pass cannot
	# pull the selected player under controls just to include its endpoint.
	if is_instance_valid(ball) and ball.global_position.distance_to(origin)<3.4 and not camera.is_position_behind(ball.global_position):
		r=r.expand(camera.unproject_position(ball.global_position)*ratio)
	return r.grow(10.0*h.hud_scale)

static func allowed_center(at:Vector2,bounds:Rect2,blocked:Array[Rect2])->bool:
	if not bounds.has_point(at): return false
	for r in blocked:
		if r.has_point(at): return false
	return true

static func nearest_center(original:Vector2,half_size:Vector2,h)->Vector2:
	var edge:=Rect2(Vector2(h.inset+8,h.safe_top+8),h.size-Vector2(h.inset*2+16,h.safe_top+h.safe_bottom+16))
	var bounds:=Rect2(edge.position+half_size,edge.size-half_size*2.0)
	if bounds.size.x<12.0 or bounds.size.y<12.0: return edge.get_center()
	var blocked:Array[Rect2]=[]
	for r in obstacles(h):
		var expanded:=Rect2(r.position-half_size-Vector2.ONE*4.0,r.size+half_size*2.0+Vector2.ONE*8.0)
		blocked.append(expanded)
	var start:=original.clamp(bounds.position+Vector2.ONE*0.5,bounds.end-Vector2.ONE*0.5)
	if allowed_center(start,bounds,blocked): return start
	var xs:Array[float]=[start.x,bounds.position.x+0.5,bounds.end.x-0.5,bounds.get_center().x]
	var ys:Array[float]=[start.y,bounds.position.y+0.5,bounds.end.y-0.5,bounds.get_center().y]
	for r in blocked:
		if not r.intersects(bounds): continue
		xs.append(clampf(r.position.x-0.5,bounds.position.x+0.5,bounds.end.x-0.5))
		xs.append(clampf(r.end.x+0.5,bounds.position.x+0.5,bounds.end.x-0.5))
		ys.append(clampf(r.position.y-0.5,bounds.position.y+0.5,bounds.end.y-0.5))
		ys.append(clampf(r.end.y+0.5,bounds.position.y+0.5,bounds.end.y-0.5))
	var best:=bounds.get_center()
	var distance:=INF
	# Try one-axis corrections first; the rare custom-layout conflict can
	# combine axis edges. No allocation/search at normal clear positions.
	for x in xs:
		var at:=Vector2(x,start.y)
		var d:=at.distance_squared_to(original)
		if d<distance and allowed_center(at,bounds,blocked): best=at; distance=d
	for y in ys:
		var at:=Vector2(start.x,y)
		var d:=at.distance_squared_to(original)
		if d<distance and allowed_center(at,bounds,blocked): best=at; distance=d
	for x in xs:
		for y in ys:
			var at:=Vector2(x,y)
			var d:=at.distance_squared_to(original)
			if d<distance and allowed_center(at,bounds,blocked): best=at; distance=d
	return best

static func correction(camera:Camera3D,actor:Node3D,ball:Node3D,h)->Vector3:
	if not is_instance_valid(actor) or not is_instance_valid(h) or not h.is_visible_in_tree() or h.size.x<100.0 or h.size.y<100.0: return Vector3.ZERO
	var rect:=footprint(camera,actor,ball,h)
	if rect.size==Vector2.ZERO: return Vector3.ZERO
	var original:=rect.get_center()
	var preferred:=original
	# At a close corner the athlete should occupy the outer third rather
	# than framing empty runoff. Move the composition sideways, keeping
	# the same exact pitch and perspective depth.
	if h.mode==2 and absf(actor.global_position.x)>30.0 and absf(actor.global_position.z)>48.0:
		var inward:=Vector3(-signf(actor.global_position.x),0.0,0.0)
		var side:=camera.global_basis.x.dot(inward)
		if side>0.25: preferred.x=minf(preferred.x,h.size.x*0.43)
		elif side< -0.25: preferred.x=maxf(preferred.x,h.size.x*0.57)
	var target:=nearest_center(preferred,rect.size*0.5,h)
	if original.distance_squared_to(target)<0.25: return Vector3.ZERO
	var ratio:Vector2=camera.get_viewport().get_visible_rect().size/h.size
	var depth:=-(camera.global_transform.affine_inverse()*(actor.global_position+Vector3.UP)).z
	if depth<0.2: return Vector3.ZERO
	return camera.project_position(original*ratio,depth)-camera.project_position(target*ratio,depth)
