extends RefCounted
## Human-like test driver: interacts with the rendered controls and field
## via actual viewport mouse/touch, never changes ball or actor transforms.
var tree:SceneTree
func _init(t:SceneTree)->void: tree=t
func mouse(p:Vector2,pressed:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=p
	e.global_position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=pressed
	tree.root.push_input(e,true)
func touch(id:int,p:Vector2,pressed:bool)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=p
	e.pressed=pressed
	tree.root.push_input(e,true)
func drag(id:int,p:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=p
	tree.root.push_input(e,true)
func click(b:Control)->void:
	var p:=b.get_global_rect().get_center()
	mouse(p,true)
	await tree.process_frame
	mouse(p,false)
	await tree.process_frame
func wait_ready(d:Node)->void:
	for i in range(160):
		if not d.pass_button.disabled: return
		await tree.physics_frame
func wait_attempt(d:Node,n:int)->bool:
	for i in range(700):
		if d.attempts>=n: return d.attempts==n
		await tree.physics_frame
	return false
func aim(d:Node,at:Vector3)->void:
	var p:Vector2=d.camera.unproject_position(at)
	touch(29,p,true)
	touch(29,p,false)
func delivery(d:Node,success:bool,keeper_save:bool=false)->Dictionary:
	await wait_ready(d)
	for i in 3: await tree.process_frame
	var n:int=d.attempts
	var button_position:Vector2=d.pass_button.get_global_rect().get_center()
	var opponent_start:Vector3=d.receiver.position if d.mode=="pass" else d.keeper.position
	touch(22,button_position,true)
	for i in range(39): await tree.physics_frame
	var held_charge:float=d.charge
	var opponent_delta:float=opponent_start.distance_to(d.receiver.position if d.mode=="pass" else d.keeper.position)
	var at:Vector3
	if d.mode=="pass":
		var r:Vector3=d.receiver.position
		var vx:float=d.receiver.velocity.x
		# A human can see foot speed and run lane. Lead the runner, not
		# its current position. Aim still comes from a real field tap.
		var lead_time:=0.62+maxf(0.0,absf(r.z)-7.0)*0.10
		var lead:=r.x+vx*lead_time
		if lead>3.75: lead=7.5-lead
		if lead< -3.75: lead=-7.5-lead
		at=Vector3(lead,0,r.z) if success else Vector3(-5.8,0,r.z)
	else:
		var keeper_future:float=d.keeper.position.x+d.keeper.velocity.x*0.55
		at=Vector3(keeper_future*absf(d.SHOT_PLANE/d.KEEPER_PLANE),0.72,d.SHOT_PLANE) if keeper_save else (Vector3(-2.7 if keeper_future>0 else 2.7,0.66 if n%2==0 else 1.38,d.SHOT_PLANE) if success else Vector3(-5.5,0.8,d.SHOT_PLANE))
	aim(d,at)
	var actual_aim:Vector3=d.aim_world
	var independent:bool=d.charging and d.charge_id==22 and d.aim_id<0
	touch(22,button_position,false)
	var launched:bool=d.flying or d.attempts>n
	var launch_state:String=d.state_label.text
	var okay:=await wait_attempt(d,n+1)
	return {"attempt":okay,"launched":launched,"launch_state":launch_state,"aim_error":actual_aim.distance_to(at),"charge":held_charge,"opponent_motion":opponent_delta,"independent":independent,"detail":d.last_station_detail.duplicate(true)}

func move(d:Node,index:int,direction_value:Vector2,first:bool)->void:
	var rect:Rect2=d.analog.get_global_rect()
	var point:=rect.get_center()+direction_value.limit_length(1.0)*minf(rect.size.x,rect.size.y)*0.39
	if first: touch(index,point,true)
	else: drag(index,point)

func movement(d:Node,success:bool)->Dictionary:
	await wait_ready(d)
	for i in 3: await tree.process_frame
	var n:int=d.attempts
	var actor_start:Vector3=d.player.position
	var ball_start:Vector3=d.ball.position if d.ball!=null else Vector3.ZERO
	await click(d.pass_button)
	var held:=false
	var sprint_now:=false
	var contact_attempted:=false
	for i in range(570):
		if d.attempts>n or d.finished: break
		var direction_value:=Vector2.ZERO
		var run:=false
		if d.mode=="sprint":
			var target:=Vector2(0,d.CUT_GATE_Z-0.25) if d.route_stage==0 else Vector2(d.exit_point().x,d.exit_point().z-0.6)
			direction_value=(target-Vector2(d.player.position.x,d.player.position.z)).normalized()
			run=d.route_stage==0 and success
		else:
			var target:Vector3=d.slalom_point(d.route_stage)
			var b:Vector3=d.ball.position
			var sign_x:=signf(target.x)
			direction_value=Vector2(target.x-b.x,target.z-0.42-b.z)
			if d.route_stage==0 and b.z>-0.72 and absf(b.x)<1.1:
				direction_value=Vector2(sign_x,-0.42)

			direction_value=direction_value.normalized()*(0.74 if d.route_stage==1 and b.z>-4.4 else 1.0)
			if not success: direction_value=Vector2(0,-1)
		move(d,17,direction_value,not held)
		held=true
		if d.mode=="sprint" and run!=sprint_now:
			var p:Vector2=d.sprint_button.get_global_rect().get_center()
			touch(19,p,true)
			touch(19,p,false)
			sprint_now=run
		if d.mode=="dribble" and success and d.skill_contacts==0 and not d.skill_button.disabled and d.skill_move.is_empty():
			var p:Vector2=d.skill_button.get_global_rect().get_center()
			touch(19,p,true)
			touch(19,p,false)
			contact_attempted=true
		await tree.physics_frame
	if held: touch(17,Vector2.ZERO,false)
	return {"attempt":d.attempts==n+1,"detail":d.last_station_detail.duplicate(true),"contact_attempted":contact_attempted,"player_travel":actor_start.distance_to(d.player.position),"ball_travel":ball_start.distance_to(d.ball.position) if d.ball!=null else 0.0}
