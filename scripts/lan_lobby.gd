extends Control
const Link=preload("res://scripts/lan_link.gd")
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
func _ready()->void:
	theme=ThemeFile
	var back:=ColorRect.new(); back.color=Color("#081622"); add_child(back); back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center:=CenterContainer.new(); add_child(center); center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card:=PanelContainer.new(); card.custom_minimum_size.x=minf(650,get_viewport_rect().size.x-40); center.add_child(card)
	var col:=VBoxContainer.new(); col.add_theme_constant_override("separation",10); card.add_child(col)
	var title:=Label.new(); title.text="EDO  •  AYNI Wi-Fi 1v1"; title.add_theme_font_size_override("font_size",27); col.add_child(title)
	var info:=Label.new(); info.text="11'e 11 • Mavi vs Kırmızı • İki insan, AI kaleciler.\nİnternet veya hesap gerekmez; iki cihaz aynı yerel ağda olmalı."; info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; col.add_child(info)
	host_ip=OptionButton.new(); host_ip.name="LanHostAddress"; host_ip.custom_minimum_size.y=44; col.add_child(host_ip)
	for addr in Link.addresses(): host_ip.add_item(addr)
	if host_ip.item_count==0: host_ip.add_item("Wi-Fi bağlantısı bulunamadı"); host_ip.disabled=true
	minutes=OptionButton.new(); minutes.name="LanDuration"; minutes.custom_minimum_size.y=44; col.add_child(minutes)
	for sec in Link.DURATIONS: minutes.add_item("%d dk gerçek maç • 90 futbol dk"%int(sec/60),sec)
	host_button=make_button(col,"MAÇ KUR",start_host); host_button.name="LanHost"; host_button.disabled=host_ip.disabled
	ip=LineEdit.new(); ip.name="LanJoinAddress"; ip.placeholder_text="Kurucunun IP adresi (192.168.1.12)"; ip.custom_minimum_size.y=44; col.add_child(ip)
	join_button=make_button(col,"MAÇA KATIL",start_join); join_button.name="LanJoin"
	label=Label.new(); label.name="LanStatus"; label.text="Bir oyuncu kurar, diğeri IP adresini girer."; label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; col.add_child(label)
	make_button(col,"ANA MENÜYE DÖN",leave)
func make_button(parent:Control,s:String,cb:Callable)->Button:
	var b:=Button.new(); b.text=s; b.custom_minimum_size.y=45; b.pressed.connect(cb); parent.add_child(b); return b
func start_host()->void:
	if leaving or host_ip.disabled: return
	if link!=null: link.close()
	link=Link.new()
	if link.listen(host_ip.get_item_text(host_ip.selected),minutes.get_selected_id()):
		label.text="Rakibine bu adresi söyle: "+link.address+"\nRakip bekleniyor…"
		host_button.disabled=true; join_button.disabled=true
	else: label.text=link.error
func start_join()->void:
	if leaving: return
	if link!=null: link.close()
	link=Link.new()
	if link.join(ip.text.strip_edges()):
		label.text="Yerel bağlantı kuruluyor…"; host_button.disabled=true; join_button.disabled=true
	else: label.text=link.error
func _process(_dt:float)->void:
	if link==null or leaving: return
	link.poll()
	if link.phase=="start":
		Link.current=link; leaving=true
		if Loading.open(get_tree(),"res://lan_match.tscn")!=OK:
			leaving=false; link.close(); Link.current=null
	elif link.phase=="lost":
		label.text=link.error; host_button.disabled=host_ip.disabled; join_button.disabled=false
func leave()->void:
	leaving=true
	if link!=null: link.close()
	Link.current=null
	Loading.open(get_tree(),"res://entry.tscn")
func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: leave()
