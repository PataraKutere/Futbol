extends SceneTree
const Link=preload("res://scripts/lan_link.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS LAN_0240 ",label)
	else: failures+=1; push_error("FAIL LAN_0240 "+label)
func ticks(n:int)->void:
	for i in n:
		await physics_frame
		OS.delay_msec(2)
func run()->void:
	check(Link.local_ipv4("192.168.1.8") and Link.local_ipv4("10.0.0.4") and Link.local_ipv4("172.16.2.4") and not Link.local_ipv4("8.8.8.8") and not Link.local_ipv4("127.0.0.1"),"only private IPv4 accepted by production UI")
	check(Link.clean_input({"seq":1,"axis":Vector3(NAN,0,0)}).is_empty() and Link.clean_input({"seq":1,"axis":Vector3.ZERO,"action":"warp"}).is_empty(),"invalid input rejected")
	var clean:=Link.clean_input({"seq":2,"axis":Vector3(10,3,0),"action":"PAS","power":99.0})
	check(clean.axis.length()<=1.001 and clean.axis.y==0 and clean.power==1.0,"input axis and power bounded")
	var host=Link.new(); var guest=Link.new()
	check(host.listen("127.0.0.1",240,38327,true),"real loopback TCP listener")
	if host.phase!="waiting": quit(1); return
	check(guest.join("127.0.0.1",38327,true),"real client connection")
	for i in 180:
		host.poll(); guest.poll()
		if host.phase=="start" and guest.phase=="start": break
		await process_frame
		OS.delay_msec(2)
	check(host.phase=="start" and guest.phase=="start" and host.duration==guest.duration,"real version handshake and shared match duration")
	if host.phase!="start" or guest.phase!="start": host.close(); guest.close(); quit(1); return
	var path:="user://lan_0240_preserve.json"
	Career.save_path=path
	Career.current=Career.fresh()
	Career.current.wallet=12345
	Career.save(Career.current,path)
	var hash:=FileAccess.get_sha256(path)
	Profile.current=Profile.defaults()
	# A suspended career session is deliberately present: LAN must not use or mutate it.
	Career.session={"kind":"trial","club":"marmara","resume":{"fixture_marker":true}}
	var old_session:=Career.session.duplicate(true)
	var views:Array[SubViewport]=[]
	var games:Array=[]
	for net in [host,guest]:
		var view:=SubViewport.new(); view.size=Vector2i(1280,576); view.world_3d=World3D.new(); view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		root.add_child(view); views.append(view)
		var game=load("res://lan_match.tscn").instantiate()
		game.link=net
		view.add_child(game); games.append(game)
	await ticks(30)
	var h=games[0]; var g=games[1]
	check(h.lan_mode and g.lan_mode and not h.career_match and not g.career_match,"both production LAN scenes isolate career")
	check(h.players.size()==22 and g.players.size()==22 and h.active_team_count(0)==11 and h.active_team_count(1)==11,"actual 11v11 football scenes")
	check(h.user.team==0 and g.user.team==1 and not h.user.is_keeper and not g.user.is_keeper,"two opposing human outfield players")
	check(h.user.skill("pass")==g.user.skill("pass") and h.user.identity.has("role") and g.user.identity.has("role"),"equal neutral team attributes and defined positions")
	check(h.team_keeper(0).is_keeper and h.team_keeper(1).is_keeper and h.team_keeper(0)!=h.user and h.team_keeper(1)!=h.lan_remote_player,"both goalkeepers AI controlled")
	check(host.guest_ready and g.received_seq>0 and g.ball.freeze,"guest receives authoritative snapshots, never simulates the ball")
	# Host touches kickoff pass through its own control pipeline.
	h.controls.axis=Vector2(0,0.9); h.controls.actions.append("PAS")
	await ticks(110)
	check(h.restart=="" and h.clock>0.0 and g.clock>0.0,"real manual kickoff and synchronized live clocks")
	# Replicated user selects another outfielder off the ball.
	h.carrier=null; h.intended_receiver=null; h.receive_window=0.0
	await ticks(6)
	var all_red:Dictionary={}
	for i in 10:
		h.selected[1]=h.choose_player(1,true)
		all_red[h.selected[1]]=true
	check(all_red.size()==10 and not all_red.has(h.team_keeper(1)),"all ten red outfield players selectable, keeper excluded")
	var before_selected:CharacterBody3D=h.selected[1]
	g.controls.actions.append("DEĞİŞTİR")
	await ticks(15)
	check(h.selected[1]!=before_selected and h.valid_selection(h.selected[1],1) and g.user.team==1,"guest switch arrives and never chooses goalkeeper")
	# Move human-controlled red player through real network, AI exclusion tested by position.
	h.carrier=null; h.intended_receiver=null
	var p:CharacterBody3D=h.selected[1]
	var begin:Vector3=p.position
	g.controls.axis=Vector2(0.8,0.0)
	await ticks(75)
	check(p.position.distance_to(begin)>0.7,"guest joystick moves actual host athlete")
	check(g.players[h.players.find(p)].position.distance_to(p.position)<2.0,"guest render follows authoritative moving athlete")
	g.controls.axis=Vector2.ZERO
	# Isolated real red possession to exercise network shot, not synthetic score.
	h.reset_ball(p.position+p.facing*0.6+Vector3.UP*0.12)
	h.ball.freeze=false; h.carrier=p; h.cooldown=0.0
	await ticks(5)
	var old_shots:int=h.match_shots[1]
	g.controls.shot_power=0.75; g.controls.actions.append("ŞUT")
	await ticks(18)
	check(h.match_shots[1]>old_shots and h.release_player==p and h.carrier!=p and h.ball.linear_velocity.length()>2.0,"red player's actual command registers a real physical shot")
	check(FileAccess.get_sha256(path)==hash and Career.session==old_session,"career save and suspended session byte-for-byte preserved")
	# Input packets cannot author score or choose goalkeeper.
	guest.send({"type":"snapshot","data":{"score":[999,999]}})
	await ticks(8)
	check(h.score!=[999,999],"host ignores guest score injection")
	guest.send({"type":"bye"}); guest.close()
	await ticks(20)
	check(host.phase=="lost" and h.ball.freeze,"peer disconnect freezes authoritative match")
	for v in views: v.queue_free()
	await process_frame
	host.close(); Career.session={}; Career.current={}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("LAN_0240 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
