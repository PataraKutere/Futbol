extends SceneTree
## Measure actual skin-bone continuity, visual height and distinct defensive/
## aerial poses at fixed sample rates. Fixture advances the same action
## clocks as Player.drive without inventing a ball collision or moving bodies.
const Player=preload("res://scripts/player.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("ACTION_POSE_1000 "+label)
func bones(p)->Array[Quaternion]:
	var value:Array[Quaternion]=[]
	for i in p.athlete_skeleton.get_bone_count():
		value.append(p.athlete_skeleton.get_bone_pose_rotation(i))
	return value
func gap(a:Array[Quaternion],b:Array[Quaternion])->float:
	var result:=0.0
	for i in a.size(): result=maxf(result,a[i].angle_to(b[i]))
	return result
func fresh(pace:float,dt:float):
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	p.facing=Vector3.FORWARD
	p.velocity=Vector3.FORWARD*pace
	for j in roundi(0.75/dt): p.animate(dt,pace,p.velocity)
	return p
func step(p,dt:float,pace:float)->void:
	p.header_time=maxf(0.0,p.header_time-dt)
	var t:float=p.HEADER_DURATION-p.header_time
	p.jump_height=maxf(0.0,p.JUMP_SPEED*t-0.5*p.JUMP_GRAVITY*t*t) if p.header_time>0.0 else 0.0
	p.tackle_time=maxf(0.0,p.tackle_time-dt)
	var recovery_delta:=maxf(0.0,dt-p.slide_time)
	p.slide_time=maxf(0.0,p.slide_time-dt)
	if p.slide_time<=0.0: p.slide_recovery=maxf(0.0,p.slide_recovery-recovery_delta)
	p.animate(dt,pace,p.velocity)
func action_case(hz:int,kind:String,pace:float)->void:
	var dt:=1.0/float(hz)
	var p=fresh(pace,dt)
	var control=fresh(pace,dt)
	var contacts:int=p.anim_bridge.contacts
	var duration:=0.25
	if kind=="standing":
		check(p.begin_tackle(Vector3.FORWARD,false),"standing action")
	elif kind=="slide":
		duration=0.86
		check(p.begin_tackle(Vector3.FORWARD,true),"slide action")
	else:
		duration=p.HEADER_DURATION
		var arrival:Vector3=Vector3(0,2.2,-0.5)
		var incoming:=Vector3.RIGHT*8.0 if kind=="glance" else Vector3.ZERO
		if kind=="dive": arrival.y=1.7
		check(p.begin_header(Vector3.FORWARD,arrival,incoming) and p.header_form==kind,"header "+kind)
	var before:=bones(p)
	var entry:=0.0
	var exit:=0.0
	var peak:=0.0
	var min_y:=0.0
	var max_y:=0.0
	var finite:=true
	var header_max_gap:=0.0
	var header_samples:=0
	for j in range(ceili((duration+0.16)*hz)):
		step(p,dt,pace)
		control.animate(dt,pace,control.velocity)
		var now:=bones(p)
		var t:=float(j+1)*dt
		var jump:=gap(now,before)
		if j==0: entry=jump
		if t>=duration-0.07: exit=maxf(exit,jump)
		if t<duration: peak=maxf(peak,gap(now,bones(control)))
		min_y=minf(min_y,p.rig.position.y)
		max_y=maxf(max_y,p.rig.position.y)
		if kind not in ["standing","slide"] and p.header_ready():
			var skin:Skeleton3D=p.athlete_skeleton
			skin.force_update_all_bone_transforms()
			# Weighted forehead surface (rest 1.69m) versus production
			# collision proxy from header_reach()/header_height().
			var surface:=skin.to_global(skin.get_bone_global_pose(p.head_bone)*Vector3(0,0.17,-0.12))
			var proxy:Vector3=p.position+p.facing*p.header_reach()
			proxy.y=p.header_height()
			header_max_gap=maxf(header_max_gap,surface.distance_to(proxy))
			header_samples+=1
		for bone in now: finite=finite and bone.is_finite()
		before=now
	print("ACTION_POSE ",hz," ",kind," entry=",entry," recovery=",exit," peak=",peak," y=",min_y,"..",max_y)
	check(entry<0.35 and exit<0.45,"smooth action boundaries "+kind)
	check(peak>0.20 and finite,"distinct finite weighted motion "+kind)
	if kind=="slide": check(min_y< -0.45,"slide lowers rig")
	if kind=="jump_fwd": check(max_y>0.25,"leap raises rig")
	if kind not in ["standing","slide"]:
		print("HEADER_SURFACE ",hz," ",kind," samples=",header_samples," max_gap_m=",header_max_gap)
		check(header_samples>10 and header_max_gap<0.14,"weighted head tracks real header collision proxy "+kind)
	check(p.anim_bridge.active==Bridge.Action.LOCOMOTION and p.position==Vector3.ZERO and p.velocity==Vector3.FORWARD*pace and p.anim_bridge.contacts==contacts,"no fabricated body movement or ball contact "+kind)
	p.free()
	control.free()
func run()->void:
	for hz in [60,120]:
		for kind in ["standing","slide","jump_fwd","glance","dive"]:
			action_case(hz,kind,3.1)
	print("ACTION_POSE_1000 ",checks-failures,"/",checks)
	quit(failures)
