extends SceneTree
const Link=preload("res://scripts/lan_link.gd")
const Discovery=preload("res://scripts/lan_discovery.gd")
var failures:=0
var checks:=0
func _initialize()->void: run.call_deferred()
func check(value:bool,title:String)->void:
	checks+=1
	print("LAN_DISCOVERY ",title," ",value)
	if not value: failures+=1
func tick()->void:
	for i in 16:
		await process_frame
		OS.delay_msec(4)
func run()->void:
	var host=Link.new()
	var guest=Link.new()
	var discover=Discovery.new()
	var announce=Discovery.new()
	check(discover.start_scan(38331,true),"real UDP scan")
	announce.allow_loopback=true
	check(host.listen("127.0.0.1",360,38332,true,"zirve"),"private test host")
	check(announce.announce(host,38331,"127.0.0.1"),"real UDP room packet")
	await tick()
	discover.poll()
	check(discover.rooms.has("127.0.0.1") and discover.rooms["127.0.0.1"].team=="zirve" and discover.rooms["127.0.0.1"].duration==360,"discover advertised team, address and duration")
	var spoof:=PacketPeerUDP.new()
	spoof.set_dest_address("127.0.0.1",38331)
	spoof.put_packet(JSON.stringify({"protocol":Link.PROTOCOL,"room":"192.168.1.27","team":"zirve","duration":240}).to_utf8_buffer())
	spoof.put_packet(JSON.stringify({"protocol":"wrong","room":"127.0.0.1","team":"zirve","duration":240}).to_utf8_buffer())
	spoof.put_packet(JSON.stringify({"protocol":Link.PROTOCOL,"room":"127.0.0.1","team":"not-club","duration":240}).to_utf8_buffer())
	spoof.put_packet("not JSON".to_utf8_buffer())
	await tick()
	discover.poll()
	check(discover.rooms.size()==1 and discover.rooms["127.0.0.1"].duration==360,"spoof, wrong protocol, wrong team, malformed ignored")
	if discover.rooms.has("127.0.0.1"): discover.rooms["127.0.0.1"].seen=Time.get_ticks_msec()-Discovery.TTL_MS-10
	discover.poll()
	check(discover.rooms.is_empty(),"stale room expires")
	check(not guest.join("8.8.8.8",38332,true,"zirve"),"public IP rejected")
	check(not guest.join("127.0.0.1",38332,true,"not-club"),"unlisted club rejected")
	check(guest.join("127.0.0.1",38332,true,"yildirim"),"manual fallback still works")
	for i in 400:
		host.poll(); guest.poll()
		if host.phase=="start" and guest.phase=="start": break
		await process_frame
		OS.delay_msec(2)
	check(host.phase=="start" and guest.teams==["zirve","yildirim"] and host.teams==guest.teams,"independent clubs negotiated by both peers")
	host.close(); guest.close(); discover.close(); announce.close(); spoof.close()
	print("LAN_DISCOVERY ",checks-failures,"/",checks)
	quit(1 if failures else 0)
