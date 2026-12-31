extends RefCounted
## Offline-only, direct private IPv4 connection. Host is the only match
## authority. Transport is TCP with Nagle disabled, no relay or accounts.
const PORT:=38022
const PROTOCOL:="EDO-LAN-1"
const MAX_PACKET:=65536
const ACTIONS:=["PAS","SERT PAS","ARA PAS","ORTA","LOB","ŞUT","KAY","MÜDAHALE","BASKI","İSTE","ORTA İSTE","ÇALIM","DEĞİŞTİR"]
const DURATIONS:=[240,360,480]
static var current
var host:=false
var server:TCPServer
var socket:StreamPeerTCP
var stream:PacketPeerStream
var phase:="idle"
var error:=""
var address:=""
var duration:=240
var hello_sent:=false
var guest_ready:=false
var last_seen:=0
var created:=0
var sequence:=-1
var inputs:Array[Dictionary]=[]
var snapshots:Array[Dictionary]=[]
static func local_ipv4(ip:String,loopback:bool=false)->bool:
	if not ip.is_valid_ip_address() or ip.contains(":"): return false
	var parts:=ip.split(".")
	if parts.size()!=4: return false
	var a:=int(parts[0]); var b:=int(parts[1])
	return a==10 or (a==172 and b>=16 and b<=31) or (a==192 and b==168) or (loopback and a==127)
static func addresses()->PackedStringArray:
	var result:=PackedStringArray()
	for ip in IP.get_local_addresses():
		if local_ipv4(ip): result.append(ip)
	return result
static func clean_input(raw:Variant)->Dictionary:
	if not raw is Dictionary or not raw.get("seq",-1) is int or int(raw.get("seq",-1))<0: return {}
	var axis:Variant=raw.get("axis",Vector3.ZERO)
	if not axis is Vector3 or not axis.is_finite(): return {}
	var action:Variant=raw.get("action","")
	if not action is String or (action!="" and not action in ACTIONS): return {}
	var aim:Variant=raw.get("aim",Vector3.ZERO)
	if not aim is Vector3 or not aim.is_finite(): return {}
	var power:Variant=raw.get("power",0.5)
	if not (power is float or power is int) or not is_finite(float(power)): return {}
	var style:Variant=raw.get("style","")
	if not style is String or not style in ["","PLASE","GÜÇ","DIŞ","YÜKSEK","AŞIRT","SERT"]: style=""
	return {"seq":int(raw.seq),"axis":Vector3(axis.x,0,axis.z).limit_length(),"aim":Vector3(aim.x,0,aim.z).limit_length(),"action":action,"power":clampf(float(power),0.0,1.0),"sprint":raw.get("sprint",false)==true,"chase":raw.get("chase",false)==true,"style":style}
func listen(ip:String,seconds:int=240,port:int=PORT,allow_loopback:bool=false)->bool:
	close()
	if not local_ipv4(ip,allow_loopback) or seconds not in DURATIONS:
		error="Yerel Wi-Fi IPv4 adresi bulunamadı."
		return false
	server=TCPServer.new()
	if server.listen(port,ip)!=OK:
		error="Maç odası açılamadı. Bağlantıyı ve portu kontrol et."
		return false
	host=true; duration=seconds; address=ip; phase="waiting"; created=Time.get_ticks_msec()
	return true
func join(ip:String,port:int=PORT,allow_loopback:bool=false)->bool:
	close()
	if not local_ipv4(ip,allow_loopback):
		error="Kurucunun yerel Wi-Fi IPv4 adresini yaz."
		return false
	socket=StreamPeerTCP.new()
	if socket.connect_to_host(ip,port)!=OK:
		error="Bağlantı başlatılamadı."
		return false
	host=false; address=ip; phase="connecting"; created=Time.get_ticks_msec()
	return true
func set_socket(p:StreamPeerTCP)->void:
	socket=p
	socket.set_no_delay(true)
	stream=PacketPeerStream.new()
	stream.stream_peer=socket
	last_seen=Time.get_ticks_msec()
func send(data:Dictionary)->bool:
	if not is_instance_valid_stream(): return false
	var payload:=var_to_bytes(data)
	if payload.size()>MAX_PACKET: return false
	return stream.put_packet(payload)==OK
func is_instance_valid_stream()->bool:
	return stream!=null and socket!=null and socket.get_status()==StreamPeerTCP.STATUS_CONNECTED
func fail(message:String)->void:
	error=message
	if socket!=null: socket.disconnect_from_host()
	if server!=null: server.stop()
	phase="lost"
func close()->void:
	if socket!=null: socket.disconnect_from_host()
	if server!=null: server.stop()
	socket=null; server=null; stream=null
	phase="idle"; error=""; hello_sent=false; guest_ready=false
	sequence=-1; inputs.clear(); snapshots.clear()
func poll()->void:
	if phase in ["idle","lost"]: return
	if host and socket==null and server!=null and server.is_connection_available():
		set_socket(server.take_connection())
		server.stop()
		phase="handshake"
	if socket==null: return
	socket.poll()
	var state:=socket.get_status()
	if state==StreamPeerTCP.STATUS_CONNECTING:
		if Time.get_ticks_msec()-created>10000: fail("Bağlantı zaman aşımı.")
		return
	if state!=StreamPeerTCP.STATUS_CONNECTED:
		fail("Rakibin bağlantısı kesildi.")
		return
	if stream==null: set_socket(socket)
	if not host and not hello_sent:
		hello_sent=true
		send({"type":"hello","protocol":PROTOCOL})
	for i in range(mini(stream.get_available_packet_count(),64)):
		var payload:=stream.get_packet()
		if payload.size()==0 or payload.size()>MAX_PACKET:
			fail("Geçersiz yerel ağ paketi."); return
		var msg=bytes_to_var(payload)
		if not msg is Dictionary or not msg.get("type","") is String:
			fail("Geçersiz yerel ağ iletisi."); return
		last_seen=Time.get_ticks_msec()
		match msg.type:
			"hello":
				if not host or phase!="handshake" or msg.get("protocol","")!=PROTOCOL:
					fail("Oyun sürümleri uyumsuz."); return
				send({"type":"welcome","protocol":PROTOCOL,"duration":duration})
				phase="start"
			"welcome":
				if host or phase!="connecting" or msg.get("protocol","")!=PROTOCOL or not msg.get("duration",0) in DURATIONS:
					fail("Oyun sürümleri uyumsuz."); return
				duration=int(msg.duration); phase="start"
			"ready":
				if host and phase in ["start","match"]: guest_ready=true
			"input":
				if host and phase=="match" and guest_ready:
					var clean:=clean_input(msg.get("data",{}))
					if not clean.is_empty() and int(clean.seq)>sequence:
						sequence=clean.seq; inputs.append(clean)
						if inputs.size()>12: inputs.pop_front()
			"snapshot":
				if not host and phase=="match":
					var data:Variant=msg.get("data",{})
					if data is Dictionary:
						snapshots.append(data)
						if snapshots.size()>3: snapshots.pop_front()
			"bye":
				fail("Rakip maçtan ayrıldı."); return
	# A paused connection must not keep stale movement running.
	if phase=="match" and Time.get_ticks_msec()-last_seen>7000:
		fail("Bağlantı zaman aşımı.")
func start_match()->void:
	phase="match"; last_seen=Time.get_ticks_msec()
	if not host: send({"type":"ready"})
