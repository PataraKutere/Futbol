extends Node3D
## Four independent box lanes and a bounded two-player aerial contest.
## This only runs following actual airborne corner/free-kick release.
const Landing=preload("res://scripts/landing_indicator.gd")
const ZONE_NAMES:=["ÖN DİREK","PENALTI NOKTASI","ARKA DİREK","YAY GERİSİ"]
var zones:Array[Vector3]=[]
var attackers:Array[CharacterBody3D]=[]
var defenders:Array[CharacterBody3D]=[]
var zone_mesh:MultiMeshInstance3D
var source_team:=-1
var source_kind:=""
var origin:=Vector3.ZERO
var forward:= -1.0
var hot_zone:=-1
var active:=false
var remaining:=0.0
var flight_elapsed:=0.0
var sample_timer:=0.0
var landing:=Vector3.ZERO
var landing_seconds:=0.0
var head_point:=Vector3.ZERO
var head_seconds:=0.0
var radius:=1.0

func _ready()->void:
	zone_mesh=MultiMeshInstance3D.new()
	var torus:=TorusMesh.new()
	torus.inner_radius=0.89
	torus.outer_radius=1.0
	torus.rings=28
	torus.ring_segments=5
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=torus
	batch.instance_count=4
	zone_mesh.multimesh=batch
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo=true
	zone_mesh.material_override=mat
	zone_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(zone_mesh)
	hide()

func clear()->void:
	active=false
	remaining=0.0
	flight_elapsed=0.0
	hot_zone=-1
	source_team=-1
	source_kind=""
	zones.clear()
	attackers.clear()
	defenders.clear()
	hide()

func prepare(players:Array,controlled:CharacterBody3D,taker:CharacterBody3D,team:int,spot:Vector3,kind:String)->void:
	clear()
	if kind not in ["Korner","Serbest vuruş","Ofsayt"] or spot.z*(-1.0 if team==0 else 1.0)<10.0:
		return
	source_team=team
	source_kind=kind
	origin=spot
	forward=-1.0 if team==0 else 1.0
	var near_side:float=signf(spot.x) if absf(spot.x)>0.1 else 1.0
	zones=[Vector3(near_side*4.8,0,forward*47.5),Vector3(0,0,forward*41.5),Vector3(-near_side*5.4,0,forward*47.5),Vector3(0,0,forward*34.6)]
	for i in range(zones.size()):
		var best_attack:CharacterBody3D
		var best_defense:CharacterBody3D
		var best_a:=INF
		var best_d:=INF
		for p in players:
			if p==controlled or p==taker or p.is_keeper: continue
			var gap:float=Vector2(p.position.x-zones[i].x,p.position.z-zones[i].z).length_squared()
			if p.team==team and not attackers.has(p) and gap<best_a:
				best_a=gap
				best_attack=p
			elif p.team!=team and not defenders.has(p) and gap<best_d:
				best_d=gap
				best_defense=p
		attackers.append(best_attack)
		defenders.append(best_defense)

func choose_zone(point:Vector3)->int:
	var best:=INF
	var chosen:=-1
	for i in range(zones.size()):
		var distance:=Vector2(point.x-zones[i].x,point.z-zones[i].z).length_squared()
		if distance<best:
			best=distance
			chosen=i
	return chosen

func show_aim(point:Vector3)->void:
	if zones.size()!=4: return
	var next:=choose_zone(point)
	if visible and next==hot_zone: return
	hot_zone=next
	for i in range(zones.size()):
		var scale_factor:=1.55 if i==hot_zone else 1.10
		var basis:=Basis.IDENTITY.scaled(Vector3(scale_factor,0.025,scale_factor))
		zone_mesh.multimesh.set_instance_transform(i,Transform3D(basis,zones[i]+Vector3.UP*0.052))
		zone_mesh.multimesh.set_instance_color(i,Color(1.0,0.83,0.22,0.88) if i==hot_zone else Color(0.35,0.84,1.0,0.45))
	show()

func selected_name()->String:
	return ZONE_NAMES[hot_zone] if hot_zone>=0 and hot_zone<ZONE_NAMES.size() else ""

func begin_flight(point:Vector3,loft:float)->void:
	hide()
	if zones.size()!=4 or loft<1.3 or absf(point.x)>27.0 or point.z*forward<26.0:
		active=false
		return
	hot_zone=choose_zone(point)
	landing=point
	active=true
	remaining=3.1
	flight_elapsed=0.0
	sample_timer=0.0
	landing_seconds=1.2
	head_seconds=0.0

func finish_flight()->void:
	active=false
	remaining=0.0
	hide()

func update_flight(ball:RigidBody3D,carrier:CharacterBody3D,dt:float)->void:
	if not active: return
	remaining-=dt
	flight_elapsed+=dt
	if remaining<=0.0 or carrier!=null or ball.freeze or (flight_elapsed>0.22 and ball.position.y<0.34 and ball.linear_velocity.y<=0.8):
		finish_flight()
		return
	sample_timer-=dt
	if sample_timer<=0.0:
		sample_timer=0.08
		var forecast:=Landing.predict(ball.position,ball.linear_velocity,ball.spin)
		landing=forecast.point
		landing_seconds=forecast.seconds
		hot_zone=choose_zone(landing)
		radius=lerpf(0.44,2.35,smoothstep(0.05,2.1,landing_seconds))
		var v:Vector3=ball.linear_velocity
		# Descending crossing of typical head + jump height. This is a
		# scheduling hint; actual contact remains in the rigid-body resolver.
		var discriminant:=v.y*v.y+2.0*9.8*(ball.position.y-2.03)
		head_seconds=(v.y+sqrt(maxf(0.0,discriminant)))/9.8 if discriminant>=0.0 else -1.0
		head_point=Vector3(ball.position.x,0,ball.position.z)+Vector3(v.x,0,v.z)*clampf(head_seconds,0.0,0.85)
	else:
		landing_seconds=maxf(0.0,landing_seconds-dt)
		head_seconds-=dt

func lane_for(p:CharacterBody3D)->int:
	var slots:=attackers if p.team==source_team else defenders
	return slots.find(p)

func run_target(p:CharacterBody3D)->Vector3:
	if not active: return Vector3.INF
	var lane:=lane_for(p)
	if lane<0 or lane>=zones.size(): return Vector3.INF
	var attack:bool=p.team==source_team
	if lane==hot_zone:
		var chosen:=head_point if head_seconds>0.0 and head_seconds<0.62 else landing
		return Vector3(clampf(chosen.x,-33.0,33.0),0,clampf(chosen.z+forward*(-0.36 if attack else 0.42),-51.0,51.0))
	var target:=zones[lane]
	target.z+=forward*(-1.0 if attack else 0.9)
	return target

func should_jump(p:CharacterBody3D,ball:RigidBody3D)->bool:
	if not active or lane_for(p)!=hot_zone or ball.linear_velocity.y>=0.0 or head_seconds<0.10 or head_seconds>0.42:
		return false
	var at:=Vector3(p.position.x,0,p.position.z)+Vector3(p.velocity.x,0,p.velocity.z)*clampf(head_seconds,0.0,0.28)
	var gap:=Vector2(at.x-head_point.x,at.z-head_point.z).length()
	var landing_gap:=Vector2(at.x-landing.x,at.z-landing.z).length()
	return gap<1.40 and landing_gap<maxf(2.4,radius+1.5)

func header_direction(p:CharacterBody3D)->Vector3:
	if p.team==source_team:
		return (Vector3(0,0,forward*52.5)-Vector3(p.position.x,0,p.position.z)).normalized()
	# Clear away from own goal to the flank, not into the scoring lane.
	var side:float=signf(p.position.x) if absf(p.position.x)>0.5 else 1.0
	return Vector3(0.48*side,0,-forward).normalized()

func save_state(players:Array)->Dictionary:
	if not active: return {}
	return {"team":source_team,"kind":source_kind,"origin":origin,"forward":forward,"zones":zones.duplicate(),"attackers":attackers.map(func(p):return players.find(p)),"defenders":defenders.map(func(p):return players.find(p)),"hot":hot_zone,"remaining":remaining,"elapsed":flight_elapsed,"landing":landing,"landing_seconds":landing_seconds,"head":head_point,"head_seconds":head_seconds}

func restore_state(players:Array,state:Dictionary)->void:
	if state.is_empty() or state.get("team",-1) not in [0,1] or state.get("zones",[]).size()!=4 or state.get("attackers",[]).size()!=4 or state.get("defenders",[]).size()!=4:
		return
	if float(state.get("remaining",0))<=0.0: return
	clear()
	source_team=int(state.team)
	source_kind=str(state.get("kind",""))
	origin=state.get("origin",Vector3.ZERO)
	forward=float(state.get("forward",-1 if source_team==0 else 1))
	zones.assign(state.zones)
	for index in state.attackers:
		attackers.append(players[index] if int(index)>=0 and int(index)<players.size() and not players[index].discipline_dismissed else null)
	for index in state.defenders:
		defenders.append(players[index] if int(index)>=0 and int(index)<players.size() and not players[index].discipline_dismissed else null)
	hot_zone=clampi(int(state.get("hot",0)),0,3)
	active=true
	remaining=clampf(float(state.remaining),0.0,3.1)
	flight_elapsed=maxf(0.0,float(state.get("elapsed",0.0)))
	landing=state.get("landing",Vector3.ZERO)
	landing_seconds=float(state.get("landing_seconds",0.0))
	head_point=state.get("head",Vector3.ZERO)
	head_seconds=float(state.get("head_seconds",0.0))
	sample_timer=0.0
