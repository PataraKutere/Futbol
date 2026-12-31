extends SceneTree
const Delivery=preload("res://scripts/delivery_engine.gd")
const Flight=preload("res://scripts/set_piece_target.gd")
const Landing=preload("res://scripts/landing_indicator.gd")
const Analysis=preload("res://scripts/player_match_analysis.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Pref=preload("res://scripts/control_preferences.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("INTEGRATED_DELIVERY "+label)
func touch(h,id:int,point:Vector2,pressed:bool)->void:
	var event:=InputEventScreenTouch.new()
	event.index=id
	event.position=point
	event.pressed=pressed
	h._input(event)
func run()->void:
	Career.session={}
	Profile.current={}
	var origin:=Vector3(4,0.12,-10)
	for spin in [-6.0,0.0,6.0]:
		var velocity:=Vector3(-4,7,-17)
		var dots:=Flight.forecast(origin,velocity,spin)
		var marker:=Landing.predict(origin,velocity,spin)
		var endpoint:Vector3=dots.endpoint
		check(Vector3(marker.point).distance_to(Vector3(endpoint.x,0,endpoint.z))<0.0001 and absf(float(marker.seconds)-float(dots.seconds))<0.00001,"shared trajectory and landing time")
		var crossing:=Delivery.airborne_plane(origin,velocity,spin,-15.0,0.1)
		check(crossing.is_finite() and absf(crossing.z+15.0)<0.0001 and crossing.y>1.0,"airborne keeper plane uses actual crossing")
	var curl_left:=Delivery.airborne_plane(origin,Vector3(0,7,-20),-6.0,-18.0,0.1)
	var curl_right:=Delivery.airborne_plane(origin,Vector3(0,7,-20),6.0,-18.0,0.1)
	check(curl_left.x>curl_right.x+0.2,"opposite physical spin separates keeper interception")
	var edge:=Delivery.bounded_ray(Vector3(30,0,48),Vector3(1,0,0.4),20,33,51)
	check(absf(edge.x-33.0)<0.001 and absf(edge.z-49.2)<0.001,"boundary shortens ray without turning it")
	var data:=Analysis.fresh()
	data.pass_attempts=8
	data.pass_completed=3
	for i in range(3): data.passes.append({"result":"intercepted"})
	var advice:PackedStringArray=Analysis.coach_lines(data,{},"",0,false)
	check("Pas isabeti: 38% (3/8)." in advice and "Rakip paslarını kesti: daha açık koridor veya destek pası dene." in advice,"coach responds to measured outcomes")
	var state:=Career.fresh()
	check(state.save_version==3 and state.matches==0,"career schema and defaults untouched")
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.reset_ball(Vector3(0,0.12,0))
	m.restart=""
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.on_field=true
	for p in m.players:
		p.position=Vector3(28.0 if p.team==0 else -28.0,0.02,40.0 if p.team==0 else -40.0)
		p.velocity=Vector3.ZERO
	m.user.position=Vector3(0,0.02,0.6)
	m.user.facing=Vector3.FORWARD
	m.carrier=m.user
	m.held_by=m.user
	var h=m.controls
	h.clear_input()
	h.mode=0
	m.live_camera_changed()
	var stick:Vector2=h.analog_center()
	var button:Vector2=h.btns["PAS"]*h.size
	touch(h,11,stick,true)
	touch(h,12,button,true)
	h.axis=Vector2.RIGHT
	var intended:Vector3=h.camera_pitch_axis(Vector2.RIGHT)
	touch(h,11,stick,false)
	h.mode=1
	m.live_camera_changed()
	# A camera change between simultaneous finger releases must not rotate the pass.
	touch(h,12,button,false)
	check(h.actions==["PAS"] and h.kick_heading(0).dot(intended)>0.999,"same gesture retains original world direction across camera switch")
	h.clear_actions()
	touch(h,13,stick,true)
	touch(h,14,button,true)
	h.axis=Vector2.RIGHT
	touch(h,13,stick,false)
	h.pass_release_us=Time.get_ticks_usec()-200000
	touch(h,14,button,false)
	check(h.actions==["PAS"] and h.kick_heading(0)==Vector3.ZERO,"old released stick cannot steer a later pass")
	h.clear_actions()
	var receiver:CharacterBody3D=m.players[3]
	receiver.position=Vector3(0,0.02,-15)
	receiver.velocity=Vector3.RIGHT*2
	m.queue_user_kick("LOB",Vector3.FORWARD,0.5)
	check(not m.pending_kick.is_empty() and m.pending_kick.receiver==receiver and bool(m.pending_kick.get("lob_route",false)),"lob selects and locks one receiver")
	if not m.pending_kick.is_empty():
		receiver.position.x+=0.5
		for i in range(5): m.advance_kick_windup()
		await physics_frame
		check(m.carrier==null and m.intended_receiver==receiver and m.aerial_route_active,"lob release preserves receiver without assigning possession")
		var landing:Vector3=m.route_receive_target
		check(landing.is_finite() and landing.x>0.5 and landing.z< -12.0 and m.route_receive_remaining>0.5,"lob targets live moving receiver using actual flight")
		check(m.last_pass_intent.has("launch_target") and m.last_pass_intent.chosen_id==m.players.find(receiver),"diagnostic names receiver and release ray")
		var gap:=INF
		for i in range(180):
			await physics_frame
			gap=minf(gap,m.flat(m.ball.position-landing).length())
			if m.ball.position.y<0.18 and i>10: break
		check(gap<1.0,"real lob lands near measured route")
		# At first grounded contact a route lock does not grant ownership
		# from the old 1.48 m broad body radius.
		m.touch_delay=0.0
		receiver.velocity=Vector3.ZERO
		receiver.position=m.flat(m.ball.position)+Vector3(1.36,0.02,0)
		receiver.facing=Vector3.LEFT
		m.update_carrier(1.0/60.0)
		check(m.carrier==null,"landed lob cannot be collected outside real boot reach")
		receiver.position=m.flat(m.ball.position)+Vector3(0.56,0.02,0)
		m.update_carrier(1.0/60.0)
		check(m.carrier==receiver and not m.pass_awaited,"nearby actual boot contact completes lob")
		m.landing_indicator.show_receive(Vector3(4,0,-8),0.5)
		check(m.landing_indicator.visible and m.landing_indicator.position.is_equal_approx(Vector3(4,0.045,-8)),"existing mesh displays actual ground destination")
		m.reset_ball(Vector3.ZERO)
		check(not m.route_receive_target.is_finite() and m.queued_direction==Vector3.ZERO,"restart clears route and buffered vector")
	m.queue_free()
	await process_frame
	print("INTEGRATED_DELIVERY %d/%d"%[checks-failures,checks])
	quit(1 if failures else 0)
