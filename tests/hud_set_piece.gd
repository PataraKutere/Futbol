extends SceneTree

class PieceFixture extends "res://scripts/match.gd":
	var test_piece:=true
	var test_style:=""
	var test_contact:=Vector2.ZERO
	var test_aim:=Vector2.ZERO
	var test_power:=0.0
	var test_fires:=0
	func set_piece_active()->bool:
		return test_piece
	func set_piece_style(value:String)->void:
		test_style=value
	func set_piece_contact(value:Vector2)->void:
		test_contact=value
	func set_piece_aim(value:Vector2)->void:
		test_aim+=value
	func set_piece_power(value:float)->void:
		test_power=value
	func set_piece_fire()->void:
		test_fires+=1

var failures:=0

func check(ok:bool,label:String)->void:
	if ok: print("PASS ",label)
	else:
		push_error("FAIL "+label)
		failures+=1

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var m:=PieceFixture.new()
	root.add_child(m)
	await process_frame
	m.set_physics_process(false)
	var hud=m.controls
	hud._process(0.016)
	check(hud.piece_active(),"piece UI active on actual Control")
	var valid_icons:=true
	for tex in hud.ICONS.values():
		valid_icons=valid_icons and tex.get_size()==Vector2(128,128)
	check(valid_icons and hud.ICONS.size()==16 and hud.ICONS["TOPA KOŞ"]!=hud.ICONS["DEPAR"] and hud.ICONS["İPTAL"]!=hud.ICONS["TOPA KOŞ"] and hud.ICONS["ORTA İSTE"]==hud.ICONS["ORTA"] and hud.ICONS["ÇALIM"]!=hud.ICONS["TOPA KOŞ"] and hud.ICONS["ÇALIM"]!=hud.ICONS["PAS"],"12 original plus chase, cancel and skill 128x128 icons, one cross request alias")
	for i in range(4):
		var point:Vector2=hud.piece_style_rect(i).get_center()
		hud.touch(20+i,point,true)
		hud.touch(20+i,point,false)
		check(m.test_style==hud.SET_PIECE_STYLES[i],"select "+hud.SET_PIECE_STYLES[i])
	var contact:Vector2=hud.piece_contact_center()
	hud.touch(31,contact+Vector2(30,-30),true)
	check(m.test_contact.is_equal_approx(Vector2(.5,-.5)),"contact normalized in disk")
	hud.piece_drag(31,contact+Vector2(150,150),Vector2(120,120))
	check(is_equal_approx(m.test_contact.length(),1.0),"contact clamped to ball disk")
	hud.touch(31,contact,false)
	var aim:=Vector2(640,240)
	hud.touch(32,aim,true)
	hud.piece_drag(32,aim+Vector2(30,-12),Vector2(30,-12))
	hud.touch(32,aim,false)
	check(m.test_aim==Vector2(30,-12),"relative aim gesture delivered once")
	var fire:Vector2=hud.piece_fire_rect().get_center()
	hud.touch(33,fire,true)
	hud._process(0.5)
	check(m.test_power>=0.59 and m.test_fires==0,"hold increases power without auto fire")
	hud.touch(33,fire,false)
	check(m.test_fires==1,"release fires precisely once")
	hud.touch(33,fire,false)
	check(m.test_fires==1,"duplicate release never fires")
	hud.touch(34,fire,true)
	hud.cancel_finger(34)
	hud.touch(34,fire,false)
	check(m.test_fires==1,"OS cancellation never fires")
	m.test_piece=false
	hud._process(.016)
	hud.touch(35,hud.btns["DEPAR"]*hud.size,true)
	check(hud.sprint,"normal input restored after set piece")
	hud.touch(35,Vector2.ZERO,false)
	m.queue_free()
	await process_frame
	print("HUD_SET_PIECE failures=",failures)
	quit(failures)
