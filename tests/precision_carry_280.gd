extends SceneTree
const Feel=preload("res://scripts/player_contact_feel.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PRECISION_280 ",label)
	else:
		failures+=1
		push_error("FAIL PRECISION_280 "+label)
func run()->void:
	var offset:=Vector3.FORWARD*0.52
	var feather:=Feel.precision_carry(offset,Vector3.FORWARD,Vector3.FORWARD,offset,Vector3.FORWARD,Vector3.FORWARD*0.25,1.1,1.0,Vector3.INF)
	check(Vector3(feather.offset).length()<0.46 and float(feather.guide)<=1.0,"light analog input shortens reachable touch without increasing guide")
	var full:=Feel.precision_carry(offset,Vector3.FORWARD,Vector3.FORWARD,offset,Vector3.FORWARD,Vector3.FORWARD,1.1,1.0,Vector3.INF)
	check(full.offset==offset and full.guide==1.0,"full stick exact baseline")
	for case_name in ["distant","fast","behind","sprint"]:
		var pos:=Vector3.BACK*0.52 if case_name=="behind" else (Vector3.FORWARD*1.2 if case_name=="distant" else offset)
		var vel:=Vector3.FORWARD*8.0 if case_name=="sprint" else Vector3.ZERO
		var incoming:=Vector3.FORWARD*8.0 if case_name=="fast" else vel
		var value:=Feel.precision_carry(offset,vel,Vector3.FORWARD,pos,incoming,Vector3.ZERO,1.1,1.0,Vector3.INF)
		check(value.offset==offset and value.guide==1.0,case_name+" no extra control")
	var tired:=Feel.precision_carry(offset,Vector3.ZERO,Vector3.FORWARD,offset,Vector3.ZERO,Vector3.ZERO,0.7,0.2,Vector3.RIGHT)
	var rested:=Feel.precision_carry(offset,Vector3.ZERO,Vector3.FORWARD,offset,Vector3.ZERO,Vector3.ZERO,1.3,1.0,Vector3.INF)
	check(tired.guide<rested.guide and Vector3(tired.offset).length()>Vector3(rested.offset).length(),"fatigue and pressure cannot manufacture extra control")
	Career.session={}
	Profile.current=Profile.defaults()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.restart=""
	m.on_field=true
	m.finished=false
	m.clock=8.0
	m.claim_lock=0.0
	m.user.position=Vector3(0,0,0)
	m.user.velocity=Vector3.ZERO
	m.user.facing=Vector3.FORWARD
	for p in m.players:
		if p!=m.user: p.position=Vector3(22.0,float(0.02),float(p.jersey_number)*2.1)
	m.reset_ball(Vector3(0,0.12,-0.52))
	m.ball.freeze=false
	m.carrier=m.user
	m.held_by=m.user
	m.touch_settle_left=0.0
	m.controls.clear_input()
	await physics_frame
	m.ball.linear_velocity=Vector3(0,0,-1.6)
	var before:Vector3=m.ball.position
	var contacts:int=m.user.anim_bridge.contacts
	m.update_carrier(1.0/60.0)
	check(m.ball.position==before and m.carrier==m.user and m.user.anim_bridge.contacts==contacts,"live neutral touch uses impulse without position, skill or ownership injection")
	await physics_frame
	check(m.ball.linear_velocity.z> -1.6 and m.ball.position.distance_to(before)<0.10,"real rigid-body ball decelerates locally")
	var shirt:ShaderMaterial=m.user.athlete_mesh.get_surface_override_material(1)
	check(shirt.shader.code.contains("cloth_load") and shirt.shader.code.contains("NORMAL=normalize") and shirt.shader.code.contains("dFdx(fold_height)"),"production kit uses actual dynamic surface normal")
	var pitch:ShaderMaterial=m.get_node("PitchRunoff").material_override
	check(pitch.shader.code.count("textureGrad(")==3 and pitch.get_shader_parameter("unified_pitch"),"new grass retains one continuous field and three sampler sites")
	m.queue_free()
	await process_frame
	print("PRECISION_280 %d/%d"%[checks-failures,checks])
	quit(failures)
