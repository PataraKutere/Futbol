extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS SUPPORT_ROLES ",label)
	else:
		failures+=1
		push_error("FAIL SUPPORT_ROLES "+label)
func arrange(m:Node3D)->void:
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(-29 if i%2==0 else 29,0.02,25)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
	m.restart=""
	m.cooldown=0.0
	m.touch_delay=0.0
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	arrange(m)
	var holder=m.players[3]
	var safety=m.players[4]
	var runner=m.players[2]
	var other=m.players[5]
	var defender=m.players[12]
	holder.position=Vector3(0,0.02,-12.0)
	holder.facing=Vector3.FORWARD
	safety.position=Vector3(6,0.02,-8.0)
	runner.position=Vector3(19.5,0.02,-18.0)
	other.position=Vector3(9,0.02,-4.0)
	defender.position=Vector3(-2.8,0.02,-12.0)
	m.players[21].position=Vector3(0,0.02,-50)
	m.players[19].position=Vector3(-8,0.02,-32)
	m.reset_ball(Vector3(0,0.12,-12.6))
	m.restart=""
	m.carrier=holder
	m.ball.freeze=false
	m.held_by=holder
	m.held_time=0.5
	m.cooldown=2.0
	m.update_support_roles(1.0/60.0)
	check(m.role_owner==holder and m.role_safety==safety and m.role_runner==runner,"actual distinct safety and wide runner chosen for pressured possession")
	check(m.role_remaining>=0.8 and m.role_remaining<=1.5,"bounded tactical ownership window")
	check(m.role_safety_target.z>-12.6 and m.role_runner_target.x>=24.5 and m.role_runner_target.z>-32.0,"rear safety and onside forward width targets")
	other.position=Vector3(1,0.02,-10.0)
	for i in range(34): m.update_support_roles(1.0/60.0)
	check(m.role_owner==holder and m.role_safety==safety and m.role_runner==runner,"nearer teammate does not cause per-tick reassignment")
	check(m.role_remaining>0.5 and m.role_remaining<0.8,"actual timer advances with simulation time")
	m.team_step(1.0/60.0)
	check(m.ai_targets[2].x>=24.5 and m.ai_targets[2].z>-32.0,"match AI consumes persistent runner target")
	defender.position=m.role_runner_target
	m.update_support_roles(1.0/60.0)
	check(m.role_owner==null and m.role_runner==null and m.diagnostic_counts.role_blocked[0]==1,"blocked lane releases tactical assignment")
	check(m.diagnostic_counts.role_duration_frames[0]>=35 and m.diagnostic_counts.role_batches_ended[0]==1,"real completed role duration recorded")
	defender.position=Vector3(-2.8,0.02,-12.0)
	other.position=Vector3(9,0.02,-4.0)
	for i in range(22): m.update_support_roles(1.0/60.0)
	check(m.role_owner==holder and m.role_runner==runner,"safe opening reassigns role after blocked retry")
	for i in range(80): m.update_support_roles(1.0/60.0)
	check(m.diagnostic_counts.role_batches_ended[0]>=2 and m.role_remaining<=1.20,"expiry terminates previous role even if same option is still chosen")
	# A physical pass into space checks actual kick-time second-last-line snapshot.
	runner.position=Vector3(24.5,0.02,-31.8)
	m.cooldown=0.0
	m.carrier=holder
	m.role_owner=holder
	m.role_runner=runner
	check(m.kick(holder,Vector3(25,0,-35),25.0,0.12,0,"pass",runner),"physical through-space kick")
	check(not m.flagged.has(runner) and m.diagnostic_counts.role_depth_passes[0]==1,"only onside-at-release role pass into space counted")
	m.update_support_roles(1.0/60.0)
	check(m.role_owner==null and m.role_runner==null,"ball release immediately ends tactical ownership")
	runner.position.z=-34.0
	check(not m.flagged.has(runner),"moving beyond line after kick cannot retroactively cause offside")
	m.reset_ball(Vector3(0,0.12,-12.6))
	m.carrier=holder
	m.cooldown=0.0
	m.role_owner=holder
	m.role_runner=runner
	check(m.kick(holder,Vector3(25,0,-35),25.0,0.12,0,"pass",runner) and m.flagged.has(runner),"actual offside position at release flagged unchanged")
	check(m.diagnostic_counts.role_depth_passes[0]==1,"offside role pass not counted as safe depth pass")
	m.reset_ball(Vector3(0,0.12,-12.6))
	check(m.role_owner==null and m.role_pass_receiver==null,"restart resets ephemeral tactical and pass-tracking state")
	arrange(m)
	holder.position=Vector3(20,0.02,-17)
	runner.position=Vector3(26,0.02,-17)
	m.reset_ball(Vector3(20.6,0.12,-17))
	m.ball.freeze=false
	m.cooldown=0.0
	m.carrier=holder
	m.role_owner=holder
	m.role_runner=runner
	check(m.kick(holder,runner.position,14.0,0.12,0,"pass",runner),"real wide role pass launched")
	for i in range(60):
		await physics_frame
		m.update_carrier(1.0/60.0)
		if m.carrier==runner: break
	check(m.carrier==runner and m.diagnostic_counts.role_wide_receptions[0]==1,"actual wide physical reception counted once")
	m.queue_free()
	await process_frame
	print("SUPPORT_ROLES ",checks-failures,"/",checks)
	quit(1 if failures else 0)
