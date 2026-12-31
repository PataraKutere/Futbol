extends RefCounted
## 0.12.19 boundary balance. No restart generation: live boundary() still
## awards the consequence of a ball physically crossing the field plane.
const PROFILE_ID: String = "0.12.19-boundary"
const OUTLET_MIN_X: float = 24.0
const OUTLET_MAX_DISTANCE: float = 26.0
const OUTLET_MAX_RISK: float = 0.38
const OUTLET_MIN_SPACE: float = 3.15
const OUTLET_MIN_MARGIN: float = -0.12
const OUTLET_HOLD: float = 1.20
const BLOCK_RADIUS: float = 0.55
const BLOCK_MIN_SPEED: float = 7.8
const BLOCK_MAX_HEIGHT: float = 0.95
const EDGE_ZONE_X: float = 24.5
const EDGE_ZONE_Z: float = 43.0

static func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0,v.z)

static func near_boundary(at:Vector3)->bool:
	return absf(at.x)>EDGE_ZONE_X or (absf(at.z)>EDGE_ZONE_Z and absf(at.x)>4.5)

# First intersection with the swept disk for actual/short prospective path.
# Center relative coordinates, radius includes ball and reachable boot.
static func contact_normal(from:Vector3,to:Vector3,radius:float)->Vector3:
	var step:=flat(to-from)
	var start:=flat(from)
	var at:=flat(to)
	if start.length_squared()<=radius*radius:
		if start.length_squared()>0.0025 and step.dot(start)<0.0: return start.normalized()
		return Vector3.ZERO
	var a:=step.length_squared()
	if a<0.000001: return Vector3.ZERO
	var b:=2.0*start.dot(step)
	var c:=start.length_squared()-radius*radius
	var disc:=b*b-4.0*a*c
	if disc<0.0: return Vector3.ZERO
	var tau:=(-b-sqrt(disc))/(2.0*a)
	if tau<0.0 or tau>1.0: return Vector3.ZERO
	var normal:Vector3=(start+step*tau).normalized()
	return normal if step.dot(normal)<0.0 else Vector3.ZERO

static func actual_contact(ball_at:Vector3,ball_velocity:Vector3,player_at:Vector3,player_velocity:Vector3,dt:float)->Vector3:
	if ball_at.y>BLOCK_MAX_HEIGHT or not near_boundary(ball_at): return Vector3.ZERO
	var relative:=flat(ball_velocity-player_velocity)
	if relative.length()<BLOCK_MIN_SPEED: return Vector3.ZERO
	var end:=flat(ball_at-player_at)
	return contact_normal(end-relative*dt,end,BLOCK_RADIUS)

static func imminent_contact(ball_at:Vector3,ball_velocity:Vector3,player_at:Vector3,player_velocity:Vector3)->Vector3:
	if ball_at.y>BLOCK_MAX_HEIGHT or not near_boundary(ball_at): return Vector3.ZERO
	var relative:=flat(ball_velocity-player_velocity)
	if relative.length()<BLOCK_MIN_SPEED: return Vector3.ZERO
	var start:=flat(ball_at-player_at)
	return contact_normal(start,start+relative*0.12,BLOCK_RADIUS)

static func glancing(normal:Vector3,relative:Vector3)->bool:
	if normal.length_squared()<0.1 or relative.length()<BLOCK_MIN_SPEED: return false
	var incidence:float=-relative.normalized().dot(normal)
	return incidence>0.30 and incidence<0.94

static func reflected_velocity(incoming:Vector3,player_velocity:Vector3,normal:Vector3)->Vector3:
	var relative:=flat(incoming-player_velocity)
	var vn:=relative.dot(normal)
	if vn>=0.0: return incoming
	# Restitution only against the real foot/body normal; tangential momentum
	# continues along its physical path. No steering or impulse toward a line.
	var tangent:=relative-normal*vn
	var result:=tangent*0.80-normal*vn*0.50+flat(player_velocity)*0.65
	result=result.limit_length(flat(incoming).length()*0.96+1.0)
	return result+Vector3.UP*clampf(absf(incoming.y)*0.28+absf(vn)*0.018,0.06,0.82)


# Exact order of two whole-ball boundary crossings in a single physical
# segment. Reject missing/discontinuous history instead of inferring a path
# from velocity after impact or a test/restore teleport.
static func first_corner_exit(previous:Vector3,current:Vector3,x_limit:float,z_limit:float,max_step:float)->Dictionary:
	if not previous.is_finite() or not current.is_finite() or previous.distance_to(current)>max_step:
		return {}
	if absf(previous.x)>x_limit or absf(previous.z)>z_limit or absf(current.x)<=x_limit or absf(current.z)<=z_limit:
		return {}
	var sx:=signf(current.x)
	var sz:=signf(current.z)
	var dx:float=(current.x-previous.x)*sx
	var dz:float=(current.z-previous.z)*sz
	if dx<=0.0 or dz<=0.0: return {}
	var tx:float=(x_limit-previous.x*sx)/dx
	var tz:float=(z_limit-previous.z*sz)/dz
	# An exact tie has no earlier touchline crossing; retain goal-line priority.
	return {"goal_line":tz<=tx,"point":previous.lerp(current,minf(tx,tz))}

# First complete-ball boundary intersection for one actual solver segment.
# Return no synthetic point for teleports, absent samples or a previously
# out-of-play ball. Goal and throw classification then use the same instant.
static func first_line_exit(previous:Vector3,current:Vector3,x_limit:float,z_limit:float,max_step:float)->Dictionary:
	if not previous.is_finite() or not current.is_finite() or previous.distance_to(current)>max_step:
		return {}
	if absf(previous.x)>x_limit or absf(previous.z)>z_limit:
		return {}
	var t_x:=INF
	var t_z:=INF
	if absf(current.x)>x_limit:
		var side:=signf(current.x)
		var delta:float=(current.x-previous.x)*side
		if delta>0.0: t_x=(x_limit-previous.x*side)/delta
	if absf(current.z)>z_limit:
		var side:=signf(current.z)
		var delta:float=(current.z-previous.z)*side
		if delta>0.0: t_z=(z_limit-previous.z*side)/delta
	var t:=minf(t_x,t_z)
	if not is_finite(t) or t<0.0 or t>1.0: return {}
	# Preserve goal-line priority in an exact simultaneous corner crossing.
	return {"goal_line":t_z<=t_x,"point":previous.lerp(current,t),"fraction":t}
