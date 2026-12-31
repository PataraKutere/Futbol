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
	return sender.put_packet(JSON.stringify({"protocol":Link.PROTOCOL,"room":link.address,"duration":link.duration,"team":link.teams[0]}).to_utf8_buffer())==OK
func poll()->void:
	if receiver==null: return
	var now:=Time.get_ticks_msec()
	for i in range(mini(receiver.get_available_packet_count(),32)):
		var bytes:=receiver.get_packet()
		var ip:=receiver.get_packet_ip().trim_prefix("::ffff:")
		if bytes.size()>512 or not Link.local_ipv4(ip,allow_loopback): continue
		var parser:=JSON.new()
		if parser.parse(bytes.get_string_from_utf8())!=OK: continue
		var row:Variant=parser.data
		if not row is Dictionary or row.get("protocol")!=Link.PROTOCOL or row.get("room")!=ip or not Link.valid_team(row.get("team")) or not row.get("duration") is float or float(row.duration)!=int(row.duration) or int(row.duration) not in Link.DURATIONS: continue
		rooms[ip]={"team":row.team,"duration":int(row.duration),"seen":now}
	for ip in rooms.keys():
		if now-int(rooms[ip].seen)>TTL_MS: rooms.erase(ip)
func close()->void:
	if receiver!=null: receiver.close()
	if sender!=null: sender.close()
	receiver=null; sender=null; rooms.clear()
