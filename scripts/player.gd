extends CharacterBody3D

const THIGH := 0.43
const SHIN := 0.43
const HIP_Y := 0.89
static var material_cache: Dictionary = {}
static var mesh_cache: Dictionary = {}
var home := Vector3.ZERO
var team := 0
var is_keeper := false
var stamina := 1.0
var facing := Vector3(0,0,-1)
var rig: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var ankles: Array[Node3D] = []
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var phase := 0.0
var save_time := 0.0
var save_side := 0.0
var gait := 0.0
var kick_time := 0.0
var kick_duration := 0.36
var kick_power := 0.0
var identity: Dictionary = {}
var jersey_number := 9
var kick_leg := 1
var slide_time := 0.0
var slide_recovery := 0.0
var slide_direction := Vector3.ZERO
var slide_resolved := false
var tackle_time := 0.0
var tackle_cooldown := 0.0
var shirt: Color
var shorts: Color

func mat(color: Color) -> StandardMaterial3D:
	if not material_cache.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.86
		material_cache[color] = m
	return material_cache[color]

# Smooth elliptical cross sections, shared by all players. One mesh per garment/limb.
func profile_mesh(key: String, rings: Array) -> Mesh:
	if mesh_cache.has(key):
		return mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 12
	for j in range(rings.size()-1):
		var low: Vector3 = rings[j]
		var high: Vector3 = rings[j+1]
		for i in range(segments):
			var a := TAU*float(i)/segments
			var b := TAU*float(i+1)/segments
			var p := Vector3(cos(a)*low.y,low.x,sin(a)*low.z)
			var q := Vector3(cos(b)*low.y,low.x,sin(b)*low.z)
			var r := Vector3(cos(a)*high.y,high.x,sin(a)*high.z)
			var s := Vector3(cos(b)*high.y,high.x,sin(b)*high.z)
			for v in [p,q,r,q,s,r]:
				var section:Vector3=low if is_equal_approx(v.y,low.x) else high
				var ry:=maxf(section.y,0.001)
				var rz:=maxf(section.z,0.001)
				var dy:=maxf(high.x-low.x,0.001)
				var nx: float=v.x/(ry*ry)
				var nz: float=v.z/(rz*rz)
				var slope:float=-(nx*v.x*(high.y-low.y)/ry+nz*v.z*(high.z-low.z)/rz)/dy
				st.set_normal(Vector3(nx,slope,nz).normalized())
				st.set_uv(Vector2(fposmod(atan2(v.z/rz,v.x/ry),TAU)/TAU,v.y))
				st.add_vertex(v)
	var mesh := st.commit()
	mesh_cache[key] = mesh
	return mesh

func model(parent: Node3D, p: Vector3, mesh: Mesh, color: Color, scale_by := Vector3.ONE) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	if scale_by.length()<0.19:
		instance.visibility_range_end=17
		instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = p
	instance.scale = scale_by
	instance.material_override = mat(color)
	parent.add_child(instance)
	return instance

func oval(parent: Node3D, p: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if not mesh_cache.has("oval"):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 12
		s.rings = 8
		mesh_cache["oval"] = s
	return model(parent,p,mesh_cache["oval"],color,size)

func joint(parent: Node3D, p: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = p
	parent.add_child(node)
	return node

func setup(side: int, start: Vector3, keeper: bool, number: int = 9, custom: Dictionary = {},club_color:Color=Color.TRANSPARENT) -> void:
	identity=custom.duplicate()
	jersey_number=number
	kick_leg=0 if custom.get("foot","Sağ")=="Sol" else 1
	team = side
	home = start
	position = start
	is_keeper = keeper
	facing = Vector3(0,0,-1 if side==0 else 1)
	shirt = Color("#2982c9") if side == 0 else Color("#b43b49")
	if side==0 and club_color.a>0.0:
		shirt=club_color
	if keeper:
		shirt = Color("#d7b932") if side == 0 else Color("#59ad73")
	shorts = Color("#17283e") if side == 0 else Color("#e8e5dd")
	var skins := [Color("#bd845d"),Color("#936143"),Color("#e0ae89"),Color("#734b36")]
	var skin: Color = skins[(number+side)%skins.size()]
	var hair := Color("#29201b") if number%3 != 0 else Color("#70503b")
	if not custom.is_empty():
		skin=skins[int(custom.get("skin",0))]
		var colors: Array[Color]=[Color("#29201b"),Color("#70503b"),Color("#b59458")]
		hair=colors[int(custom.get("hair_color",0))]
	var stature:float=float(custom.get("height",178))/178.0
	var bulk:float=clampf(sqrt(float(custom.get("weight",70))/70.0)/stature,0.81,1.19)
	var trim := shirt.lightened(0.30)
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25*bulk
	capsule.height = 1.78*stature
	hit.shape = capsule
	hit.position.y = 0.89*stature
	add_child(hit)
	collision_layer = 2
	collision_mask = 3
	rig = joint(self,Vector3.ZERO)
	rig.rotation.y = 0.0 if side==0 else PI
	rig.scale=Vector3(bulk,stature,bulk)
	var torso := profile_mesh("jersey",[
		Vector3(0.91,0.14,0.105),Vector3(0.94,0.17,0.12),Vector3(1.10,0.167,0.116),
		Vector3(1.27,0.215,0.126),Vector3(1.39,0.224,0.105),Vector3(1.45,0.105,0.082)])
	model(rig,Vector3.ZERO,torso,shirt)
	oval(rig,Vector3(0,0.93,0),Vector3(0.34,0.22,0.24),shorts)
	oval(rig,Vector3(0,1.46,0),Vector3(0.12,0.18,0.12),skin)
	var face: int=int(custom.get("face",0))
	var face_scale:Vector3=[Vector3(0.221,0.28,0.23),Vector3(0.246,0.258,0.23),Vector3(0.204,0.302,0.22)][face]
	oval(rig,Vector3(0,1.62,0),face_scale,skin)
	var hairstyle:int=int(custom.get("hair",1 if number%2==0 else 0))
	if hairstyle!=3:
		oval(rig,Vector3(0,1.71,0.025),Vector3(0.23,0.095 if hairstyle==0 else 0.13,0.225),hair)
	if hairstyle==1:
		oval(rig,Vector3(0,1.755,-0.03),Vector3(0.18,0.12,0.17),hair)
	if hairstyle==2:
		for n in range(5):
			oval(rig,Vector3(-0.078+n*0.039,1.735+0.026*sin(n*1.57),0),Vector3(0.08,0.12,0.16),hair)
	oval(rig,Vector3(0,1.61,-0.112),Vector3(0.055,0.075,0.065),skin)
	for sign in [-1,1]:
		oval(rig,Vector3(sign*0.111,1.62,0),Vector3(0.038,0.08,0.042),skin)
		oval(rig,Vector3(sign*0.044,1.655,-0.105),Vector3(0.028,0.012,0.012),Color("#30221e"))
	oval(rig,Vector3(0,1.433,0),Vector3(0.228,0.052,0.177),trim)
	oval(rig,Vector3(-0.105,1.315,-0.107),Vector3(0.055,0.066,0.018),trim)
	oval(rig,Vector3(0,1.423,0),Vector3(0.23,0.03,0.202),shorts)
	var label := Label3D.new()
	label.visibility_range_end=28
	label.text = str(number)
	label.font_size = 64
	label.pixel_size = 0.0026
	label.outline_size = 0
	label.modulate = Color.WHITE if not keeper else Color("#17283e")
	label.position = Vector3(0,1.25,0.128)
	rig.add_child(label)
	var thigh_mesh := profile_mesh("short_leg",[Vector3(-0.28,0.08,0.085),Vector3(-0.23,0.096,0.10),Vector3(-0.04,0.105,0.11),Vector3(0.04,0.08,0.083)])
	var thigh_skin := profile_mesh("thigh_skin",[Vector3(-0.44,0.066,0.065),Vector3(-0.32,0.077,0.08),Vector3(-0.23,0.083,0.085)])
	var sock := profile_mesh("sock",[Vector3(-0.43,0.037,0.045),Vector3(-0.34,0.045,0.055),Vector3(-0.18,0.06,0.07),Vector3(-0.095,0.064,0.067)])
	var sleeve := profile_mesh("sleeve",[Vector3(-0.17,0.065,0.064),Vector3(-0.12,0.081,0.08),Vector3(0.03,0.087,0.083)])
	var upper_arm := profile_mesh("upper_arm",[Vector3(-0.29,0.046,0.048),Vector3(-0.15,0.056,0.055)])
	var forearm := profile_mesh("forearm",[Vector3(-0.255,0.033,0.04),Vector3(-0.12,0.047,0.049),Vector3(0.02,0.046,0.047)])
	for i in [-1,1]:
		var leg := joint(rig,Vector3(i*0.095,HIP_Y,0))
		legs.append(leg)
		model(leg,Vector3.ZERO,thigh_mesh,shorts)
		model(leg,Vector3.ZERO,thigh_skin,skin)
		var knee := joint(leg,Vector3(0,-THIGH,0))
		knees.append(knee)
		oval(knee,Vector3.ZERO,Vector3(0.13,0.15,0.13),skin)
		model(knee,Vector3.ZERO,sock,shirt)
		oval(knee,Vector3(0,-0.11,0),Vector3(0.134,0.085,0.135),trim)
		oval(knee,Vector3(0,-0.155,0),Vector3(0.13,0.023,0.14),Color.WHITE)
		var foot := joint(knee,Vector3(0,-SHIN,0))
		ankles.append(foot)
		oval(foot,Vector3(0,-0.012,-0.067),Vector3(0.113,0.083,0.255),Color("#19242d"))
		oval(foot,Vector3(0,-0.04,-0.065),Vector3(0.116,0.025,0.25),Color("#c7d3d6"))
		var arm := joint(rig,Vector3(i*0.215,1.39,0))
		arms.append(arm)
		arm.rotation.z = i*0.11
		model(arm,Vector3.ZERO,sleeve,shirt)
		oval(arm,Vector3(0,-0.154,0),Vector3(0.145,0.045,0.145),trim)
		model(arm,Vector3.ZERO,upper_arm,skin)
		var elbow := joint(arm,Vector3(0,-0.29,0))
		elbows.append(elbow)
		oval(elbow,Vector3.ZERO,Vector3(0.09,0.10,0.09),skin)
		model(elbow,Vector3.ZERO,forearm,skin)
		oval(elbow,Vector3(0,-0.28,0),Vector3(0.085,0.125,0.06),Color("#d6d7c9") if keeper else skin)

func begin_tackle(direction: Vector3, sliding: bool) -> bool:
	if tackle_cooldown>0 or slide_time>0 or stamina<0.12:
		return false
	var d := Vector3(direction.x,0,direction.z).normalized()
	if d==Vector3.ZERO:
		d=facing
	tackle_cooldown = 1.35 if sliding else 0.65
	tackle_time = 0.25
	if sliding:
		slide_time=0.46
		slide_recovery=0.40
		slide_direction=d
		slide_resolved=false
		stamina=maxf(0.0,stamina-0.13)
	else:
		stamina=maxf(0.0,stamina-0.045)
	return true

func clear_tackle() -> void:
	slide_time=0
	slide_recovery=0
	tackle_time=0
	tackle_cooldown=0
	slide_resolved=false
	rig.position.y=0
	rig.rotation.x=0

func begin_kick(power: float) -> void:
	kick_duration = lerpf(0.29,0.45,power)
	kick_time = kick_duration
	kick_power = power

# Two-link sagittal leg IK. Feet alternate planted and swing phases.
func pose_leg(index: int, forward: float, lift: float) -> void:
	var down := HIP_Y-0.055-lift+rig.position.y/maxf(0.1,rig.scale.y)
	var distance := clampf(Vector2(forward,down).length(),0.15,THIGH+SHIN-0.002)
	var bend := acos(clampf((distance*distance-THIGH*THIGH-SHIN*SHIN)/(2*THIGH*SHIN),-1,1))
	var hip := atan2(forward,down)+acos(clampf((THIGH*THIGH+distance*distance-SHIN*SHIN)/(2*THIGH*distance),-1,1))
	legs[index].rotation.x = hip
	knees[index].rotation.x = -bend
	ankles[index].rotation.x = -hip+bend

func animate(delta: float, pace: float) -> void:
	gait = move_toward(gait,clampf(pace/4.5,0,1),delta*5.5)
	var stride := lerpf(0.22,0.44,clampf(pace/7.4,0,1))
	if not is_keeper:
		rig.rotation.z=lerpf(rig.rotation.z,0.032*sin(phase*TAU)*gait,delta*8)
	rig.rotation.x = lerpf(rig.rotation.x,-0.1*gait,minf(1,delta*7))
	phase = fposmod(phase+delta*pace/maxf(4*stride,0.1),1.0)
	rig.position.y = (absf(sin(phase*TAU))*0.025-0.028)*gait
	kick_time = maxf(0,kick_time-delta)
	for j in range(2):
		var f := fposmod(phase+j*0.5,1.0)
		var step := 1.0-4.0*f if f < 0.5 else -1.0+4.0*(f-0.5)
		var lift := sin((f-0.5)*TAU)*0.15*gait if f >= 0.5 else 0.0
		pose_leg(j,step*stride*gait,lift)
		arms[j].rotation.x = -step*0.55*gait
		elbows[j].rotation.x = lerpf(0.14,0.94+0.18*step,gait)
	if is_keeper:
		save_time=maxf(0,save_time-delta)
		var reach:=sin(PI*save_time/0.38)
		rig.rotation.z=-save_side*reach*0.38
		for j in range(2):
			arms[j].rotation.z=(2*j-1)*(0.38+reach*1.45)
			arms[j].rotation.x=0.45
	if not is_keeper:
		for j in range(2):
			arms[j].rotation.z=lerpf(arms[j].rotation.z,(2*j-1)*0.11,minf(1,delta*12))
	if slide_time>0:
		var envelope:=minf(1.0,minf((0.46-slide_time)*16,slide_time*12))
		rig.rotation.x=lerpf(rig.rotation.x,-1.05*envelope,minf(1,delta*18))
		rig.position.y=-0.50*envelope
		legs[0].rotation.x=0.95*envelope
		legs[1].rotation.x=0.55*envelope
		knees[0].rotation.x=-0.12
		knees[1].rotation.x=-0.65*envelope
		arms[0].rotation.z=-0.85*envelope
		arms[1].rotation.z=0.85*envelope
	elif tackle_time>0:
		var reach:=sin(PI*clampf(tackle_time/0.25,0,1))
		legs[kick_leg].rotation.x=0.62*reach
		knees[kick_leg].rotation.x=-0.28*reach
	if kick_time > 0:
		var t := 1.0-kick_time/kick_duration
		var swing := lerpf(-0.65,1.05,t/0.52) if t<0.52 else lerpf(1.05,0,(t-0.52)/0.48)
		legs[kick_leg].rotation.x = swing*(0.65+0.35*kick_power)
		knees[kick_leg].rotation.x = -sin(t*PI)*0.72
		ankles[kick_leg].rotation.x = -0.16
		arms[1-kick_leg].rotation.x = -swing*0.45

func drive(direction: Vector3, sprint: bool, delta: float) -> void:
	tackle_cooldown=maxf(0,tackle_cooldown-delta)
	tackle_time=maxf(0,tackle_time-delta)
	slide_time=maxf(0,slide_time-delta)
	var d := direction.limit_length(1.0)
	var speed := 5.0*skill("speed")
	if slide_time>0:
		d=slide_direction
		speed=lerpf(2.5,7.8,slide_time/0.46)*skill("physical")
		sprint=false
	elif slide_recovery>0:
		slide_recovery=maxf(0,slide_recovery-delta)
		speed*=0.45
		sprint=false
	if sprint and stamina > 0.08 and d.length()>0.15 and slide_time<=0 and slide_recovery<=0:
		speed = 7.4*skill("speed")
		stamina = maxf(0.0, stamina-delta*0.065/skill("stamina"))
	elif slide_time<=0 and slide_recovery<=0:
		stamina = minf(1.0, stamina+delta*0.035*skill("stamina"))
	var target := d*speed
	var horizontal := Vector3(velocity.x,0,velocity.z)
	var accel := (14.0 if d.length()>0.12 else 20.0)*skill("physical")
	if horizontal.length()>1.0 and d.dot(horizontal.normalized()) < 0.15:
		accel = 19.0
	horizontal = horizontal.move_toward(target,delta*accel)
	velocity = Vector3(horizontal.x,-2.0,horizontal.z)
	move_and_slide()
	position.x = clampf(position.x,-34.5,34.5)
	position.z = clampf(position.z,-53,53)
	if d.length() > 0.12:
		var angle := atan2(-d.x,-d.z)
		rig.rotation.y = rotate_toward(rig.rotation.y,angle,delta*lerpf(11.0,6.5,horizontal.length()/7.4))
		facing = -rig.global_basis.z.normalized()
	animate(delta,Vector2(velocity.x,velocity.z).length())

func official() -> void:
	for node in rig.find_children("*","MeshInstance3D",true,false):
		if node.material_override==mat(shirt):
			node.material_override=mat(Color("#f4cf32"))
	for label in rig.find_children("*","Label3D",true,false):
		label.hide()

func skill(key: String) -> float:
	return 1.0+(float(identity.get(key,60))-60.0)*0.009
