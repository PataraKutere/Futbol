extends SceneTree
const Link=preload("res://scripts/lan_link.gd")
var is_host:=false
var link
var game
var kickoff_sent:=false
func _initialize()->void: run.call_deferred()
func run()->void:
	is_host="host" in OS.get_cmdline_user_args()
	link=Link.new()
	var ok:bool=link.listen("127.0.0.1",240,38329,true) if is_host else link.join("127.0.0.1",38329,true)
	if not ok: push_error("LAN_PROCESS socket failed"); quit(1); return
	var deadline:=Time.get_ticks_msec()+15000
	while link.phase!="start" and link.phase!="lost" and Time.get_ticks_msec()<deadline:
		link.poll(); await process_frame; OS.delay_msec(3)
	if link.phase!="start": push_error("LAN_PROCESS handshake failed"); link.close(); quit(1); return
	game=load("res://lan_match.tscn").instantiate()
	game.link=link
	root.add_child(game)
	var remote_seen:=false
	var previous:Vector3=Vector3.INF
	var max_delta:=0.0
	var last_id:=-1
	deadline=Time.get_ticks_msec()+18000
	while Time.get_ticks_msec()<deadline and link.phase!="lost":
		await physics_frame; OS.delay_msec(3)
		if is_host:
			if link.guest_ready and not kickoff_sent:
				game.controls.actions.append("PAS"); kickoff_sent=true
			if game.restart=="" and game.clock>0.1:
				var p:CharacterBody3D=game.selected[1]
				var id:int=game.players.find(p)
				remote_seen=remote_seen or game.current_input[1].get("axis",Vector3.ZERO).length()>0.4
				if id!=last_id or not previous.is_finite():
					previous=p.position; last_id=id
				max_delta=maxf(max_delta,previous.distance_to(p.position))
			if game.clock>4.6: break
		else:
			if game.received_seq>=1 and game.clock>0.1: game.controls.axis=Vector2(0.85,0.15)
			if game.clock>4.0: break
	var passed:bool=false
	if is_host:
		passed=game.clock>4.0 and remote_seen and max_delta>0.5 and game.players.size()==22 and game.team_keeper(1).is_keeper
		print("LAN_PROCESS host clock=",game.clock," remote_axis=",remote_seen," real_distance=",max_delta," players=",game.players.size()," passed=",passed)
	else:
		passed=game.received_seq>15 and game.clock>3.5 and game.user.team==1 and game.ball.freeze
		print("LAN_PROCESS guest clock=",game.clock," snapshots=",game.received_seq," selected_team=",game.user.team," passed=",passed)
	# Guest should allow the host to observe latest snapshot before closing.
	if not is_host:
		for i in 45: await physics_frame; OS.delay_msec(4)
	game.queue_free()
	await process_frame
	link.close()
	quit(0 if passed else 1)
