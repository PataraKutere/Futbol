extends SceneTree
const Delivery=preload("res://scripts/delivery_engine.gd")
const Flight=preload("res://scripts/set_piece_target.gd")
const Football=preload("res://scripts/football.gd")
const Touch=preload("res://scripts/first_touch_balance.gd")
const Tactical=preload("res://scripts/team_tactical_ai.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
const Locomotion=preload("res://scripts/player_locomotion.gd")
const Visual=preload("res://scripts/athlete_visuals.gd")
const Keeper=preload("res://scripts/keeper_balance.gd")
const Discipline=preload("res://scripts/match_discipline.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Preferences=preload("res://scripts/control_preferences.gd")
var checks:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error("DELIVERY_0300 "+label)
func run()->void:
	Career.session={}
	Profile.current={}
	check(Delivery.charge_range(0.2)<Delivery.charge_range(0.8),"range grows with charge")
	check(Delivery.target_cost(Vector3.ZERO,Vector3(0,0,-8),Vector3.FORWARD,0.2)<Delivery.target_cost(Vector3.ZERO,Vector3(0,0,-24),Vector3.FORWARD,0.2),"tap favours near recipient")
	check(Delivery.target_cost(Vector3.ZERO,Vector3(0,0,-24),Vector3.FORWARD,0.9)<Delivery.target_cost(Vector3.ZERO,Vector3(0,0,-8),Vector3.FORWARD,0.9),"hold favours far recipient")
	check(Delivery.planar_step(Vector3.FORWARD*20,false,6,1.0/60.0).x<0.0,"signed physical curve")
	check(Delivery.ray_distance_to_goal(Vector3(12,0,-30),Vector3(-0.6,0,-0.8),-1.0)>22.5,"oblique shot uses goal-plane distance")
	var flight_time:=Delivery.air_seconds(20.0,22.0)
	check(absf(Delivery.launch_for_distance(20.0,flight_time)-22.0)<0.001,"air time and launch are inverse")
	check(Delivery.loft_for_height(1.0,flight_time)>0.0,"physical loft reaches specified height")
	# A descending ball just above the turf must use the fractional landing time.
	var landing:=Flight.forecast(Vector3(0,Football.RADIUS+0.06,0),Vector3(0,-5,-10),0.0)
	check(float(landing.seconds)>0.0 and float(landing.seconds)<1.0/60.0,"fractional aerial landing time")
	check(absf(Vector3(landing.endpoint).y-Football.RADIUS)<0.0001,"landing point on ball radius")
	var times:PackedFloat32Array=landing.sample_times
	check(times.size()==landing.points.size() and absf(times[-1]-float(landing.seconds))<0.00001,"flight sample timestamps align")
	check(is_equal_approx(Touch.reach_gap(Vector3.ZERO,Vector3(0.5,0,0),Vector3.ZERO,1.0/60.0,1.1),0.5),"stationary ball contact gap")
	check(is_equal_approx(Touch.approach_distance(Vector3.RIGHT,Vector3.RIGHT*2,5.0,0.0,0.5),1.0),"zero acceleration approach")
	check(is_equal_approx(Touch.rolling_travel(5.0,0.0,2.0),10.0),"zero drag preserves rolling travel")
	check(is_equal_approx(Touch.travel_distance(10.0,4.0,1.0,0.2,0.0,0.0,Football.RADIUS),2.0),"zero air drag preserves airborne travel")
	check(Touch.travel_distance(10.0,4.0,1.0,-0.2,1.0,0.01,Football.RADIUS)==0.0,"negative prediction time cannot move ball")
	var near:=Tactical.lane_projection(Vector3.ZERO,Vector3(0,0,-24),Vector3(2,0,-4),Vector3.LEFT*4)
	var far:=Tactical.lane_projection(Vector3.ZERO,Vector3(0,0,-24),Vector3(2,0,-16),Vector3.LEFT*4)
	check(far.x<near.x,"distant lane anticipates more opponent movement")
	check(Tactical.lane_projection(Vector3.ZERO,Vector3.ZERO,Vector3.RIGHT,Vector3.LEFT)==Vector3.RIGHT,"degenerate tactical lane")
	var marked:=Tactical.marking_projection(Vector3(0,0,-5),Vector3.FORWARD*5,Vector3.ZERO)
	check(marked.z< -5.0 and marked.z>= -7.75,"marking anticipates moving opponent within bounded horizon")
	check(Tactical.marking_projection(Vector3(33,0,-51),Vector3(8,0,-8),Vector3.ZERO)==Vector3(33.5,0,-51.5),"marking prediction stays on pitch")
	var npc_faces:Dictionary={}
	var npc_hair:Dictionary={}
	for team in range(2):
		for number in range(1,12):
			npc_faces[Visual.ai_face(number,team)]=true
			npc_hair[Visual.ai_hair(number,team)]=true
	check(npc_faces.size()==3 and not npc_faces.has(3),"NPCs retain shared body geometry")
	check(npc_hair.size()==4 and npc_hair.has(3),"NPC scalp budget retains three meshes and bald style")
	var gait_forward:=Locomotion.new()
	var gait_reverse:=Locomotion.new()
	gait_forward.update(1.0/60.0,3.0,Vector2.RIGHT,0.0,1.0)
	gait_reverse.update(1.0/60.0,3.0,Vector2.LEFT,0.0,1.0)
	check(gait_reverse.cadence>gait_forward.cadence,"backpedal takes quicker steps")
	check(gait_reverse.half_stride<=gait_forward.half_stride+0.00001,"backpedal does not overextend stance")
	check(Career.rating({"seconds":60,"pass_attempts":1,"pass_completed":8},"ST",0)==Career.rating({"seconds":60,"pass_attempts":1,"pass_completed":1},"ST",0),"career rating bounds completed passes")
	var prior_speed:=gait_forward.last_speed
	var prior_velocity:=gait_forward.previous_local_velocity
	gait_forward.update(0.0,8.0,Vector2.LEFT,0.0,1.0)
	check(gait_forward.last_speed==prior_speed and gait_forward.previous_local_velocity==prior_velocity,"zero-time refresh preserves motion history")
	var bridge:=Bridge.new()
	bridge.begin_windup(Bridge.Action.PASS,12,0.35,0.5)
	for i in range(10): bridge.advance_windup()
	check(not bridge.trigger(Bridge.Action.RECEIVE,0.2),"lower priority cannot cancel pending kick")
	for i in range(2): bridge.advance_windup()
	check(bridge.contact() and not bridge.interruptible(),"recovery lock begins at physical contact")
	for i in range(8): bridge.update(1.0/60.0,0.0,0.0)
	check(bridge.interruptible(),"recovery lock expires after follow through")
	var soft_save:=Keeper.save_response(Vector3(0,0.7,-50),Vector3(0,-1,-8),Vector3(0,0.7,-52.5),1.0,Vector3(0,0,-50),Vector3.ZERO,0.1,true)
	var hard_save:=Keeper.save_response(Vector3(0,0.7,-50),Vector3(0,-15,-8),Vector3(0,0.7,-52.5),1.0,Vector3(0,0,-50),Vector3.ZERO,0.1,true)
	check(bool(soft_save.secured),"keeper secures aligned gentle ball")
	check(not bool(hard_save.secured),"keeper cannot secure high energy descending ball")
	check(Vector3(hard_save.velocity).length()<=Vector3(0,-15,-8).length()*0.62,"keeper deflection respects energy cap")
	var growth_state:=Career.fresh()
	Profile.current={"shot":99,"pass":60,"defense":60,"stamina":60}
	var growth_events:Dictionary={"shots":4,"on_target":4,"xg":2.0,"pass_attempts":8,"pass_completed":8,"key_passes":2,"pressured_passes":4,"pressured_completed":4}
	for i in range(Career.GROWTH_MATCHES): Career.evaluate_growth(growth_state,growth_events,"ST")
	check(int(growth_state.training.get("pass",0))==1 and int(growth_state.training.get("shot",0))==0,"capped skill cannot block eligible career growth")
	Profile.current={}
	var invalid_sample:=Career.development_sample({"shots":0,"xg":2.0,"pass_attempts":4,"pass_completed":0,"key_passes":5,"fouls":-4},"ST")
	check(float(invalid_sample.shot)==0.0 and float(invalid_sample.pass)==0.0 and float(invalid_sample.defense)==0.0,"career development requires actual events")
	check(Discipline.classify("late_slide",0.4,1.0,8.0,6.0,-0.8,false,true)==Discipline.RED,"valid severe contact remains red")
	check(Discipline.classify("late_slide",-0.4,1.0,8.0,6.0,-0.8,false,true)==Discipline.NONE,"invalid contact geometry cannot book player")
	var m=load("res://main.tscn").instantiate()
	var near_lead:Vector3=m.camera_tracking_lead(Vector3(0,0,-2),Vector3.ZERO,Vector3.FORWARD*20,Vector3.ZERO,true)
	var far_lead:Vector3=m.camera_tracking_lead(Vector3(0,0,-20),Vector3.ZERO,Vector3.FORWARD*20,Vector3.ZERO,true)
	check(near_lead==Vector3(0,0,-2) and is_equal_approx(far_lead.z,-22.0),"camera anticipation fades near player and remains bounded")
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.reset_ball(Vector3(0,0.12,-30))
	m.restart=""
	m.ball.freeze=false
	m.cooldown=0
	m.touch_delay=0
	m.on_field=true
	m.carrier=m.user
	m.user.position=Vector3(0,0.02,-29.4)
	m.user.facing=Vector3.FORWARD
	var receiver:CharacterBody3D=m.players[3]
	receiver.position=Vector3(0,0.02,-40)
	receiver.velocity=Vector3.RIGHT*2.0
	var a:Dictionary=m.pass_intercept_plan(m.user,receiver,false,false,0.2)
	var b:Dictionary=m.pass_intercept_plan(m.user,receiver,false,false,0.9)
	check(float(b.speed)>float(a.speed),"charge changes physical solver speed")
	check(Vector3(a.point).x>Vector3(b.point).x,"slower ball leads moving recipient further")
	m.controls.pass_power=1.0
	m.controls.append_touch_action("ARA PAS",0)
	check(is_equal_approx(m.controls.kick_power(0,"ARA PAS"),0.5),"instant through pass cannot inherit prior held power")
	m.controls.clear_actions()
	check(m.controls.kick_power_actions.is_empty(),"action clear resets charge snapshot")
	Preferences.set_assist("shot",0)
	m.queue_user_kick("ŞUT",Vector3.FORWARD,0.55)
	check(not m.pending_kick.is_empty() and m.pending_kick.has("release_ray"),"unassisted shot captures fixed world ray")
	if not m.pending_kick.is_empty():
		var ray:Vector3=m.pending_kick.release_ray
		m.ball.position.x+=0.18
		for j in range(6): m.advance_kick_windup()
		await physics_frame
		check(m.flat(m.ball.linear_velocity).normalized().dot(ray)>0.999,"actual unassisted shot stays on ray after windup movement")
	m.queue_free()
	await process_frame
	print("DELIVERY_0300 %d/%d"%[checks-failed,checks])
	quit(1 if failed else 0)
