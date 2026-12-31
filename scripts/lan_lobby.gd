extends Control
const Link=preload("res://scripts/lan_link.gd")
const Discovery=preload("res://scripts/lan_discovery.gd")
const Identity=preload("res://scripts/club_identity.gd")
const Loading=preload("res://scripts/scene_loading.gd")
const ThemeFile=preload("res://assets/hud/menu_theme.tres")
var link
var label:Label
var ip:LineEdit
var host_ip:OptionButton
var minutes:OptionButton
var host_button:Button
var join_button:Button
var leaving:=false
var discovery=Discovery.new()
var team_choice:OptionButton
var discovered:OptionButton
var room_ips:PackedStringArray=PackedStringArray()
func _ready()->void:
	theme=ThemeFile
	var back:=ColorRect.new(); back.color=Color("#081622"); add_child(back); back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center:=CenterContainer.new(); add_child(center); center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card:=PanelContainer.new(); card.custom_minimum_size.x=minf(650,get_viewport_rect().size.x-40); center.add_child(card)
	var col:=VBoxContainer.new(); col.add_theme_constant_override("separation",6); card.add_child(col)
	var title:=Label.new(); title.text="EDO  •  AYNI Wi-Fi 1v1"; title.add_theme_font_size_override("font_size",27); col.add_child(title)
	var info:=Label.new(); info.text="11'e 11 • Eşit güç, AI kaleciler. Aynı Wi-Fi'de takımını seç."; info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; col.add_child(info)
	team_choice=OptionButton.new(); team_choice.name="LanTeam"; team_choice.tooltip_text="Takımın: kurucu ve katılan oyuncu bağımsız seçer"; team_choice.custom_minimum_size.y=40; col.add_child(team_choice)
	for id in Link.team_ids(): team_choice.add_item(Identity.name_for(id))
	team_choice.select(Link.team_ids().find("zirve"))
	host_ip=OptionButton.new(); host_ip.name="LanHostAddress"; host_ip.custom_minimum_size.y=44; col.add_child(host_ip)
	for addr in Link.addresses(): host_ip.add_item(addr)
	if host_ip.item_count==0: host_ip.add_item("Wi-Fi bağlantısı bulunamadı"); host_ip.disabled=true
	minutes=OptionButton.new(); minutes.name="LanDuration"; minutes.custom_minimum_size.y=44; col.add_child(minutes)
	for sec in Link.DURATIONS: minutes.add_item("%d dk gerçek maç • 90 futbol dk"%int(sec/60),sec)
	host_button=make_button(col,"MAÇ KUR",start_host); host_button.name="LanHost"; host_button.disabled=host_ip.disabled
	discovered=OptionButton.new(); discovered.name="LanRooms"; discovered.custom_minimum_size.y=40; col.add_child(discovered)
	discovered.add_item("Yerel odalar aranıyor…"); discovered.disabled=true
	discovered.item_selected.connect(func(index:int):
		if index>=0 and index<room_ips.size(): ip.text=room_ips[index])
	if not discovery.start_scan(): discovered.set_item_text(0,"Oda arama kullanılamıyor • IP ile katıl")
	ip=LineEdit.new(); ip.name="LanJoinAddress"; ip.placeholder_text="Kurucunun IP adresi (192.168.1.12)"; ip.custom_minimum_size.y=44; col.add_child(ip)
	join_button=make_button(col,"MAÇA KATIL",start_join); join_button.name="LanJoin"
	label=Label.new(); label.name="LanStatus"; label.text="Oda listeden seçilebilir; görünmezse IP adresini yaz."; label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; col.add_child(label)
	make_button(col,"ANA MENÜYE DÖN",leave)
func make_button(parent:Control,s:String,cb:Callable)->Button:
	var b:=Button.new(); b.text=s; b.custom_minimum_size.y=45; b.pressed.connect(cb); parent.add_child(b); return b
func start_host()->void:
	if leaving or host_ip.disabled: return
	if link!=null: link.close()
	link=Link.new()
	if link.listen(host_ip.get_item_text(host_ip.selected),minutes.get_selected_id(),Link.PORT,false,Link.team_ids()[team_choice.selected]):
		label.text="Rakibine bu adresi söyle: "+link.address+"\nRakip bekleniyor…"
		host_button.disabled=true; join_button.disabled=true; team_choice.disabled=true
	else: label.text=link.error
func start_join()->void:
	if leaving: return
	if link!=null: link.close()
	link=Link.new()
	if link.join(ip.text.strip_edges(),Link.PORT,false,Link.team_ids()[team_choice.selected]):
		label.text="Yerel bağlantı kuruluyor…"; host_button.disabled=true; join_button.disabled=true; team_choice.disabled=true
	else: label.text=link.error
func _process(_dt:float)->void:
	if leaving: return
	discovery.poll()
	var found:=PackedStringArray(discovery.rooms.keys())
	found.sort()
	if found!=room_ips:
		room_ips=found; discovered.clear()
		for addr in found:
			var room:Dictionary=discovery.rooms[addr]
			discovered.add_item("%s · %d dk · %s"%[Identity.name_for(room.team),int(room.duration/60),addr])
		discovered.disabled=found.is_empty()
		if found.is_empty(): discovered.add_item("Yerel odalar aranıyor…")
		elif ip.text.is_empty(): ip.text=found[0]
	if link==null: return
	link.poll()
	if link.phase=="waiting": discovery.announce(link)
	if link.phase=="start":
		Link.current=link; leaving=true; discovery.close()
		if Loading.open(get_tree(),"res://lan_match.tscn")!=OK:
			leaving=false; link.close(); Link.current=null
	elif link.phase=="lost":
		label.text=link.error; host_button.disabled=host_ip.disabled; join_button.disabled=false; team_choice.disabled=false
func leave()->void:
	leaving=true
	if link!=null: link.close()
	Link.current=null
	Loading.open(get_tree(),"res://entry.tscn")
func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: leave()

func _exit_tree()->void:
	discovery.close()
