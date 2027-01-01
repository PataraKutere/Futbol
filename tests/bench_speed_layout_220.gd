extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
var total:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,text:String)->void:
	total+=1
	if ok: print("PASS BENCH_SPEED_LAYOUT ",text)
	else:
		failed+=1
		push_error("FAIL BENCH_SPEED_LAYOUT "+text)
func click(at:Vector2)->void:
	var move:=InputEventMouseMotion.new()
	move.position=at
	move.global_position=at
	root.push_input(move,true)
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=at
	event.global_position=at
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)
	await process_frame
func run()->void:
	Profile.current=Profile.defaults()
	Career.current=Career.fresh()
	Career.current.stage="professional"
	Career.current.club="liman"
	Career.current.league=League.fresh("liman")
	Career.current.trust=50
	Career.session={}
	check(Career.begin(),"real bench career fixture")
	Career.session.kind="bench"
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	var hud=m.controls
	var button:Button=m.speed_button
	check(not m.on_field and button.visible and button.name=="BenchSpeed","actual spectator button")
	for extent in [Vector2(1280,576),Vector2(1024,576),Vector2(960,540)]:
		hud.size=extent
		hud.update_safe_padding(Vector3(44,23,17))
		hud.layout()
		var r:=Rect2(button.position,button.size)
		var wanted:Rect2=hud.bench_speed_rect()
		var profile:Rect2=hud.profile_rect()
		var badge:=Rect2(profile.position+Vector2(0,80)*hud.top_scale,Vector2(139,33)*hud.top_scale)
		var care:Rect2=hud.career_status_rect()
		var safe:=Rect2(Vector2(hud.inset,hud.safe_top),extent-Vector2(hud.inset*2,hud.safe_top+hud.safe_bottom))
		check(r.is_equal_approx(wanted) and not r.intersects(profile) and not r.intersects(badge) and not r.intersects(care),"responsive actual speed rectangle below profile, status badge and career card %s"%str(extent))
		check(safe.encloses(r) and r.size.y>=48.0 and r.size.x>=184.0,"safe-area clipped neither touch target nor label %s"%str(extent))
	hud.size=root.get_visible_rect().size
	hud.layout()
	await click(button.get_global_rect().get_center())
	check(m.rate==2 and Engine.time_scale==2,"actual GUI click selects 2x")
	await click(button.get_global_rect().get_center())
	check(m.rate==4 and Engine.time_scale==4,"actual GUI click selects 4x")
	await click(button.get_global_rect().get_center())
	check(m.rate==1 and Engine.time_scale==1,"actual GUI click returns to 1x")
	m.enter_from_bench()
	check(not button.visible and m.on_field and Engine.time_scale==1,"substitution hides control, returns true normal pace")
	m.queue_free()
	await process_frame
	Career.session={}
	print("BENCH_SPEED_LAYOUT_220 %d/%d"%[total-failed,total])
	quit(failed)
