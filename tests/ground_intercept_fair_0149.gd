extends SceneTree
const GroundPass=preload("res://scripts/ground_pass_profile.gd")
var checks:=0
var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("GROUND_INTERCEPT_FAIR "+label)
func run()->void:
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	for team in [0,1]:
		for direct in [false,true]:
			for p in m.players:
				p.position=Vector3(25 if p.team==0 else -25,0.02,30)
				p.velocity=Vector3.ZERO
				p.slide_time=0.0
			var side:=1.0 if team==1 else -1.0
			var defender=m.players[12 if team==1 else 2]
			var passer=m.players[2 if team==1 else 12]
			var receiver=m.players[3 if team==1 else 13]
			defender.position=Vector3(0,0.02,0)
			defender.facing=Vector3(0,0,-side)
			passer.position=Vector3(0,0.02,-side*9.0)
			receiver.position=Vector3(0,0.02,side*8.0)
			var origin:=Vector3(0.0 if direct else 1.08,0.12,-side*1.08 if direct else 0.0)
			m.reset_ball(origin)
			m.restart=""
			m.ball.freeze=false
			m.touch_delay=0.0
			m.claim_lock=0.0
			m.ground_pass_active=true
			m.pass_awaited=true
			m.last_pass_side=1-team
			m.last_touch=1-team
			m.release_player=passer
			m.intended_receiver=receiver
			m.receive_window=2.0
			m.ball.linear_velocity=Vector3(0,0,side*12.0)
			check(not GroundPass.boot_contact(defender.position,defender.facing,defender.velocity,m.ball.position,m.ball.linear_velocity,1.0/60),"broad body range is not a receiving-foot contact")
			m.update_carrier(1.0/60)
			check(m.carrier==null,"no interception before actual contact")
			for tick in range(4):
				await physics_frame
				var before:Vector3=m.ball.position
				m.update_carrier(1.0/60)
				if m.carrier!=null:
					check(before.is_equal_approx(m.ball.position),"no ball relocation")
					break
			if direct:
				check(m.carrier==defender,"real cut succeeds")
			else:
				check(m.carrier==null,"parallel path outside foot reach continues")
	m.queue_free()
	await process_frame
	print("GROUND_INTERCEPT_FAIR ",checks-failures,"/",checks)
	quit(failures)
