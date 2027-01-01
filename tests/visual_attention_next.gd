extends SceneTree
const Player=preload("res://scripts/player.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS VISUAL_ATTENTION ",label)
	else:
		failures+=1
		push_error("FAIL VISUAL_ATTENTION "+label)
func measure(hz:int,side:float)->float:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	var dt:=1.0/float(hz)
	for i in 20: p.animate(dt,0.0,Vector3.ZERO)
	p.visual_attention_target=Vector3(side*8,0.12,-6)
	var origin:Vector3=p.position
	var facing:Vector3=p.facing
	var contacts:int=p.anim_bridge.contacts
	for i in hz: p.animate(dt,0.0,Vector3.ZERO)
	p.athlete_skeleton.force_update_all_bone_transforms()
	var head:Quaternion=p.athlete_skeleton.get_bone_pose_rotation(p.head_bone)
	var yaw:float=head.get_euler().y
	check(yaw*side< -0.35 and absf(yaw)<0.54,"weighted head looks at real target, bounded to natural angle")
	check(p.facing==facing and p.position==origin and p.anim_bridge.contacts==contacts,"gaze does not move avatar or manufacture contact")
	p.begin_receive(Vector3.FORWARD*8,0.7,"instep_cushion",Vector3(0.18,0.11,-0.5))
	for i in roundi(hz*0.16): p.animate(dt,0,Vector3.ZERO)
	check(absf(p.visual_attention.x)<0.16,"receive action takes priority over visual attention")
	p.clear_tackle()
	check(p.visual_attention==Vector2.ZERO and not p.visual_attention_target.is_finite(),"whistle clears gaze")
	p.queue_free()
	print("VISUAL_ATTENTION hz=",hz," side=",side," head_yaw=",yaw)
	return yaw
func high_ball()->void:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	p.visual_attention_target=Vector3(0,6,-5)
	for i in 60: p.animate(1.0/60.0,0.0,Vector3.ZERO)
	p.athlete_skeleton.force_update_all_bone_transforms()
	var head:Quaternion=p.athlete_skeleton.get_bone_pose_rotation(p.head_bone)
	check(head.get_euler().x>0.20 and head.get_euler().x<0.35,"head raises toward real aerial ball without unbounded neck rotation")
	p.visual_attention_target=Vector3.ZERO
	for i in 60: p.animate(1.0/60.0,0.0,Vector3.ZERO)
	check(p.visual_attention.length()<0.01,"high-ball gaze returns naturally")
	p.queue_free()

func run()->void:
	for side in [-1.0,1.0]:
		var a:=measure(60,side)
		var b:=measure(120,side)
		check(absf(a-b)<0.015,"head attention matches at 60/120 Hz")
	high_ball()
	await process_frame
	print("VISUAL_ATTENTION_NEXT %d/%d"%[checks-failures,checks])
	quit(failures)
