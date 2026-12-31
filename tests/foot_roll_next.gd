extends SceneTree
const Player=preload("res://scripts/player.gd")
const Gait=preload("res://scripts/player_locomotion.gd")
var checks:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS FOOT_ROLL ",label)
	else:
		failures+=1
		push_error("FAIL FOOT_ROLL "+label)
func measure(hz:int,pace:float)->Dictionary:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	p.velocity=Vector3.FORWARD*pace
	p.facing=Vector3.FORWARD
	var dt:=1.0/float(hz)
	for i in hz: p.animate(dt,pace)
	var max_up:=0.0
	var max_down:=0.0
	var stance_pitch:=0.0
	var min_toe:=INF
	var contacts:int=p.anim_bridge.contacts
	var bone:int=p.athlete_skeleton.find_bone("foot_L")
	for i in hz*2:
		p.animate(dt,pace)
		p.athlete_skeleton.force_update_all_bone_transforms()
		var foot:Transform3D=p.athlete_skeleton.get_bone_global_pose(bone)
		var raised:Vector3=foot.basis*Vector3.FORWARD
		var pitch:=asin(clampf(raised.y,-1.0,1.0))
		var world_toe:Vector3=p.athlete_skeleton.to_global(foot*Vector3(0,-0.025,-0.14))
		min_toe=minf(min_toe,world_toe.y)
		if p.locomotion.foot(0).y>0.05:
			max_up=maxf(max_up,pitch)
			max_down=minf(max_down,pitch)
		else:
			stance_pitch=maxf(stance_pitch,absf(pitch))
	check(p.position==Vector3.ZERO and p.anim_bridge.contacts==contacts,"visual gait never moves body or adds contact")
	check(max_up>0.09 and max_down< -0.09 and stance_pitch<0.08,"actual weighted ankle rolls in air only")
	check(min_toe> -0.02,"boot toe retains ground clearance")
	print("FOOT_ROLL hz=",hz," pace=",pace," up=",max_up," down=",max_down," stance=",stance_pitch," toe_y=",min_toe)
	p.queue_free()
	return {"up":max_up,"down":max_down}
func run()->void:
	for pace in [1.6,7.4]:
		var a:=measure(60,pace)
		var b:=measure(120,pace)
		check(absf(a.up-b.up)<0.03 and absf(a.down-b.down)<0.03,"60/120 visual roll consistent")
	var g=Gait.new()
	g.update(0.2,4.0,Vector2(1,0),0,1)
	for i in 20:
		g.phase=g.stance*float(i)/20.0
		check(is_zero_approx(g.swing_roll(0)),"no ankle roll during stance "+str(i))
	await process_frame
	print("FOOT_ROLL_NEXT %d/%d passed"%[checks-failures,checks])
	quit(failures)
