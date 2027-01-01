extends SceneTree
const Player=preload("res://scripts/player.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
var checks:=0
var fails:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS AERIAL_FOOT_200 ",label)
	else:
		fails+=1
		push_error("FAIL AERIAL_FOOT_200 "+label)
func actor()->Node:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false,9,{"foot":"Sağ","weak_foot":4})
	p.facing=Vector3.FORWARD
	return p
func run()->void:
	for hz in [60,120]:
		var dt:=1.0/float(hz)
		var p=actor()
		p.set_contact_foot(0)
		p.begin_kick(0.68,0.60,"shot","NORMAL",false,Vector3(-0.14,0.14,-0.55),Vector3.FORWARD)
		check(p.kick_leg==1 and p.striking_foot()==0 and p.impact_leg==0 and p.contact_support_leg==1,"explicit weak foot takes weighted contact, right remains preferred "+str(hz))
		check(p.impact_foot.distance_to(p.impact_target)<0.17 and p.anim_bridge.contacts==1,"actual weak boot reaches supplied ball point")
		for i in range(ceil(p.kick_duration*hz)+3): p.animate(dt,0.0,Vector3.ZERO)
		check(p.striking_foot()==1 and p.kick_leg==1,"after recovery preferred default restored")
		p.begin_kick(0.55,0.55,"shot","NORMAL",false,Vector3(0.14,0.14,-0.55),Vector3.FORWARD)
		check(p.striking_foot()==1 and p.impact_leg==1,"next normal kick is preferred foot again")
		p.queue_free()
		p=actor()
		p.set_contact_foot(0)
		check(p.begin_kick_windup(0.55,"shot","NORMAL",false,3) and p.striking_foot()==0,"timed windup uses pending weak foot")
		p.cancel_kick_windup()
		check(p.kick_leg==1 and p.striking_foot()==1,"cancel returns preferred foot")
		p.queue_free()
		for style in ["YARIM VOLE","RÖVEŞATA"]:
			p=actor()
			var contact:=Vector3(0.12,0.35,-0.52) if style=="YARIM VOLE" else Vector3(0.12,1.18,0.42)
			var before:Vector3=p.position
			p.begin_kick(0.70,0.60,"shot",style,false,contact,Vector3.BACK)
			var error:float=p.impact_foot.distance_to(contact)
			print("AERIAL_POSE ",style," hz=",hz," gap=",error," pitch=",p.rig.rotation.x," pelvis=",p.rig.position.y," impact_leg=",p.impact_leg)
			check(p.anim_bridge.active==Bridge.Action.SHOOT and p.anim_bridge.contacts==1 and p.impact_leg==1 and error<0.18,"same-impact weighted boot "+style)
			if style=="RÖVEŞATA":
				check(p.rig.rotation.x>0.8 and p.rig.position.y>0.2 and p.contact_support_leg<0,"overhead torso and both feet free")
			else:
				check(absf(p.rig.rotation.x)<0.2,"low half volley does not use overhead pose")
			var finite:=true
			for i in range(ceili((p.kick_duration+0.2)*hz)):
				p.animate(dt,0.0,Vector3.ZERO)
				p.athlete_skeleton.force_update_all_bone_transforms()
				for b in p.athlete_skeleton.get_bone_count():
					finite=finite and p.athlete_skeleton.get_bone_global_pose(b).is_finite()
			check(finite and absf(p.rig.rotation.x)<0.04 and absf(p.rig.position.y)<0.06 and p.position==before and p.anim_bridge.contacts==1,"finite recovery, no extra contact/root translation "+style)
			p.queue_free()
	await process_frame
	print("AERIAL_FOOT_200 %d/%d passed"%[checks-fails,checks])
	quit(fails)
