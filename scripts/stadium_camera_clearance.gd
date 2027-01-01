extends RefCounted
## Presentation-only camera envelope. Actual standalone roof inner edge is
## x=39.0 (side stands), z=56.0 (end stands); the detailed parapet begins
## at x=38.99/z=56.04. Keep every camera in the open inner bowl so the
## sight segment to any point on the regulation field cannot hit those
## structures, even at a corner or during a restart/transition.
const MAX_X:=38.0
const MAX_Z:=55.0
const FIELD_X:=34.0
const FIELD_Z:=52.5

static func position_inside(wanted:Vector3)->Vector3:
	return Vector3(clampf(wanted.x,-MAX_X,MAX_X),wanted.y,clampf(wanted.z,-MAX_Z,MAX_Z))

static func focus_inside(wanted:Vector3,eye:Vector3)->Vector3:
	# A high camera pressed against the edge looks slightly back into play,
	# rather than centering empty runoff/roof. Low shoulder/restart views
	# retain their exact aiming direction and framing.
	var aim:=wanted
	if eye.y>=7.0:
		var side_weight:=smoothstep(35.0,MAX_X,absf(eye.x))
		var end_weight:=smoothstep(52.5,MAX_Z,absf(eye.z))
		if eye.x*aim.x>0.0:
			var limit:=lerpf(FIELD_X,28.0,side_weight)
			aim.x=clampf(aim.x,-limit,limit)
		if eye.z*aim.z>0.0:
			var limit:=lerpf(FIELD_Z,46.5,end_weight)
			aim.z=clampf(aim.z,-limit,limit)
	return aim

static func place(camera:Camera3D,wanted:Vector3,aim:Vector3)->void:
	camera.global_position=position_inside(wanted)
	var target:=focus_inside(aim,camera.global_position)
	if camera.global_position.distance_squared_to(target)>0.001:
		camera.look_at(target)

# Restart cameras must retain the genuine behind-taker distance. Their
# permitted exterior excursion is small (7.3 m behind a boundary ball),
# so lift the eye above the actual lower roof instead of clipping its XZ.
# For every playable ground point, the lowest height where the segment
# crosses the inner fascia is at the nearest playable touch/goal line.
# Upper construction starts much farther out; never cross its footprint.
static func restart_minimum_height(wanted:Vector3)->float:
	var required:=0.0
	var x:=absf(wanted.x)
	var z:=absf(wanted.z)
	if x>=38.99:
		required=maxf(required,7.20*(x-FIELD_X)/(38.99-FIELD_X))
	if z>=56.0:
		required=maxf(required,7.20*(z-FIELD_Z)/(56.0-FIELD_Z))
	return required

static func restart_position(wanted:Vector3)->Vector3:
	# All legal restart origins are within these upper-roof inner edges.
	# Defensive fallback only for malformed/out-of-field positions.
	var eye:=Vector3(clampf(wanted.x,-46.5,46.5),wanted.y,clampf(wanted.z,-63.3,63.3))
	eye.y=maxf(eye.y,restart_minimum_height(eye))
	return eye

static func restart_clear(eye:Vector3)->bool:
	return absf(eye.x)<=46.5 and absf(eye.z)<=63.3 and eye.y+0.001>=restart_minimum_height(eye)

static func place_restart(camera:Camera3D,wanted:Vector3,aim:Vector3)->void:
	camera.global_position=restart_position(wanted)
	# Do not use the high live-camera inward framing here. The exact
	# selected restart direction remains the actual world-space aim.
	if camera.global_position.distance_squared_to(aim)>0.001:
		camera.look_at(aim)

static func constrain_blended(camera:Camera3D)->void:
	var before:=camera.global_position
	var safe:=position_inside(before)
	if safe.is_equal_approx(before) or restart_clear(before): return
	# Preserve the same world-space look target when an interpolating view
	# would leave the inner bowl. No reset to a different camera angle.
	var forward:Vector3=-camera.global_basis.z
	var distance:=maxf(8.0,before.y/maxf(0.25,-forward.y))
	var target:=before+forward*distance
	place(camera,safe,target)
