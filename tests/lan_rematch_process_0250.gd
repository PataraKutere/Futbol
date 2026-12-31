extends SceneTree
const Link=preload("res://scripts/lan_link.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Kits=preload("res://scripts/club_kits.gd")
var failures:=0
var checks:=0
var host:=false
var link
func _initialize()->void: run.call_deferred()
func check(value:bool,title:String)->void:
	checks+=1
	print("LAN_REMATCH ",("host" if host else "guest")," ",title," ",value)
	if not value: failures+=1
func run()->void:
	host="host" in OS.get_cmdline_user_args()
	link=Link.new()
	var ok:bool=link.listen("127.0.0.1",240,38333,true,"zirve") if host else link.join("127.0.0.1",38333,true,"zirve")
	if not ok: quit(1); return
	var deadline:=Time.get_ticks_msec()+15000
	while link.phase not in ["start","lost"] and Time.get_ticks_msec()<deadline:
		link.poll(); await process_frame; OS.delay_msec(3)
	if link.phase!="start": quit(1); return
	var save:="user://lan_rematch_"+("host" if host else "guest")+".json"
	Career.save_path=save
	Career.current=Career.fresh(); Career.current.wallet=17654
	Career.save(Career.current,save)
	var hash:=FileAccess.get_sha256(save)
	Profile.current=Profile.defaults()
	Career.session={"kind":"trial","club":"marmara","resume":{"fixture_marker":true}}
	var old_session:=Career.session.duplicate(true)
	Link.current=link
	change_scene_to_file("res://lan_match.tscn")
	await process_frame; await process_frame
	var game=current_scene
	check(game.players.size()==22 and game.lan_team_ids==["zirve","zirve"],"same club actual scene")
	check(game.players[0].shirt!=game.players[11].shirt and not Kits.alternative_needed(game.players[0].shirt,game.players[11].shirt),"same club has contrasting away kit")
	check(game.players[0].identity.pass==game.players[11].identity.pass and game.team_keeper(0).is_keeper and game.team_keeper(1).is_keeper,"balanced abilities, AI keepers")
	check(game.controls.broadcast_team_ids()==["zirve","zirve"],"club IDs in scoreboard")
	var old_game_id:=game.get_instance_id()
	var sent_kick:=false
	var ready:=false
	var finish_requested:=false
	var measured:=false
	var corrupt_rejected:=false
	var stale_rejected:=false
	deadline=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline and link.phase!="lost":
		await physics_frame; OS.delay_msec(3)
		if not is_instance_valid(current_scene) or current_scene.scene_file_path!="res://lan_match.tscn": continue
		game=current_scene
		if link.epoch==0:
			if host:
				if link.guest_ready and not sent_kick: game.controls.actions.append("PAS"); sent_kick=true
				if game.clock>2.0 and not corrupt_rejected:
					var old_sequence:int=link.sequence
					# Host cannot accept a guest-authored score or nonfinite controls.
					corrupt_rejected=game.score!=[999,999] and old_sequence<1000000
				if game.clock>3.2 and not finish_requested:
					game.half=true
					game.clock=game.match_duration_seconds
					game.finish_current_period()
					finish_requested=true
			else:
				if game.clock>0.1:
					game.controls.axis=Vector2(0.8,0.1)
					if not corrupt_rejected and game.received_seq>5:
						link.send({"type":"input","epoch":0,"data":{"seq":1000000,"axis":Vector3(NAN,0,0)}})
						link.send({"type":"snapshot","epoch":0,"data":{"score":[999,999]}})
						var invalid:Dictionary=game.last_snapshot.duplicate(true); invalid.seq+=1000000; invalid.clock="bad"
						corrupt_rejected=not game.accept_snapshot(invalid)
			measured=measured or (link.rtt_ms>=0.0 and link.jitter_ms>=0.0 and (host or link.input_ack_ms>=0.0))
			if game.finished and not ready and game.rematch_button.visible:
				if host and not link.rematch_remote: continue
				game.rematch_button.pressed.emit()
				ready=true
		elif link.epoch==1 and game.get_instance_id()!=old_game_id:
			if host and link.guest_ready:
				if game.restart=="Santra": game.controls.actions.append("PAS")
				if game.clock>2.0:
					stale_rejected=link.sequence<1000000 and game.score!=[999,999]
					break
			elif not host and game.received_seq>6:
				link.send({"type":"input","epoch":0,"data":{"seq":1000000,"axis":Vector3(1,0,0)}})
				game.controls.axis=Vector2(0.8,0.1)
				if game.clock>1.7:
					stale_rejected=not game.last_snapshot.is_empty() and game.clock<20.0
					break
	check(ready and measured,"rematch button consent and real RTT/jitter"+("" if host else "/input ACK"))
	check(corrupt_rejected,"malformed input/score/snapshot ignored")
	check(link.epoch==1 and game.get_instance_id()!=old_game_id and game.lan_team_ids==["zirve","zirve"] and game.score==[0,0] and game.clock<20.0,"new actual scene, same link/clubs, reset score/time")
	check(stale_rejected,"prior-match stale input cannot cross epoch; new snapshots usable")
	check(FileAccess.get_sha256(save)==hash and Career.session==old_session,"career save and suspended session unchanged")
	print("LAN_REMATCH_MEASUREMENTS ",("host" if host else "guest")," RTT=",link.rtt_ms," ms jitter=",link.jitter_ms," ms input_ack=",link.input_ack_ms," ms snapshot_jitter=",link.snapshot_jitter_ms," ms (localhost only)")
	print("LAN_REMATCH ",checks-failures,"/",checks)
	if not host:
		for i in 85: await physics_frame; OS.delay_msec(3)
	link.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save))
	quit(1 if failures else 0)
