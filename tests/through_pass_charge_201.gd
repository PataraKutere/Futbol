extends SceneTree
const Pref=preload("res://scripts/control_preferences.gd")
var m
var h
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("THROUGH_CHARGE_201 "+label)
func touch(id:int,where:Vector2,pressed:bool,cancelled:bool=false)->void:
	var event:=InputEventScreenTouch.new()
	event.index=id
	event.position=where
	event.pressed=pressed
	event.canceled=cancelled
	h._input(event)
func reset()->void:
	m.set_physics_process(false)
	m.reset_ball(Vector3(0,0.12,0))
	m.restart=""
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.finished=false
	m.on_field=true
	for i in m.players.size():
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(26.0 if i%2==0 else -26.0,0.02,-39.0 if p.team==1 else 31.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.user.position=Vector3(0,0.02,0.6)
	m.user.facing=Vector3.FORWARD
	m.user.stamina=1.0
	m.user.identity["pass"]=60
	m.players[3].position=Vector3(0,0.02,-18)
	m.players[3].facing=Vector3.FORWARD
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=0.75
	h.clear_input()
	h.axis=Vector2.UP
	m.controls.mode=0
	m.camera.position=Vector3(0,13,18)
	m.camera.look_at(Vector3.ZERO)
	await physics_frame
func release_at(hold_seconds:float)->Dictionary:
	await reset()
	var before:int=m.match_passes[0]
	var here:Vector2=h.btns["ARA PAS"]*h.size
	touch(45,here,true)
	check(h.actions.is_empty() and h.pass_finger==45,"through press waits, no premature kick")
	h._process(hold_seconds)
	var bar:Dictionary=h.live_charge()
	check(bar.get("caption","")=="Ara Pas" and float(bar.get("charge",0.0))>=0.2,"through pass displays real power under player")
	touch(45,here,false)
	check(h.actions==["ARA PAS"] and h.live_charge().is_empty(),"one release dispatch, power bar disappears")
	var power:float=h.kick_power(0,"ARA PAS")
	touch(45,here,false)
	check(h.actions.size()==1,"duplicate release cannot fire twice")
	m.set_physics_process(true)
	for i in range(20):
		await physics_frame
		await process_frame
		if m.match_passes[0]>before: break
	m.set_physics_process(false)
	await physics_frame
	var speed:float=m.flat(m.ball.linear_velocity).length()
	var selected:int=int(m.last_pass_intent.get("chosen_id",-1))
	check(m.match_passes[0]==before+1 and speed>6.0 and m.carrier==null,"real timed physical pass, not only a UI action")
	check(m.flat(m.ball.linear_velocity).normalized().dot(Vector3.FORWARD)>0.98,"manual world direction stays locked")
	print("THROUGH_POWER ",power," speed=",speed," receiver=",selected)
	return {"power":power,"speed":speed,"selected":selected}
func run()->void:
	var previous:=Pref.get_assist("pass")
	Pref.set_assist("pass",Pref.ASSIST_AUTO)
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	h=m.controls
	var soft:=await release_at(0.06)
	var strong:=await release_at(0.78)
	check(soft.selected==strong.selected and soft.selected==3,"same intended teammate for both physical releases")
	check(soft.power<=0.25 and strong.power>=0.95 and strong.speed>soft.speed+1.5,"strong hold produces measurably faster through pass")
	await reset()
	var here:Vector2=h.btns["ARA PAS"]*h.size
	touch(47,here,true)
	h._process(0.45)
	touch(47,here+Vector2(0,-200),false)
	check(h.actions.is_empty(),"out of range cancels without kick")
	touch(48,here,true)
	h._process(0.4)
	touch(48,here,false,true)
	check(h.actions.is_empty(),"OS cancellation dispatches no kick")
	touch(49,here,true)
	m.carrier=m.players[11]
	touch(49,here,false)
	check(h.actions.is_empty(),"opponent possession cancels queued through")
	m.carrier=m.players[3]
	touch(50,here,true)
	check(h.actions==["ARA PAS"] and h.pass_finger==-1,"off-ball run request remains immediate")
	touch(50,here,false)
	check(h.actions.size()==1,"request release does not double dispatch")
	Pref.set_assist("pass",previous)
	m.queue_free()
	await process_frame
	print("THROUGH_CHARGE_201 %d/%d passed"%[checks-failures,checks])
	quit(failures)
