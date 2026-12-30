extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var h
var failures:=0
var checks:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS CHASE_0145 ",label)
	else:
		failures+=1
		push_error("CHASE_0145 "+label)
func setup()->void:
	m.restart=""
	m.finished=false
	m.on_field=true
	m.ball.freeze=false
	h.clear_input()
	m.reset_ball(Vector3(0,0.12,-7))
	m.claim_lock=0.0
	m.touch_delay=0.0
	m.cooldown=0.0
	m.held_time=0.0
	m.flagged.clear()
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-31.0+float(i%11)*5.8,0.02,42.0 if i<11 else 49.0)
		p.velocity=Vector3.ZERO
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.stamina=1.0
	m.user.position=Vector3(0,0.02,0)
	m.user.facing=Vector3.FORWARD
	m.carrier=null
func pointer(id:int,where:Vector2,pressed:bool,cancelled:=false)->void:
	var event:=InputEventScreenTouch.new()
	event.index=id
	event.position=where
	event.pressed=pressed
	event.canceled=cancelled
	h._input(event)
func drag(id:int,where:Vector2)->void:
	var event:=InputEventScreenDrag.new()
	event.index=id
	event.position=where
	h._input(event)
func layout_valid()->bool:
	var r:Rect2=h.chase_button
	if r.position.x<h.inset or r.end.x>h.size.x-h.inset or r.position.y<h.safe_top or r.end.y>h.size.y-h.safe_bottom: return false
	if r.intersects(h.radar_rect()): return false
	for key in h.btns:
		var c:Vector2=h.btns[key]*h.size
		var d:=c-Vector2(clampf(c.x,r.position.x,r.end.x),clampf(c.y,r.position.y,r.end.y))
		if d.length() < h.button_radius(key)*1.16: return false
	return true
func run()->void:
	Career.session={}
	Profile.current=Profile.defaults()
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	h=m.controls
	for viewport in [Vector2(1280,576),Vector2(1280,720),Vector2(960,540),Vector2(1920,864)]:
		h.size=viewport
		h.inset=42.0
		h.safe_top=18.0
		h.safe_bottom=16.0
		for scale in [0.85,1.0,1.15]:
			h.button_scale=scale
			h.layout()
			check(layout_valid(),"safe dedicated button, no overlap with actual action circles "+str([viewport,scale]))
	h.size=Vector2(1280,576)
	h.button_scale=1.0
	h.layout()
	setup()
	var center:Vector2=h.chase_button.get_center()
	var mate:CharacterBody3D=m.players[1] if m.players[1]!=m.user else m.players[2]
	var opponent:CharacterBody3D=m.players[11]
	m.carrier=m.user
	pointer(1,center,true)
	check(not h.chasing_ball() and h.actions.is_empty() and not h.fingers.has(1),"personal ownership disables dedicated button")
	pointer(1,center,false)
	mate.position=Vector3(0,0.02,-7.5)
	m.ball.position=Vector3(0,0.12,-7.0)
	m.carrier=mate
	pointer(2,center,true)
	check(h.chasing_ball() and h.actions.is_empty() and m.chase_direction(Vector3.ZERO).z< -0.9,"team owner: dedicated button pursues actual ball")
	check(h.action_for("ORTA")=="ORTA İSTE","separate cross request remains")
	opponent.position=Vector3(0,0.02,-7.5)
	m.carrier=opponent
	check(h.chasing_ball() and h.actions.is_empty() and m.chase_direction(Vector3.ZERO).z< -0.9,"turnover keeps held chase active, no defense action")
	check(not h.pressing() and h.action_for("ARA PAS")=="KAY" and h.action_for("ŞUT")=="MÜDAHALE" and h.action_for("PAS")=="BASKI","genuine defensive action circles retained")
	var stick:Vector2=h.analog_center()
	pointer(3,stick,true)
	drag(3,stick+Vector2(72,0))
	var manual:Vector3=h.camera_pitch_axis(h.movement())
	check(h.chasing_ball() and manual.length()>0.9 and m.chase_direction(manual).is_equal_approx(manual),"simultaneous joystick overrides held chase")
	pointer(3,stick,false)
	check(h.chasing_ball() and m.chase_direction(Vector3.ZERO).z< -0.9,"neutral joystick resumes held pursuit")
	pointer(4,h.btns["DEPAR"]*h.size,true)
	check(h.sprint and h.chasing_ball(),"independent sprint touch with held chase")
	pointer(4,h.btns["DEPAR"]*h.size,false)
	m.carrier=null
	check(h.chasing_ball() and not h.circle_button_enabled("ORTA") and h.action_at(h.btns["ORTA"]*h.size)=="","loose ball: single active chase, no old duplicate ORTA chase")
	pointer(2,center,false)
	check(not h.chasing_ball() and h.actions.is_empty(),"held release stops without kick or tackle")
	pointer(5,center,true)
	m.carrier=m.user
	check(not h.chasing_ball() and h.blocked_touch_ids.has(5),"gain personally held ball quarantines previous touch")
	m.carrier=mate
	check(not h.chasing_ball(),"ownership lost again does not re-arm stale touch")
	pointer(5,center,false)
	pointer(5,center,true)
	check(h.chasing_ball(),"new touch works after release")
	pointer(5,center,false,true)
	check(not h.chasing_ball() and h.actions.is_empty(),"real canceled touch stops immediately")
	pointer(6,center,true)
	drag(6,center+Vector2(-200,0))
	check(not h.chasing_ball() and h.blocked_touch_ids.has(6),"drag outside cancels held chase")
	drag(6,center)
	check(not h.chasing_ball(),"dragging back does not re-arm until new touch")
	pointer(6,center,false)
	pointer(7,center,true)
	m.stop_play("Korner",0,Vector3(33.4,0,-51.5))
	check(not h.chasing_ball(),"restart stops chase and quarantines normal mode")
	pointer(7,center,false)
	check(h.actions.is_empty() and not m.piece_fire,"old release cannot fire a set piece")
	setup()
	m.carrier=opponent
	opponent.position=Vector3(0,0.02,-7.5)
	m.ball.position=Vector3(0,0.12,-7.0)
	m.ball.linear_velocity=Vector3.ZERO
	pointer(8,center,true)
	var before:Vector3=m.user.position
	var min_gap:=99.0
	var retained:=true
	var no_tackle:=true
	for i in range(150):
		await physics_frame
		m.user.drive(m.chase_direction(Vector3.ZERO),h.chasing_ball(),DT)
		m.update_carrier(DT)
		min_gap=minf(min_gap,m.flat(m.user.position-m.ball.position).length())
		retained=retained and m.carrier==opponent
		no_tackle=no_tackle and m.user.slide_time<=0.0 and m.user.tackle_time<=0.0
	check(before.distance_to(m.user.position)>4.0 and min_gap<1.3 and min_gap>0.48,"real held opponent chase runs to safe standoff %.3fm"%min_gap)
	check(retained and no_tackle and h.actions.is_empty(),"held chase never steals or auto-tackles opponent")
	pointer(8,center,false)
	setup()
	m.carrier=opponent
	pointer(9,h.btns["ARA PAS"]*h.size,true)
	check(h.actions==["KAY"],"real slide action remains a deliberate button press")
	pointer(9,h.btns["ARA PAS"]*h.size,false)
	h.clear_input()
	m.carrier=opponent
	pointer(10,h.btns["PAS"]*h.size,true)
	check(h.pressing() and not h.chasing_ball() and h.actions.is_empty(),"real BASKI remains distinct hold action")
	pointer(10,h.btns["PAS"]*h.size,false)
	m.queue_free()
	await process_frame
	print("CHASE_0145 ",checks-failures,"/",checks)
	quit(failures)
