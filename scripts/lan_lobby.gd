extends Control
const Link=preload("res://scripts/lan_link.gd")
const Discovery=preload("res://scripts/lan_discovery.gd")
const Identity=preload("res://scripts/club_identity.gd")
const Loading=preload("res://scripts/scene_loading.gd")
const UI=preload("res://scripts/edo_career_ui.gd")
const ScreenInsets=preload("res://scripts/screen_insets.gd")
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
var room_status:Label
var margin:MarginContainer
var card:PanelContainer
var layout_box:BoxContainer
var last_display_stamp:=""
var next_display_check:=0

func _ready()->void:
	theme=UI.theme_for()
	var back:=ColorRect.new(); back.color=UI.BASE; add_child(back); back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	margin=MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var center:=CenterContainer.new()
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	card=PanelContainer.new()
	card.add_theme_stylebox_override("panel",UI.surface(16,UI.CARD,UI.STROKE,14))
	center.add_child(card)
	var col:=VBoxContainer.new(); col.add_theme_constant_override("separation",8); card.add_child(col)
	var heading:=HBoxContainer.new(); col.add_child(heading)
	var title:=Label.new(); title.text="YEREL AĞ • Wi-Fi 1v1"; title.add_theme_font_size_override("font_size",26); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; heading.add_child(title)
	UI.badge(heading,"EDO "+Discovery.release_version(),UI.MINT).name="LanVersion"
	var info:=Label.new(); info.text="11'e 11 • Eşit güç, AI kaleciler. Aynı Wi-Fi'de takımını seç."; info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; col.add_child(info)
	layout_box=BoxContainer.new(); layout_box.add_theme_constant_override("separation",12); col.add_child(layout_box)
	var host_panel:=PanelContainer.new(); host_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL; host_panel.add_theme_stylebox_override("panel",UI.surface(12,UI.SUBTLE)); layout_box.add_child(host_panel)
	var host_col:=VBoxContainer.new(); host_col.add_theme_constant_override("separation",8); host_panel.add_child(host_col)
	UI.badge(host_col,"01 / TAKIM VE ODA",UI.MINT)
	team_choice=OptionButton.new(); team_choice.name="LanTeam"; team_choice.tooltip_text="Takımın: kurucu ve katılan oyuncu bağımsız seçer"; team_choice.custom_minimum_size.y=40; host_col.add_child(team_choice)
	for id in Link.team_ids(): team_choice.add_item(Identity.name_for(id))
	team_choice.select(Link.team_ids().find("zirve"))
	host_ip=OptionButton.new(); host_ip.name="LanHostAddress"; host_ip.custom_minimum_size.y=44; host_col.add_child(host_ip)
	for addr in Link.addresses(): host_ip.add_item(addr)
	if host_ip.item_count==0: host_ip.add_item("Wi-Fi bağlantısı bulunamadı"); host_ip.disabled=true
	minutes=OptionButton.new(); minutes.name="LanDuration"; minutes.custom_minimum_size.y=44; host_col.add_child(minutes)
	for sec in Link.DURATIONS: minutes.add_item("%d dk gerçek maç • 90 futbol dk"%int(sec/60),sec)
	host_button=make_button(host_col,"MAÇ KUR",start_host,true); host_button.name="LanHost"; host_button.disabled=host_ip.disabled
	var guest_panel:=PanelContainer.new(); guest_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL; guest_panel.add_theme_stylebox_override("panel",UI.surface(12,UI.SUBTLE)); layout_box.add_child(guest_panel)
	var guest_col:=VBoxContainer.new(); guest_col.add_theme_constant_override("separation",8); guest_panel.add_child(guest_col)
	UI.badge(guest_col,"02 / ODA BUL VE KATIL",UI.MINT)
	discovered=OptionButton.new(); discovered.name="LanRooms"; discovered.custom_minimum_size.y=40; guest_col.add_child(discovered)
	discovered.add_item("Yerel odalar aranıyor…"); discovered.disabled=true
	discovered.item_selected.connect(func(index:int):
		if index>=0 and index<room_ips.size(): ip.text=room_ips[index]
		refresh_room_status())
	if not discovery.start_scan(): discovered.set_item_text(0,"Oda arama kullanılamıyor • IP ile katıl")
	room_status=Label.new(); room_status.name="LanRoomQuality"; room_status.text="Oda bekleniyor • gecikme ölçülmedi"; room_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; room_status.add_theme_font_size_override("font_size",13); room_status.add_theme_color_override("font_color",UI.MUTED); guest_col.add_child(room_status)
	ip=LineEdit.new(); ip.name="LanJoinAddress"; ip.placeholder_text="Kurucunun IP adresi"; ip.custom_minimum_size.y=44; guest_col.add_child(ip)
	join_button=make_button(guest_col,"MAÇA KATIL",start_join,true); join_button.name="LanJoin"
	label=Label.new(); label.name="LanStatus"; label.text="Oda listeden seçilebilir; görünmezse IP adresini yaz."; label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; col.add_child(label)
	make_button(col,"ANA MENÜYE DÖN",leave)
	resized.connect(apply_layout)
	last_display_stamp=ScreenInsets.display_stamp()
	apply_layout()

func apply_layout()->void:
	if not is_instance_valid(margin): return
	var inset:=ScreenInsets.live_padding(size,Vector4(22,14,22,14),Vector4(10,6,10,6))
	for side in [["left",inset.x],["top",inset.y],["right",inset.z],["bottom",inset.w]]:
		margin.add_theme_constant_override("margin_"+str(side[0]),ceili(side[1]))
	var usable:=maxf(320,size.x-inset.x-inset.z)
	card.custom_minimum_size.x=minf(980,usable)
	layout_box.vertical=usable<740

func refresh_room_status()->void:
	if not is_instance_valid(room_status):return
	var idx:=discovered.selected
	if idx<0 or idx>=room_ips.size():
		room_status.text="Oda bekleniyor • gecikme ölçülmedi"
		return
	var row:Dictionary=discovery.rooms.get(room_ips[idx],{})
	var version:=str(row.get("version",""))
	var version_text:="Sürüm bildirilmedi" if version.is_empty() else "Sürüm "+version+(" • aynı" if version==Discovery.release_version() else " • farklı")
	var rtt:=int(row.get("rtt_ms",-1))
	var next:=version_text+" • "+("%d ms (yerel RTT)"%rtt if rtt>=0 else "Gecikme ölçülmedi")
	if next!=room_status.text:
		room_status.text=next
		room_status.add_theme_color_override("font_color",UI.MINT if rtt>=0 and version==Discovery.release_version() else UI.MUTED)

func make_button(parent:Control,s:String,cb:Callable,primary:bool=false)->Button:
	var b:=Button.new(); b.text=s; UI.decorate_button(b,primary,45); b.pressed.connect(cb); parent.add_child(b); return b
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
	if OS.get_name()=="Android" and Time.get_ticks_msec()>=next_display_check:
		next_display_check=Time.get_ticks_msec()+250
		var stamp:=ScreenInsets.display_stamp()
		if stamp!=last_display_stamp:
			last_display_stamp=stamp
			apply_layout()
	discovery.poll()
	var found:=PackedStringArray(discovery.rooms.keys())
	found.sort()
	if found!=room_ips:
		var selected_ip:=ip.text if is_instance_valid(ip) else ""
		room_ips=found; discovered.clear()
		for addr in found:
			var room:Dictionary=discovery.rooms[addr]
			discovered.add_item("%s · %d dk · %s"%[Identity.name_for(room.team),int(room.duration/60),addr])
		discovered.disabled=found.is_empty()
		if found.is_empty(): discovered.add_item("Yerel odalar aranıyor…")
		else:
			var keep:=found.find(selected_ip)
			discovered.select(maxi(0,keep))
			if ip.text.is_empty(): ip.text=found[0]
	refresh_room_status()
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
