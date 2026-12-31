extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Trace=preload("res://scripts/boundary_trace.gd")
var checks:=0
var failures:=0
const DT:=1.0/60.0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS TRACE ",label)
	else:
		failures+=1
		push_error("FAIL TRACE "+label)

func arrange(m,at:Vector3,p)->void:
	for i in m.players.size():
		m.players[i].position=Vector3(-20 if i%2==0 else 20,0.02,30.0 if i<11 else 25.0)
		m.players[i].velocity=Vector3.ZERO
	p.position=Vector3(at.x,0.02,at.z+0.50)
	m.reset_ball(at)
	m.restart=""
	m.ball.freeze=false
	for i in range(3): await physics_frame
	m.carrier=p
	m.cooldown=0.0
	m.touch_delay=0.0

func advance(m,frames:int,receive:bool=false)->void:
	for i in range(frames):
		await physics_frame
		m.clock+=DT
		if receive:
			var before=m.carrier
			m.update_carrier(DT)
			m.record_control(before)
		m.boundary()
		if m.restart!="": break

func has_event(record:Dictionary,kind:String)->bool:
	for e in record.trail:
		if e.e==kind: return true
	return false

func trail_valid(row:Dictionary)->bool:
	if row.trail.size()>Trace.MAX_TRAIL or row.trail.is_empty(): return false
	var now:float=float(row.get("t",row.get("ended",0)))
	for e in row.trail:
		if now-float(e.t)>Trace.WINDOW+0.002 or float(e.t)>now+0.002: return false
	return true

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var p=m.players[1] if m.players[1]!=m.user else m.players[2]
	var opponent=m.players[11]
	# Normal gameplay has no diagnostic object or changed output.
	await arrange(m,Vector3(32,0.14,0),p)
	check(m.kick(p,Vector3(40,0,0),12,0.1,0,"pass"),"accepted kick with diagnostics off")
	await advance(m,100)
	check(m.restart=="Taç" and m.boundary_trace==null and m.boundary_trace_report().is_empty(),"no trace allocation, same real boundary rule when disabled")
	m.diagnostics_enabled=true
	await arrange(m,Vector3(32,0.14,0),p)
	# A rejected kick and line-adjacent sample alone do not produce false events.
	m.cooldown=1.0
	check(not m.kick(p,Vector3(40,0,0),12,0.1,0,"pass"),"actual cooldown rejects kick")
	m.boundary()
	check(m.boundary_trace.exit_counts["Taç"]==0 and m.boundary_trace.active.is_empty(),"near line and rejected kick do not fabricate attempt/exit")
	m.cooldown=0
	check(m.kick(p,Vector3(40,0,0),12,0.1,0,"pass"),"real accepted wide pass")
	await advance(m,100)
	var trace=m.boundary_trace
	var thrown:Dictionary=trace.exits[-1] if not trace.exits.is_empty() else {}
	check(m.restart=="Taç" and trace.exit_counts["Taç"]==1 and trace.attempt_counts.crossing==1,"real ball physically crosses touchline once")
	check(not thrown.is_empty() and float(thrown.p[0])>34.1 and thrown.line=="touchline" and thrown.last_touch==0 and thrown.awarded_team==1,"actual exit coordinate and authoritative teams")
	check(has_event(thrown,"accepted_pass") and has_event(thrown,"sample") and trail_valid(thrown),"3-second trail contains real accepted kick and measured positions")
	# Deflected physical cross through the real block and goal-line rules.
	await arrange(m,Vector3(15.5,0.12,-51.5),p)
	opponent.position=Vector3(14.0,0.02,-51.15)
	p.position=Vector3(20,0.02,-43)
	# ball.strike here supplies deterministic actual contact geometry, as in
	# the existing boundary fixture. Do not invent a kick() acceptance hook.
	m.carrier=null
	m.release_player=p
	m.last_touch=0
	m.ball.strike(Vector3.LEFT,16.0,0.0)
	await advance(m,100,true)
	var corner:Dictionary=trace.exits[-1]
	check(m.restart=="Korner" and trace.exit_counts.Korner==1 and has_event(corner,"boundary_block"),"actual byline deflection and resulting corner are observed")
	check(absf(float(corner.p[2]))>52.6 and corner.last_touch==1 and corner.awarded_team==0 and trail_valid(corner),"corner actual position and last 3 s")
	# Accepted physical goal-line miss outside posts.
	await arrange(m,Vector3(13,0.14,-50),p)
	check(m.kick(p,Vector3(13,0,-60),13,0,0,"pass"),"accepted physical pass toward goal line outside posts")
	await advance(m,100)
	var aut:Dictionary=trace.exits[-1]
	check(m.restart=="Aut" and trace.exit_counts.Aut==1 and aut.line=="goal_line" and aut.awarded_team==1,"actual non-goal goal-line crossing and correct aut")
	# Existing opposing receiver control proves interception; no line touched.
	await arrange(m,Vector3(8,0.14,0),p)
	opponent.position=Vector3(13,0.02,0)
	var wing=m.players[3] if m.players[3]!=p else m.players[4]
	wing.position=Vector3(29,0.02,0)
	check(m.kick(p,Vector3(29,0,0),13,0.0,0,"pass",wing),"actual wide-target outlet")
	var initial_outs:int=trace.exits.size()
	await advance(m,90,true)
	check(trace.attempt_counts.intercepted==1 and m.diagnostic_counts.receiver_intercepted[0]>=1 and trace.exits.size()==initial_outs,"opposing receiver-control hook actually ends wide pass")
	var intercepted:Dictionary=trace.attempts[-1]
	check(intercepted.reason=="intercepted" and has_event(intercepted,"receiver_intercepted") and trail_valid(intercepted),"reason trail uses actual intercepted pass")
	# Accepted follow-up shot while an active wide episode still has the
	# ball in reach. A rejected shot must not terminate it.
	await arrange(m,Vector3(26,0.14,-25),p)
	check(m.kick(p,Vector3(32,0,-25),12,0,0,"pass"),"start explicit wide episode")
	check(not m.kick(p,Vector3(0,0,-52.5),22,1,0,"shot") and trace.attempt_counts.shot==0,"rejected shot has no reason")
	m.cooldown=0.0
	check(m.kick(p,Vector3(0,0,-52.5),22,1,0,"shot") and trace.attempt_counts.shot==1,"accepted physical shot ends previous wide attempt")
	check(trace.attempts[-1].reason=="shot" and has_event(trace.attempts[-1],"accepted_shot"),"shot observation not assumed from AI desire")
	# Physical low-speed rolling ball slows on pitch before reaching line.
	await arrange(m,Vector3(26,0.14,0),p)
	check(m.kick(p,Vector3(31,0,0),3.0,0.0,0,"pass"),"slow physical pass in wide zone")
	await advance(m,300)
	check(trace.attempt_counts.stopped_or_slowed>=1 and trace.attempts[-1].end_planar_mps<=Trace.LOW_SPEED,"measured free ball slowed without a fabricated boundary")
	# Wide-origin pass returned into controlled central grass, without a line event.
	await arrange(m,Vector3(27,0.14,0),p)
	wing.position=Vector3(19.0,0.02,0)
	check(m.kick(p,Vector3(19,0,0),11.0,0.0,0,"pass",wing),"real accepted inward pass from wide zone")
	await advance(m,120,true)
	check(trace.attempt_counts.controlled_back_in==1 and trace.attempts[-1].reason=="controlled_back_in" and trace.attempts[-1].entered_wide,"actual possessed ball returns to interior, no fabricated line exit")
	# Unresolved whistle: no fake reason or restart award totals.
	await arrange(m,Vector3(26,0.14,0),p)
	check(m.kick(p,Vector3(31,0,0),12.0,0.0,0,"pass"),"accepted wide attempt before whistle")
	var unresolved_before:int=trace.attempt_counts.unresolved
	m.stop_play("Serbest vuruş",0,Vector3.ZERO)
	check(trace.attempt_counts.unresolved==unresolved_before+1 and trace.attempts[-1].detail=="restart: Serbest vuruş","actual interruption remains unresolved")
	var summary:Dictionary=m.boundary_trace_report()
	check(summary.exit_counts["Taç"]==1 and summary.exit_counts.Aut==1 and summary.exit_counts.Korner==1 and summary.exit_counts.GOL==0,"no extra exits hidden in observations")
	# Bounded repeated episodes (pure observer fixture, no fake match counts).
	var monitor=Trace.new()
	for i in range(50):
		var t:float=i*1.0
		monitor.begin(t,"test",Vector3(26,0.12,0),Vector3.RIGHT*3,0)
		monitor.finish(t+0.2,"unresolved",Vector3(27,0.12,0),Vector3.RIGHT,0,"fixture")
	check(monitor.attempt_counts.unresolved==50 and monitor.attempts.size()==Trace.MAX_ATTEMPTS and monitor.dropped_attempts==26,"bounded retained attempt records preserve full totals")
	# Interior control is only classified after actual wide-zone observation.
	monitor=Trace.new()
	monitor.sample(0.0,Vector3(27,0.12,0),Vector3.RIGHT*3,0,0)
	monitor.sample(0.5,Vector3(21,0.12,0),Vector3.LEFT*4,0,0)
	check(monitor.attempt_counts.controlled_back_in==1 and monitor.attempts[-1].reason=="controlled_back_in","wide-to-interior measured trajectory classified")
	monitor.event(0.6,"control",Vector3(20,0.12,0),Vector3.LEFT,0,{"player":8})
	var before_duplicate:int=monitor.trail.size()
	monitor.event(0.6,"control",Vector3(20,0.12,0),Vector3.LEFT,0,{"player":8})
	check(monitor.trail.size()==before_duplicate,"duplicate contact hook in one tick does not duplicate evidence")
	# Consecutive possessions close the first wide episode before the
	# opposing team's later release, not at a potentially unrelated exit.
	monitor=Trace.new()
	monitor.begin(0.0,"first_attack",Vector3(29,0.12,0),Vector3.RIGHT*4,0)
	monitor.sample(0.2,Vector3(30,0.12,0),Vector3.LEFT*4,1,1)
	check(monitor.attempt_counts.intercepted==1 and monitor.attempts[-1].team==0 and monitor.active.is_empty(),"opposing control closes first attack while still wide")
	monitor.kick(0.3,"pass",Vector3(30,0.12,0),Vector3.ZERO,1,7,Vector3(40,0,0),Vector3.RIGHT*12,-1)
	check(not monitor.active.is_empty() and monitor.active.team==1,"next accepted release starts independent team possession")
	monitor.crossed(0.8,"Taç",Vector3(34.2,0.12,0),Vector3.RIGHT*8,1,0)
	check(monitor.exit_counts["Taç"]==1 and monitor.attempt_counts.crossing==1 and monitor.attempts[-1].team==1,"only second episode owns its actual line exit")
	# Fast scalar/sample overhead measured in a headless observer-only loop.
	monitor=Trace.new()
	var start:=Time.get_ticks_usec()
	for i in range(14400):
		monitor.sample(i*DT,Vector3(10,0.12,0),Vector3.FORWARD*4,0,-1)
	var elapsed:=Time.get_ticks_usec()-start
	print("TRACE_OVERHEAD sample_us=",float(elapsed)/14400.0," bounded_trail=",monitor.trail.size())
	check(monitor.trail.size()<=Trace.MAX_TRAIL and float(monitor.trail[-1].t)-float(monitor.trail[0].t)<=3.001,"rolling time and count limits")
	print("TRACE_ACTUAL ",JSON.stringify({"exit_counts":summary.exit_counts,"attempt_counts":summary.attempt_counts}))
	m.queue_free()
	await process_frame
	print("BOUNDARY_TRACE %d/%d passed"%[checks-failures,checks])
	quit(failures)
