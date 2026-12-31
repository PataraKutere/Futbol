extends SceneTree
const Link=preload("res://scripts/lan_link.gd")
var failed:=false
func _initialize()->void: run.call_deferred()
func run()->void:
	for extent in [Vector2i(1280,576),Vector2i(1280,720)]:
		var view:=SubViewport.new()
		view.size=extent
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		root.add_child(view)
		var lobby=load("res://lan_lobby.tscn").instantiate()
		view.add_child(lobby)
		for i in 4: await process_frame
		var screen:=Rect2(Vector2.ZERO,Vector2(extent))
		for id in ["LanHost","LanJoin","LanJoinAddress","LanStatus","LanDuration","LanHostAddress","LanTeam","LanRooms"]:
			var c:=lobby.find_child(id,true,false) as Control
			if c==null or not screen.encloses(c.get_global_rect()) or not c.is_visible_in_tree():
				failed=true
				push_error("LAN_LOBBY out of view "+id+" "+str(extent))
		print("LAN_LOBBY ",extent," fits=",not failed)
		view.queue_free(); await process_frame
	# Actual export config must retain Android local-network socket permission.
	var config:=ConfigFile.new()
	if config.load("res://export_presets.cfg")!=OK or not config.get_value("preset.0.options","permissions/internet",false):
		# The export preset parser accepts the raw file on development/CI.
		failed=true; push_error("LAN_LOBBY Android network permission missing")
	quit(1 if failed else 0)
