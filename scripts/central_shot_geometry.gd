extends RefCounted
## Swept sphere against moving boot proxies derived from the actual rig
## ankle transforms. Ball radius is already included in contact radius.
const BOOT_CONTACT_RADIUS:=0.21
const BODY_PLANAR_RADIUS:=0.36
const MIN_SPEED:=12.0
const MAX_HEIGHT:=0.72

static func boot_centers(player:CharacterBody3D)->Array[Vector3]:
	var points:Array[Vector3]=[]
	# Two small spheres per animated boot: heel/instep and toe. They follow
	# the same joint transforms as the real skinned model.
	for ankle in player.ankles:
		points.append(ankle.to_global(Vector3(0,-0.025,0.035)))
		points.append(ankle.to_global(Vector3(0,-0.025,-0.115)))
	return points

static func swept_normal(start:Vector3,end:Vector3,radius:float)->Vector3:
	var step:=end-start
	var a:=step.length_squared()
	if a<0.000001: return Vector3.ZERO
	if start.length_squared()<=radius*radius:
		return start.normalized() if start.length_squared()>0.0004 and step.dot(start)<0.0 else Vector3.ZERO
	var b:=2.0*start.dot(step)
	var c:=start.length_squared()-radius*radius
	var disc:=b*b-4.0*a*c
	if disc<0.0: return Vector3.ZERO
	var tau:=(-b-sqrt(disc))/(2.0*a)
	if tau<0.0 or tau>1.0: return Vector3.ZERO
	var n:Vector3=(start+step*tau).normalized()
	return n if step.dot(n)<0.0 else Vector3.ZERO

static func near_central(ball_at:Vector3,shot_side:int)->bool:
	# Only inside or just outside the defending box. Leave existing edge,
	# goal-mouth and keeper interception systems as they are.
	var side:float=-1.0 if shot_side==0 else 1.0
	return ball_at.y<=MAX_HEIGHT and ball_at.z*side>=31.0 and ball_at.z*side<43.0 and absf(ball_at.x)<18.0

static func inspect(ball_at:Vector3,ball_previous:Vector3,ball_velocity:Vector3,player_at:Vector3,player_previous:Vector3,boot_current:Array[Vector3],boot_previous:Array[Vector3],dt:float)->Dictionary:
	var body:=Vector3(ball_at.x-player_at.x,0,ball_at.z-player_at.z)
	var old_body:=Vector3(ball_previous.x-player_previous.x,0,ball_previous.z-player_previous.z)
	var normal:=swept_normal(old_body,body,BODY_PLANAR_RADIUS)
	var body_approach:float=-(body-old_body).dot(body.normalized())/maxf(dt,0.0001)
	var min_boot_gap:=INF
	var actual_boot:=false
	var potential_boot:=false
	var best_normal:=Vector3.ZERO
	var contact_boot_velocity:=Vector3.ZERO
	var boot_approach:=0.0
	for i in range(mini(boot_current.size(),boot_previous.size())):
		var current:=ball_at-boot_current[i]
		var previous:=ball_previous-boot_previous[i]
		var relative_velocity:Vector3=(current-previous)/maxf(dt,0.0001)
		var candidate:=swept_normal(previous,current,BOOT_CONTACT_RADIUS)
		var projected:=swept_normal(current,current+relative_velocity*0.065,BOOT_CONTACT_RADIUS)
		if current.length()<min_boot_gap:
			min_boot_gap=current.length()
			boot_approach=-relative_velocity.dot(current.normalized())
		if candidate!=Vector3.ZERO:
			actual_boot=true
			best_normal=candidate
			contact_boot_velocity=(boot_current[i]-boot_previous[i])/maxf(dt,0.0001)
		if projected!=Vector3.ZERO: potential_boot=true
	return {"body_gap":body.length(),"body_approach":body_approach,"body_actual_sweep":normal!=Vector3.ZERO,"boot_gap":min_boot_gap,"boot_approach":boot_approach,"boot_actual_sweep":actual_boot,"boot_projected_65ms":potential_boot,"boot_normal":best_normal,"boot_velocity":contact_boot_velocity}


static func reflected_shot(incoming:Vector3,boot_velocity:Vector3,body_velocity:Vector3,normal:Vector3)->Vector3:
	if normal.length_squared()<0.5: return incoming
	# Keep animated boot motion bounded by real body momentum and a small
	# relative leg-speed allowance, avoiding a visual-pose energy injection.
	var boot:=body_velocity+(boot_velocity-body_velocity).limit_length(5.0)
	var relative:=incoming-boot
	var vn:=relative.dot(normal)
	if vn>=-0.5: return incoming
	var tangent:=relative-normal*vn
	var outgoing:=tangent*0.80-normal*vn*0.48+boot*0.65
	outgoing=outgoing.limit_length(incoming.length()*0.96+1.0)
	outgoing.y=clampf(outgoing.y,-1.8,2.4)
	return outgoing
