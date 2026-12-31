extends SceneTree
const Player=preload("res://scripts/player.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("FIELD_MOTION "+label)
func bones(p)->Array[Quaternion]:
	var result:Array[Quaternion]=[]
	for i in p.athlete_skeleton.get_bone_count():
		result.append(p.athlete_skeleton.get_bone_pose_rotation(i))
	return result
func gap(a:Array[Quaternion],b:Array[Quaternion])->float:
	var maximum:=0.0
	for i in a.size(): maximum=maxf(maximum,a[i].angle_to(b[i]))
	return maximum
func fresh(pace:float,dt:float):
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false)
	p.facing=Vector3.FORWARD
	p.velocity=Vector3.FORWARD*pace
	p.dribble_weight=0.85
	for i in roundi(0.75/dt): p.animate(dt,pace,p.velocity)
	return p
func run()->void:
	for hz in [60,120]:
		var dt:=1.0/float(hz)
		for spec in [["body_feint",4.0,Vector3.RIGHT],["step_over",6.0,Vector3.LEFT],["chop_cut",4.0,Vector3.BACK],["sole_roll",1.0,Vector3.RIGHT]]:
			var p=fresh(spec[1],dt)
			var control=fresh(spec[1],dt)
			var before:=bones(p)
			var origin:Vector3=p.position
			var contacts:int=p.anim_bridge.contacts
			p.begin_feint(spec[2])
			check(p.anim_bridge.technique==spec[0],"actual technique "+spec[0])
			var entry:=0.0
			var peak:=0.0
			var tail:=0.0
			for j in range(roundi(0.36/dt)):
				p.animate(dt,spec[1],p.velocity)
				control.animate(dt,spec[1],control.velocity)
				var now:=bones(p)
				var t:=float(j+1)*dt
				var change:=gap(now,before)
				if j==0: entry=change
				if t>=0.20: tail=maxf(tail,change)
				if t>=0.06 and t<=0.19: peak=maxf(peak,gap(now,bones(control)))
				before=now
			print("FIELD_FEINT ",hz," ",spec[0]," entry=",entry," recovery=",tail," distinctive=",peak)
			check(entry<0.40 and tail<0.45,"smooth boundaries "+spec[0])
			check(peak>0.22,"nontrivial action pose "+spec[0])
			check(p.anim_bridge.active==Bridge.Action.LOCOMOTION and p.anim_bridge.contacts==contacts and p.position==origin and p.velocity==Vector3.FORWARD*spec[1],"no fabricated contact or root motion "+spec[0])
			p.free()
			control.free()
		var turn:Dictionary={}
		for style in ["PLASE","DIŞ"]:
			var p=fresh(2.0,dt)
			p.kick_leg=1
			var origin:Vector3=p.position
			var contacts:int=p.anim_bridge.contacts
			p.begin_kick(0.72,0.55,"shot",style,false,p.position+Vector3(0.17,0.11,-0.55))
			var contact:Vector3=p.impact_foot
			check(contact.is_finite() and p.anim_bridge.contacts==contacts+1,"real kick contact "+style)
			var mid:=0.0
			var end:=0.0
			var before:=bones(p)
			for j in range(ceili(0.56/dt)):
				p.animate(dt,2.0,p.velocity)
				var t:=float(j+1)*dt
				if t>=0.13 and t<0.15: mid=p.ankles[1].rotation.y
				var now:=bones(p)
				if t>=0.30: end=maxf(end,gap(now,before))
				before=now
			turn[style]=mid
			print("FIELD_FINISH ",hz," ",style," mid_yaw=",mid," recovery=",end)
			check(end<0.60 and p.anim_bridge.active==Bridge.Action.LOCOMOTION,"finishing returns to stride "+style)
			check(p.position==origin and p.velocity==Vector3.FORWARD*2.0 and p.anim_bridge.contacts==contacts+1,"strike pose adds no second contact "+style)
			p.free()
		check(float(turn["PLASE"])-float(turn["DIŞ"])>0.35,"inside and outside boot finish are distinct")
	print("FIELD_MOTION ",checks-failures,"/",checks)
	quit(failures)
