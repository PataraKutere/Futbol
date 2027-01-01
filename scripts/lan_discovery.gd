extends RefCounted
## A room advertises itself over the local UDP broadcast only. No probing,
## external addresses, account data, assets, or remote directory.
const Link=preload("res://scripts/lan_link.gd")
const PORT:=38023
const TTL_MS:=3500
var receiver:PacketPeerUDP
var sender:PacketPeerUDP
var rooms:Dictionary={}
var allow_loopback:=false
var last_sent:=-1000
var probe_serial:=0
var pending:Dictionary={}
const PING_INTERVAL_MS:=1200

static func release_version()->String:
	return str(ProjectSettings.get_setting("application/config/version",""))

static func clean_version(raw:Variant)->String:
	if not raw is String or raw.length()>24: return ""
	var v:=str(raw)
	var parts:=v.split(".")
	if parts.size()!=3: return ""
	for part in parts:
		if part.is_empty() or not part.is_valid_int() or int(part)<0 or int(part)>9999: return ""
	return v

func start_scan(port:int=PORT,test_loopback:bool=false)->bool:
	close()
	allow_loopback=test_loopback
	receiver=PacketPeerUDP.new()
	return receiver.bind(port,"127.0.0.1" if test_loopback else "0.0.0.0")==OK
func announce(link,port:int=PORT,test_destination:String="")->bool:
	if link.phase!="waiting" or not link.host: return false
	var now:=Time.get_ticks_msec()
	if now-last_sent<800: return false
	last_sent=now
	if sender==null:
		sender=PacketPeerUDP.new()
		sender.set_broadcast_enabled(true)
		if sender.bind(0,link.address)!=OK: sender.close(); sender=null; return false
	if test_destination!="" and not allow_loopback: return false
	sender.set_dest_address("255.255.255.255" if test_destination=="" else test_destination,port)
	return sender.put_packet(JSON.stringify({"protocol":Link.PROTOCOL,"room":link.address,"duration":link.duration,"team":link.teams[0],"version":release_version(),"ping":true}).to_utf8_buffer())==OK
func poll()->void:
	var now:=Time.get_ticks_msec()
	# Reply only to bounded, well-formed local discovery probes; no game state.
	if sender!=null:
		for i in range(mini(sender.get_available_packet_count(),16)):
			var bytes:=sender.get_packet()
			var address:=sender.get_packet_ip().trim_prefix("::ffff:")
			var port:=sender.get_packet_port()
			if bytes.size()>200 or not Link.local_ipv4(address,allow_loopback): continue
			var parser:=JSON.new()
			if parser.parse(bytes.get_string_from_utf8())!=OK: continue
			var row:Variant=parser.data
			if not row is Dictionary or row.get("protocol")!=Link.PROTOCOL or row.get("kind")!="probe" or not row.get("id") is float or int(row.id)<1 or float(int(row.id))!=row.id: continue
			sender.set_dest_address(address,port)
			sender.put_packet(JSON.stringify({"protocol":Link.PROTOCOL,"kind":"echo","id":int(row.id)}).to_utf8_buffer())
	if receiver==null:return
	for i in range(mini(receiver.get_available_packet_count(),32)):
		var bytes:=receiver.get_packet()
		var ip:=receiver.get_packet_ip().trim_prefix("::ffff:")
		if bytes.size()>512 or not Link.local_ipv4(ip,allow_loopback): continue
		var parser:=JSON.new()
		if parser.parse(bytes.get_string_from_utf8())!=OK: continue
		var row:Variant=parser.data
		if not row is Dictionary or row.get("protocol")!=Link.PROTOCOL: continue
		if row.get("kind")=="echo":
			var probe:Dictionary=pending.get(ip,{})
			if not probe.is_empty() and rooms.has(ip) and row.get("id")==float(probe.id) and receiver.get_packet_port()==int(probe.port) and now-int(probe.sent)<=TTL_MS:
				rooms[ip]["rtt_ms"]=maxi(0,now-int(probe.sent))
				rooms[ip]["measured"]=now
				pending.erase(ip)
			continue
		if row.get("room")!=ip or not Link.valid_team(row.get("team")) or not row.get("duration") is float or float(row.duration)!=int(row.duration) or int(row.duration) not in Link.DURATIONS: continue
		var old:Dictionary=rooms.get(ip,{})
		var port:=receiver.get_packet_port()
		rooms[ip]={"team":row.team,"duration":int(row.duration),"seen":now,"version":clean_version(row.get("version","")),"port":port,"supports_ping":row.get("ping",false)==true,"rtt_ms":old.get("rtt_ms",-1) if old.get("port",-1)==port else -1,"last_probe":old.get("last_probe",-PING_INTERVAL_MS),"measured":old.get("measured",-TTL_MS) if old.get("port",-1)==port else -TTL_MS}
		if rooms[ip].supports_ping and now-int(rooms[ip].last_probe)>=PING_INTERVAL_MS:
			probe_serial+=1
			rooms[ip].last_probe=now
			if receiver.set_dest_address(ip,port)==OK and receiver.put_packet(JSON.stringify({"protocol":Link.PROTOCOL,"kind":"probe","id":probe_serial}).to_utf8_buffer())==OK:
				pending[ip]={"id":probe_serial,"sent":now,"port":port}
	for ip in rooms.keys():
		if now-int(rooms[ip].seen)>TTL_MS:
			rooms.erase(ip)
			pending.erase(ip)
		elif now-int(rooms[ip].get("measured",-TTL_MS))>TTL_MS:
			rooms[ip]["rtt_ms"]=-1
			if pending.has(ip) and now-int(pending[ip].sent)>TTL_MS: pending.erase(ip)
func close()->void:
	if receiver!=null: receiver.close()
	if sender!=null: sender.close()
	receiver=null; sender=null; rooms.clear(); pending.clear()
