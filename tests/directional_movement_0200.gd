extends SceneTree
## Actual CharacterBody3D movement over physical ground: no direct transform
## correction during a case, 60/120 physics rates, actual skeleton transforms.
const Player=preload("res://scripts/player.gd")
var checks:=0
var failures:=0
var p
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MOVEMENT_0200 ",label)
	else:
		failures+=1
		push_error("MOVEMENT_0200 "+label)
func flat(v:Vector3)->Vector3: return Vector3(v.x,0,v.z)
func reset(hz:int,stamina:float=1.0,rating:int=60)->void:
	Engine.physics_ticks_per_second=hz
	p.clear_tackle()
	p.position=Vector3(0,0.02,0)
	p.velocity=Vector3.ZERO
	p.rig.rotation.y=0
	p.facing=Vector3.FORWARD
	p.stamina=stamina
	p.identity={"speed":rating,"physical":rating,"stamina":rating,"dribble":60}
	p.dribble_weight=0.0
	# Settle the actual visual controller without simulating physical motion.
	for i in 24: p.animate(1.0/float(hz),0.0,Vector3.ZERO)
func sprint_start(hz:int)->void:
	var dt:=1.0/float(hz)
	for i in roundi(0.85*hz):
		await physics_frame
		p.drive(Vector3.FORWARD,true,dt)
func skin_finite()->bool:
	p.athlete_skeleton.force_update_all_bone_transforms()
	for j in p.athlete_skeleton.get_bone_count():
		if not p.athlete_skeleton.get_bone_global_pose(j).is_finite(): return false
	return true
func turn_case(hz:int,angle:float,side:float=1.0)->Dictionary:
	reset(hz)
	var dt:=1.0/float(hz)
	await sprint_start(hz)
	var initial:=flat(p.velocity).length()
	var origin:Vector3=p.position
	var direction:=Vector3.FORWARD.rotated(Vector3.UP,-side*deg_to_rad(angle))
	var min_speed:=INF
	var max_speed:=0.0
	var max_running_yaw_error:=0.0
	var first_aligned:=INF
	var phases:Array=[]
	var loading_peak:=0.0
	var departure_peak:=0.0
	var brake_peak:=0.0
	var anchor_error:=0.0
	var anchors:=0
	var early_projection:=0.0
	var max_step:=0.0
	var before:=p.position as Vector3
	for i in roundi(0.8*hz):
		await physics_frame
		before=p.position
		p.drive(direction,true,dt)
		var actual:=flat(p.position-before)/dt
		var speed:=actual.length()
		max_step=maxf(max_step,flat(p.position-before).length())
		min_speed=minf(min_speed,speed)
		max_speed=maxf(max_speed,speed)
		if speed>=3.0: max_running_yaw_error=maxf(max_running_yaw_error,rad_to_deg(p.facing.angle_to(actual.normalized())))
		if actual.dot(direction)>1.0 and not is_finite(first_aligned): first_aligned=float(i+1)*dt
		if i==roundi(hz*0.2)-1: early_projection=flat(p.position-origin).dot(direction)
		if phases.is_empty() or phases[-1]!=p.turn_phase: phases.append(p.turn_phase)
		loading_peak=maxf(loading_peak,p.locomotion.pivot_load)
		brake_peak=maxf(brake_peak,p.locomotion.brake)
		if p.turn_phase in [p.TurnPhase.DEPART,p.TurnPhase.FREE]:
			departure_peak=maxf(departure_peak,p.locomotion.departure_load)
		for j in 2:
			if p.planted[j]:
				anchors+=1
				anchor_error=maxf(anchor_error,p.ankle_world(j).distance_to(p.plant_anchor[j]))
	var result:Dictionary={"angle":angle,"hz":hz,"side":side,"entry":initial,"min":min_speed,"max":max_speed,"first_aligned":first_aligned,"yaw_high_pace":max_running_yaw_error,"early_projection":early_projection,"delta":flat(p.position-origin),"end_speed":flat(p.velocity).length(),"phases":phases,"loading":loading_peak,"brake":brake_peak,"departure":departure_peak,"anchors":anchors,"anchor_error":anchor_error,"max_step":max_step}
	print("MOVEMENT_MEASURE ",JSON.stringify(result))
	var label:="%dHz %d° side %+d"%[hz,int(angle),int(side)]
	check(initial>7.25 and initial<=7.41,label+" same straight physical sprint envelope")
	check(phases==[p.TurnPhase.BRAKE,p.TurnPhase.PLANT,p.TurnPhase.DEPART,p.TurnPhase.FREE],label+" actual ordered interruptible brake-plant-departure")
	check(min_speed<initial*(0.76 if angle<=90.0 else (0.60 if angle<=120.0 else 0.08)),label+" measured turn decelerates with angle severity")
	check(max_speed<=initial+0.015 and max_step<=dt*7.42,label+" no root teleport or faster-than-sprint displacement")
	check(max_running_yaw_error<43.0,label+" torso no longer yaws far ahead of high-speed ground travel")
	check(first_aligned<=(0.18 if angle<=90.0 else (0.40 if angle<=120.0 else 0.57)),label+" new direction responds within original playable time envelope")
	check(brake_peak>0.22 and departure_peak>0.20,label+" actual braking and take-off body loads")
	check(anchors>5 and anchor_error<0.095 and skin_finite(),label+" actual supporting boot stays grounded, finite weighted skeleton")
	check(result.end_speed>5.2 and p.turn_phase==p.TurnPhase.FREE,label+" full movement released into next path")
	return result
func pace_case(hz:int,sprint:bool,start_stamina:float,rating:int,amount:float=1.0)->Dictionary:
	reset(hz,start_stamina,rating)
	var dt:=1.0/float(hz)
	var visited:Dictionary={}
	var peak_departure:=0.0
	var phases_ok:=true
	var origin:Vector3=p.position
	var early:=0.0
	for i in roundi(hz*0.8):
		await physics_frame
		p.drive(Vector3.FORWARD*amount,sprint,dt)
		visited[p.locomotion.pace_mode]=true
		peak_departure=maxf(peak_departure,p.locomotion.departure_load)
		phases_ok=phases_ok and p.turn_phase==p.TurnPhase.FREE
		if i==roundi(hz*0.2)-1: early=flat(p.position-origin).length()
	var out:Dictionary={"hz":hz,"sprint":sprint,"stamina_start":start_stamina,"stamina_end":p.stamina,"rating":rating,"input":amount,"travel":flat(p.position-origin).length(),"early":early,"end_speed":flat(p.velocity).length(),"visual_modes":visited.keys(),"departure":peak_departure,"free":phases_ok}
	print("PACE_MEASURE ",JSON.stringify(out))
	return out
func run()->void:
	p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	var ground:=StaticBody3D.new()
	root.add_child(ground)
	ground.position.y=-0.5
	var collider:=CollisionShape3D.new()
	ground.add_child(collider)
	var shape:=BoxShape3D.new()
	shape.size=Vector3(100,1,100)
	collider.shape=shape
	var paths:Dictionary={}
	for hz in [60,120]:
		var measured:Dictionary={}
		for a in [90.0,120.0,180.0]: measured[a]=await turn_case(hz,a)
		paths[hz]=measured
	for a in [90.0,120.0,180.0]:
		var a60:Dictionary=paths[60][a]
		var a120:Dictionary=paths[120][a]
		check(Vector3(a60.delta).distance_to(Vector3(a120.delta))<0.12 and absf(a60.first_aligned-a120.first_aligned)<0.035 and absf(a60.end_speed-a120.end_speed)<0.15,"%d° actual 60/120 ground trajectory equivalent"%int(a))
	var mirrored:=await turn_case(60,90.0,-1.0)
	var right:Dictionary=paths[60][90.0]
	check(absf(Vector3(mirrored.delta).x+Vector3(right.delta).x)<0.08 and absf(Vector3(mirrored.delta).z-Vector3(right.delta).z)<0.08,"opposite high-speed cuts mirror the real paths")
	var jog:=await pace_case(60,false,1.0,60,0.55)
	var stride:=await pace_case(60,false,1.0,60)
	var burst:=await pace_case(60,true,1.0,60)
	var tired:=await pace_case(60,true,0.19,60)
	check(jog.visual_modes.has(p.locomotion.Pace.JOG) and jog.end_speed>2.6 and jog.end_speed<2.8 and jog.free,"actual non-sprint analog jog, no turn gate disturbance")
	check(stride.visual_modes.has(p.locomotion.Pace.STRIDE) and absf(stride.end_speed-5.0)<0.03 and stride.free,"actual normal stride retains 5m/s")
	check(burst.visual_modes.has(p.locomotion.Pace.BURST) and absf(burst.end_speed-7.4)<0.03 and burst.departure>0.4 and burst.free,"actual sprint burst reaches original cap only")
	check(tired.end_speed<burst.end_speed-1.2 and tired.early<burst.early and tired.stamina_end<tired.stamina_start,"stamina reduces achieved launch and sprint, not just appearance")
	var burst120:=await pace_case(120,true,1.0,60)
	check(absf(burst.travel-burst120.travel)<0.10 and absf(burst.end_speed-burst120.end_speed)<0.03 and absf(burst.stamina_end-burst120.stamina_end)<0.001,"actual 60/120 sprint acceleration and stamina equivalent")
	var slow:=await pace_case(60,true,1.0,35)
	var elite:=await pace_case(60,true,1.0,99)
	check(slow.end_speed<burst.end_speed and elite.end_speed>burst.end_speed and slow.early<burst.early and elite.early>burst.early,"speed/physical ratings preserve real monotonic acceleration envelope")
	reset(60)
	await sprint_start(60)
	await physics_frame
	p.drive(Vector3.RIGHT,true,1.0/60.0)
	check(p.turn_phase==p.TurnPhase.BRAKE,"sharp cut enters physical brake")
	await physics_frame
	p.drive(Vector3.FORWARD,true,1.0/60.0)
	check(p.turn_phase==p.TurnPhase.FREE and flat(p.velocity).dot(Vector3.FORWARD)>5.0,"returning joystick intent cancels planted turn immediately")
	await physics_frame
	p.drive(Vector3.LEFT,true,1.0/60.0)
	check(p.turn_phase==p.TurnPhase.BRAKE,"second cut remains available without cooldown")
	await physics_frame
	p.drive(Vector3.ZERO,false,1.0/60.0)
	check(p.turn_phase==p.TurnPhase.FREE,"release cancels turn without forced run")
	for i in 36:
		await physics_frame
		p.drive(Vector3.ZERO,false,1.0/60.0)
	check(flat(p.velocity).length()<0.03 and p.locomotion.cadence==0.0 and p.locomotion.pace_mode==p.locomotion.Pace.IDLE,"actual stopping settles idle without foot skating")
	reset(60)
	await sprint_start(60)
	await physics_frame
	p.drive(Vector3.RIGHT,true,1.0/60.0)
	p.clear_tackle()
	check(p.turn_phase==p.TurnPhase.FREE and p.locomotion.departure_load==0.0 and p.locomotion.pivot_load==0.0,"whistle/restart clears all turn overlays")
	# A slide is higher priority and must never be mistaken for planted turn.
	reset(60)
	await sprint_start(60)
	await physics_frame
	p.drive(Vector3.RIGHT,true,1.0/60.0)
	check(p.turn_phase==p.TurnPhase.BRAKE and p.begin_tackle(Vector3.FORWARD,true),"actual tackle interrupts active loaded turn")
	await physics_frame
	p.drive(Vector3.LEFT,true,1.0/60.0)
	check(p.turn_phase==p.TurnPhase.FREE and p.slide_time>0.0 and p.anim_bridge.active==p.AnimBridge.Action.TACKLE,"slide collision drive bypasses and interrupts turn")
	reset(60)
	p.position=Vector3(34.5,0.02,0.0)
	for i in 25:
		await physics_frame
		p.drive(Vector3.RIGHT,true,1.0/60.0)
	check(absf(p.position.x-34.5)<0.001 and p.locomotion.cadence==0.0 and p.locomotion.pace_mode==p.locomotion.Pace.IDLE,"clamped pitch edge has no fake gait or plant")
	await physics_frame
	p.drive(Vector3.LEFT,true,1.0/60.0)
	check(p.turn_phase==p.TurnPhase.FREE,"blocked speed cannot trigger fake high-speed turn")
	p.queue_free()
	ground.queue_free()
	await process_frame
	print("DIRECTIONAL_MOVEMENT_0200 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
