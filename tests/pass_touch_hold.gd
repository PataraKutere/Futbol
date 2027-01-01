extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PASS_TOUCH_HOLD ",label)
	else:
		failures+=1
		push_error("FAIL PASS_TOUCH_HOLD "+label)
func touch(h,id:int,pos:Vector2,pressed:bool,canceled:bool=false)->void:
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=pressed
	e.canceled=canceled
	h._input(e)
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var h=m.controls
	m.restart=""
	m.carrier=m.user
	h.clear_actions()
	var p:Vector2=h.btns["PAS"]*h.size
	var shot:Vector2=h.btns["ŞUT"]*h.size
	var stick:Vector2=h.analog_center()
	var layout_before:Dictionary=h.btns.duplicate(true)
	touch(h,11,p,true)
	check(h.pass_finger==11 and h.actions.is_empty(),"PAS press starts pending hold without physical command")
	h._process(0.12)
	check(h.held_pass_action()=="PAS" and h.actions.is_empty(),"short hold still queues nothing")
	touch(h,11,p,false)
	check(h.actions==["PAS"] and h.pass_finger==-1,"short release queues one normal PAS")
	touch(h,11,p,false)
	check(h.actions==["PAS"],"duplicate release cannot fire twice")
	h.clear_actions()
	touch(h,12,p,true)
	h._process(0.35)
	check(h.held_pass_action()=="SERT PAS" and h.actions.is_empty(),"long hold labels actual driven pass, no command before release")
	touch(h,12,p,false)
	check(h.actions==["SERT PAS"] and h.pass_hold==0.0,"long release queues one driven pass and clears state")
	h.clear_actions()
	touch(h,112,p,true)
	h._process(0.64)
	check(h.pass_hold>0.63 and h.held_pass_action()=="SERT PAS","charge keeps growing beyond driven threshold")
	touch(h,112,p,false)
	check(h.actions==["SERT PAS"] and h.kick_power(0,"SERT PAS")>=0.79,"release preserves long-range touch power")
	h.clear_actions()
	touch(h,13,p,true)
	h._process(0.35)
	var drag:=InputEventScreenDrag.new()
	drag.index=13
	drag.position=p+Vector2(-180,0)
	drag.relative=Vector2(-180,0)
	h._input(drag)
	check(h.held_pass_action()=="İPTAL","pass dragged outside cancellation radius visibly cancels")
	touch(h,13,p,false)
	check(h.actions.is_empty(),"canceled drag never passes even if released back inside")
	touch(h,26,p,true)
	touch(h,26,p+Vector2(-180,0),false)
	check(h.actions.is_empty(),"out-of-range release cancels even if the OS coalesced drag events")
	touch(h,14,p,true)
	h._process(0.35)
	touch(h,14,p,false,true)
	check(h.pass_finger==-1 and h.actions.is_empty(),"OS cancellation sends no command")
	touch(h,15,p,true)
	h._process(0.35)
	m.carrier=m.players[11]
	touch(h,15,p,false)
	check(h.actions.is_empty() and h.pass_finger==-1,"opponent turnover quarantines held pass before release")
	touch(h,16,p,true)
	check(h.pressing() and h.actions.is_empty(),"defensive PAS position remains hold BASKI")
	touch(h,16,p,false)
	check(not h.pressing() and h.actions.is_empty(),"pressure release cannot become attack pass")
	m.carrier=m.players[1]
	touch(h,17,p,true)
	h._process(0.5)
	check(h.held_pass_action()=="İSTE" and h.actions.is_empty(),"teammate possession retains request label even on long hold")
	touch(h,17,p,false)
	check(h.actions==["PAS"],"teammate request uses existing normal action")
	h.clear_actions()
	m.carrier=m.user
	touch(h,18,p,true)
	m.carrier=m.players[1]
	touch(h,18,p,false)
	check(h.actions.is_empty(),"own-ball hold cannot transform into teammate request")
	m.carrier=m.user
	touch(h,19,p,true)
	h._process(0.4)
	m.stop_play("Korner",0,Vector3(33.4,0,-51.5))
	touch(h,19,p,false)
	check(h.actions.is_empty() and h.pass_finger==-1,"set-piece entry clears pending pass")
	m.restart=""
	m.carrier=m.user
	touch(h,20,p,true)
	h._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	touch(h,20,p,false)
	h._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(h.actions.is_empty() and h.pass_finger==-1,"focus loss cancels held pass")
	touch(h,21,stick,true)
	touch(h,22,p,true)
	touch(h,23,shot,true)
	h._process(0.4)
	check(h.stick_id==21 and h.pass_finger==22 and h.shot_finger==-1,"joystick concurrent, second kick touch rejected")
	touch(h,23,shot,false)
	touch(h,22,p,false)
	touch(h,21,stick,false)
	check(h.actions==["SERT PAS"] and h.stick_id==-1,"multi-touch reliably emits only pending kick")
	h.clear_actions()
	# Last joystick sample survives a same-frame stick lift before PAS.
	touch(h,31,stick,true)
	touch(h,32,p,true)
	h.axis=Vector2.RIGHT
	touch(h,31,stick,false)
	touch(h,32,p,false)
	check(h.actions==["PAS"] and h.kick_input_captured and h.kick_input_axis.x>0.9,"same-frame joystick release preserves direction")
	h.clear_actions()
	var key:=InputEventKey.new()
	key.keycode=KEY_E
	key.pressed=true
	h._input(key)
	check(h.actions==["PAS"],"legacy keyboard PAS remains immediate")
	h.clear_actions()
	h.toggle_telemetry()
	touch(h,24,p,true)
	h._process(0.35)
	check(h.device_probe.pending_actions.is_empty(),"touch latency probe records no pending action before actual release")
	touch(h,24,p,false)
	check(h.actions==["SERT PAS"] and h.device_probe.pending_actions.size()==1,"real release registers driven action for existing telemetry")
	h.toggle_telemetry()
	check(h.btns==layout_before,"virtual button layout unchanged")
	h.clear_actions()
	touch(h,25,p,true)
	m.finished=true
	touch(h,25,p,false)
	check(h.actions.is_empty() and h.pass_finger==-1,"full-time cancels pending pass before release")
	m.queue_free()
	await process_frame
	print("PASS_TOUCH_HOLD %d/%d passed"%[checks-failures,checks])
	quit(failures)
