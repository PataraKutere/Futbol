extends RefCounted
## Offline-only, direct private IPv4 connection. Host is the only match
## authority. Transport is TCP with Nagle disabled, no relay or accounts.
const PORT:=38022
const PROTOCOL:="EDO-LAN-2"
const Identity=preload("res://scripts/club_identity.gd")
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const DEFAULT_TEAMS=["zirve","yildirim"]
static func team_ids()->Array[String]:
	var ids:Array[String]=[]
	for club in Career.all_clubs()+League.OPPONENTS:
		ids.append(str(club.id))
	ids.append("Türkiye")
	return ids
static func valid_team(id:Variant)->bool:
	return id is String and id in team_ids()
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
var teams:Array[String]=["zirve","yildirim"]
var epoch:=0
var rematch_local:=false
var rematch_remote:=false
var rtt_ms:=-1.0
var jitter_ms:=0.0
var input_ack_ms:=-1.0
var snapshot_jitter_ms:=0.0
var last_snapshot_us:=0
var ping_id:=0
var ping_pending:Dictionary={}
var input_pending:Dictionary={}
var last_ping_us:=0
var last_ack:=-1
var last_snapshot_seq:=-1
var last_remote_snapshot_us:=0
var loopback_allowed:=false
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
	if not style is String or not style in ["","PLASE","GÜÇ","POWER","DIŞ","YÜKSEK","AŞIRT","SERT","KAVİS","ARA LOB","UZAKLAŞTIR"]: style=""
	return {"seq":int(raw.seq),"axis":Vector3(axis.x,0,axis.z).limit_length(),"aim":Vector3(aim.x,0,aim.z).limit_length(),"action":action,"power":clampf(float(power),0.0,1.0),"sprint":raw.get("sprint",false)==true,"chase":raw.get("chase",false)==true,"style":style}
func listen(ip:String,seconds:int=240,port:int=PORT,allow_loopback:bool=false,team:String=DEFAULT_TEAMS[0])->bool:
	close()
	if not local_ipv4(ip,allow_loopback) or seconds not in DURATIONS or not valid_team(team):
		error="Yerel Wi-Fi IPv4 adresi bulunamadı."
		return false
	server=TCPServer.new()
	if server.listen(port,ip)!=OK:
		error="Maç odası açılamadı. Bağlantıyı ve portu kontrol et."
		return false
	loopback_allowed=allow_loopback
	teams[0]=team
	host=true; duration=seconds; address=ip; phase="waiting"; created=Time.get_ticks_msec()
	return true
func join(ip:String,port:int=PORT,allow_loopback:bool=false,team:String=DEFAULT_TEAMS[1])->bool:
	close()
	if not local_ipv4(ip,allow_loopback) or not valid_team(team):
		error="Kurucunun yerel Wi-Fi IPv4 adresini yaz."
		return false
	socket=StreamPeerTCP.new()
	if socket.connect_to_host(ip,port)!=OK:
		error="Bağlantı başlatılamadı."
		return false
	loopback_allowed=allow_loopback
	teams[1]=team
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
	teams.assign(DEFAULT_TEAMS); epoch=0; rematch_local=false; rematch_remote=false
	rtt_ms=-1.0; jitter_ms=0.0; last_ping_us=0; ping_pending.clear()
	reset_match_samples()
func poll()->void:
	if phase in ["idle","lost"]: return
	if host and socket==null and server!=null and server.is_connection_available():
		var accepted:=server.take_connection()
		if not local_ipv4(accepted.get_connected_host(),loopback_allowed):
			accepted.disconnect_from_host()
			return
		set_socket(accepted)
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
		send({"type":"hello","protocol":PROTOCOL,"team":teams[1]})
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
				if not host or phase!="handshake" or msg.get("protocol","")!=PROTOCOL or not valid_team(msg.get("team")):
					fail("Oyun sürümleri uyumsuz."); return
				teams[1]=msg.team
				send({"type":"welcome","protocol":PROTOCOL,"duration":duration,"teams":teams})
				phase="start"
			"welcome":
				if host or phase!="connecting" or msg.get("protocol","")!=PROTOCOL or not msg.get("duration",0) in DURATIONS or not msg.get("teams") is Array or msg.teams.size()!=2 or not valid_team(msg.teams[0]) or msg.teams[1]!=teams[1]:
					fail("Oyun sürümleri uyumsuz."); return
				teams.assign(msg.teams); duration=int(msg.duration); phase="start"
			"ready":
				if host and phase in ["start","match"] and msg.get("epoch",-1)==epoch: guest_ready=true
			"input":
				if host and phase=="match" and guest_ready and msg.get("epoch",-1)==epoch:
					var clean:=clean_input(msg.get("data",{}))
					if not clean.is_empty() and int(clean.seq)>sequence:
						sequence=clean.seq; inputs.append(clean)
						if inputs.size()>12: inputs.pop_front()
			"snapshot":
				if not host and phase=="match" and msg.get("epoch",-1)==epoch:
					var data:Variant=msg.get("data",{})
					if data is Dictionary:
						snapshots.append(data)
						if snapshots.size()>3: snapshots.pop_front()
			"ping":
				if msg.get("id") is int: send({"type":"pong","id":msg.id})
			"pong":
				var id:Variant=msg.get("id")
				if id is int and ping_pending.has(id):
					var sample:=float(Time.get_ticks_usec()-int(ping_pending[id]))/1000.0
					ping_pending.erase(id)
					if rtt_ms>=0.0: jitter_ms=lerpf(jitter_ms,absf(sample-rtt_ms),0.25)
					rtt_ms=sample if rtt_ms<0.0 else lerpf(rtt_ms,sample,0.3)
			"rematch":
				if phase=="match" and msg.get("epoch",-1)==epoch:
					rematch_remote=true
					maybe_rematch()
			"rematch_start":
				if not host and phase=="match" and rematch_local and rematch_remote and msg.get("epoch",-1)==epoch+1:
					begin_rematch()
			"bye":
				fail("Rakip maçtan ayrıldı."); return
	if phase=="match" and Time.get_ticks_usec()-last_ping_us>=250000:
		last_ping_us=Time.get_ticks_usec(); ping_id+=1
		if ping_pending.size()>=8: ping_pending.erase(ping_pending.keys()[0])
		if send({"type":"ping","id":ping_id}): ping_pending[ping_id]=last_ping_us
	# A paused connection must not keep stale movement running.
	if phase=="match" and Time.get_ticks_msec()-last_seen>7000:
		fail("Bağlantı zaman aşımı.")
func start_match()->void:
	phase="match"; last_seen=Time.get_ticks_msec()
	if not host: send({"type":"ready","epoch":epoch})
func submit_input(data:Dictionary)->void:
	if send({"type":"input","epoch":epoch,"data":data}):
		if input_pending.size()>=96: input_pending.erase(input_pending.keys()[0])
		input_pending[int(data.seq)]=Time.get_ticks_usec()
func note_snapshot(data:Dictionary)->void:
	# Called only after the real replica validates the complete snapshot.
	var now:=Time.get_ticks_usec()
	var seq:=int(data.seq)
	if last_snapshot_us>0 and seq>last_snapshot_seq:
		var observed:=float(now-last_snapshot_us)/1000.0
		var expected:=float(int(data.sent_us)-last_remote_snapshot_us)/1000.0
		snapshot_jitter_ms=lerpf(snapshot_jitter_ms,absf(observed-expected),0.15)
	last_snapshot_us=now; last_snapshot_seq=seq; last_remote_snapshot_us=int(data.sent_us)
	var ack:Variant=data.get("ack",-1)
	if not ack is int or ack<=last_ack or not input_pending.has(ack): return
	var sample:=float(now-int(input_pending[ack]))/1000.0
	input_ack_ms=sample if input_ack_ms<0.0 else lerpf(input_ack_ms,sample,0.3)
	last_ack=ack
	for id in input_pending.keys():
		if id<=ack: input_pending.erase(id)
func reset_match_samples()->void:
	input_pending.clear(); last_ack=-1; input_ack_ms=-1.0
	last_snapshot_us=0; last_snapshot_seq=-1; last_remote_snapshot_us=0; snapshot_jitter_ms=0.0
func request_rematch()->void:
	if phase!="match" or rematch_local: return
	rematch_local=true
	send({"type":"rematch","epoch":epoch})
	maybe_rematch()
func maybe_rematch()->void:
	if host and rematch_local and rematch_remote:
		if send({"type":"rematch_start","epoch":epoch+1}): begin_rematch()
func begin_rematch()->void:
	epoch+=1; phase="start"; guest_ready=false
	sequence=-1; inputs.clear(); snapshots.clear()
	rematch_local=false; rematch_remote=false
	reset_match_samples()
