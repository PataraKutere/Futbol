extends Control
const SceneLoading=preload("res://scripts/scene_loading.gd")
const ControlPreferences=preload("res://scripts/control_preferences.gd")

const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const Competitions=preload("res://scripts/competitions.gd")
const Profile=preload("res://scripts/profile.gd")
var content:VBoxContainer
var info:Label
var scroll:ScrollContainer
var section_links:Dictionary={}
var market_dialog:ConfirmationDialog

func _ready() -> void:
	if Profile.current.is_empty():
		Profile.current=Profile.load_saved(Profile.save_path)
	if Profile.current.is_empty():
		SceneLoading.open.call_deferred(get_tree(),"res://creator.tscn")
		return
	Career.ensure()
	var bg:=ColorRect.new()
	bg.color=Color("#0a1823")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var inset:=32
	if OS.get_name()=="Android":
		var safe:=DisplayServer.get_display_safe_area()
		var screen:=DisplayServer.screen_get_size()
		if screen.x>0 and safe.size.x>0:
			inset=maxi(inset,ceili(maxi(safe.position.x,screen.x-safe.end.x)*size.x/screen.x)+12)
	for side in ["left","right"]:
		margin.add_theme_constant_override("margin_"+side,inset)
	margin.add_theme_constant_override("margin_top",18)
	margin.add_theme_constant_override("margin_bottom",18)
	scroll=ScrollContainer.new()
	scroll.scroll_deadzone=10
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",12)
	scroll.add_child(content)
	var up:=button(self,"↑  Başa",func():scroll.scroll_vertical=0)
	up.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	up.position-=Vector2(inset+14,22)
	up.hide()
	scroll.get_v_scroll_bar().value_changed.connect(func(value):up.visible=value>120)
	render()

func label(parent:Control,value:String,px:int=19,color:=Color("#e8f4f0")) -> Label:
	var l:=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",px)
	l.modulate=color
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func button(parent:Control,value:String,callback:Callable,primary:bool=false) -> Button:
	var b:=Button.new()
	b.text=value
	b.custom_minimum_size=Vector2(0,44)
	b.add_theme_font_size_override("font_size",19)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for state in ["normal","hover","pressed"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=(Color("#147e69") if state=="normal" else Color("#22a186")) if primary else (Color("#1d3341") if state=="normal" else Color("#2c4f5e"))
		style.set_corner_radius_all(9)
		style.content_margin_left=14
		style.content_margin_right=14
		b.add_theme_stylebox_override(state,style)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func panel(parent:Control,weight:float=1.0) -> VBoxContainer:
	var box:=PanelContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio=weight
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#142936")
	style.set_corner_radius_all(12)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		style.set_content_margin(side,14)
	box.add_theme_stylebox_override("panel",style)
	parent.add_child(box)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",8)
	box.add_child(col)
	return col

func render() -> void:
	section_links.clear()
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var d:=Career.current
	var p:=Career.effective_profile(Profile.current,d)
	var top:=HBoxContainer.new()
	content.add_child(top)
	var title:=label(top,"KARİYERİM",29)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(top,"Kariyer seç",select_slot).size_flags_horizontal=Control.SIZE_SHRINK_END
	var edit:=button(top,"Futbolcum",func():SceneLoading.open(get_tree(),"res://creator.tscn"))
	edit.size_flags_horizontal=Control.SIZE_SHRINK_END
	var nav:=HBoxContainer.new()
	nav.add_theme_constant_override("separation",8)
	content.add_child(nav)
	for item in [["training","Antrenman"],["journey","Kariyer günlüğü"]]:
		var shortcut:=button(nav,item[1],jump_to.bind(item[0]))
		shortcut.name="CareerJump"+str(item[0]).capitalize()
	if d.stage=="professional":
		var shortcut:=button(nav,"Transfer" if d.league.finished else "Lig tablosu",jump_to.bind("market" if d.league.finished else "league"))
		shortcut.name="CareerJumpMarket"
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	content.add_child(row)
	var atmosphere_row:=HBoxContainer.new()
	atmosphere_row.add_theme_constant_override("separation",14)
	content.add_child(atmosphere_row)
	var atmosphere_label:=label(atmosphere_row,"Sonraki maç atmosferi",18,Color("#adc5cd"))
	atmosphere_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var atmosphere_choice:=OptionButton.new()
	atmosphere_choice.name="CareerMatchAtmosphere"
	atmosphere_choice.custom_minimum_size=Vector2(200,42)
	for atmosphere_label_text in ControlPreferences.ATMOSPHERE_LABELS:
		atmosphere_choice.add_item(atmosphere_label_text)
	atmosphere_choice.select(ControlPreferences.ATMOSPHERE_MODES.find(ControlPreferences.get_atmosphere()))
	atmosphere_row.add_child(atmosphere_choice)
	atmosphere_choice.item_selected.connect(func(index:int):
		var result:=ControlPreferences.set_atmosphere(ControlPreferences.ATMOSPHERE_MODES[index])
		if result!=OK:
			atmosphere_label.text="Stadyum atmosferi kaydedilemedi."
			atmosphere_choice.select(ControlPreferences.ATMOSPHERE_MODES.find(ControlPreferences.get_atmosphere()))
		else:
			atmosphere_label.text="Sonraki maç atmosferi"
	)
	var left:=panel(row,0.85)
	var middle:=panel(row,1.15)
	var right:=panel(row,1.0)
	label(left,p.first+" "+p.last,24)
	label(left,"%s  •  %d yaş  •  #%d" % [p.role,p.age,p.number],17,Color("#adc5cd"))
	label(left,"%d GEN" % Profile.rating(p),27,Color("#72eac3"))
	label(left,"Seviye %d • %d gelişim puanı" % [d.level,d.skill_points],17,Color("#72eac3"))
	var xp_bar:=ProgressBar.new()
	xp_bar.max_value=Career.xp_goal(d.level)
	xp_bar.value=xp_bar.max_value if d.level>=99 else d.xp
	xp_bar.show_percentage=false
	xp_bar.custom_minimum_size.y=9
	left.add_child(xp_bar)
	label(left,"XP %d / %d" % [d.xp,Career.xp_goal(d.level)] if d.level<99 else "Azami seviye",16)
	label(left,"Teknik direktör güveni   %d / 100" % d.trust,17)
	var bar:=ProgressBar.new()
	bar.max_value=100
	bar.value=d.trust
	bar.show_percentage=false
	bar.custom_minimum_size.y=10
	left.add_child(bar)
	var state:=Career.selection(d)
	var status:String={"trial":"Altyapı / seçme","offer":"Sözleşme teklifi","starter":"İlk 11","bench":"Yedek kulübesi","reserve":"Rezerv kadro"}[state]
	label(left,status,20,Color("#72eac3"))
	if d.stage=="professional":
		var comp:=Career.RoleForm.competition(d,str(p.role))
		label(left,"Forma rekabeti: %d / %d" % [comp.score,comp.required if comp.uses_form else 65],17,Color("#72eac3"))
		label(left,"Son %d maç mevki formu: %d/100" % [comp.samples,comp.form] if comp.uses_form else "Yeni mevki formu: %d / 3 maç" % comp.samples,16,Color("#adc5cd"))
	label(left,"Pro. maç %d  •  Gol %d  •  Asist %d" % [d.matches,d.goals,d.assists],16)
	if d.stage=="professional":
		label(left,"Soğukkanlılık %d / 100 • Sakatlık riski %d%%" % [d.composure,roundi(float(d.injury_risk)*100)],16)
		label(left,"Oyun içi bakiye: ₺%d" % d.wallet,18,Color("#72eac3"))
		label(left,"Piyasa değeri: ₺%d" % Career.market_value(Profile.current,d),16)
	var c:=Career.club(d.club)
	if c.is_empty():
		label(middle,"Akademini seç",23)
	else:
		label(middle,c.name,23)
	if d.stage=="academy":
		label(middle,"Seçmeler",20,Color("#72eac3"))
		for club in Career.CLUBS:
			var chosen:bool=d.club==club.id
			button(middle,("✓ " if chosen else "")+club.name+" • "+str(club.threshold),func():if_choose(club.id),chosen)
		if not c.is_empty():
			label(middle,"Seçme: %d / 2  •  Gerekli ort. %.2f" % [d.trial_count,c.threshold],16)
			var trial_button:=button(middle,"Maça devam et" if Career.session.has("resume") else "Seçme maçına çık",launch,true)
			trial_button.disabled=not d.story_pending.is_empty() and not Career.session.has("resume")
			if d.story_pending.get("kind","")=="injury":
				label(middle,"SAĞLIK KARARI: Hafif sakatlık",20,Color("#ffcf83"))
				label(middle,"Dinlenme seçmeyi erteler; oynarsan geçici fizik ve hız kaybı olur.",16)
				button(middle,"Dinlen ve seçmeyi ertele",decide_story.bind("rest"),true)
				button(middle,"Riske rağmen oyna",decide_story.bind("play"))
			elif d.story_pending.get("kind","")=="tactics":
				label(middle,"SEÇME KARARI: Pas yaklaşımı",20,Color("#72eac3"))
				button(middle,"Risk al: baskıda kilit pas",decide_story.bind("risk"),true)
				button(middle,"Güvenli pasla topu koru",decide_story.bind("safe"))
			if not d.story_tactic.is_empty():
				label(middle,"Maç hedefi: "+("Baskıda kilit pas" if d.story_tactic=="risk" else "En az 3 pas, %75 isabet, en fazla 1 kayıp"),16,Color("#72eac3"))
	elif d.stage=="offer":
		label(middle,"İlk profesyonel sözleşme",20,Color("#72eac3"))
		label(middle,"1 sezon\nAylık oyun içi maaş: ₺%d" % c.salary,20)
		button(middle,"Sözleşmeyi imzala",accept,true)
	else:
		label(middle,"Sözleşme: %d sezon • ₺%d / ay" % [d.contract.get("seasons",1),d.contract.get("salary",0)],17)
		label(middle,"Kadro: güven + son beş mevki performansı; 3 ölçümlü maçtan sonra forma rekabeti devreye girer. 30 altı güven: rezerv.",17,Color("#adc5cd"))
		if d.league.finished:
			label(middle,"Sezon tamamlandı",22,Color("#72eac3"))
			label(middle,"Transfer dönemi açıldı. Aşağıdaki sözleşme tekliflerinden birini seç.",17,Color("#72eac3"))
		else:
			var fixture:=League.next_fixture(d.league,d.club)
			var enemy:=League.opponent(fixture.get("opponent",""))
			label(middle,"Hafta %d / 14 • %s" % [fixture.get("week",1),"Ev sahibi" if fixture.get("home",true) else "Deplasman"],17)
			label(middle,"Rakip: "+str(enemy.get("name","")),20,Color("#72eac3"))
			label(middle,"Rezerv maçları yalnızca teknik direktör güvenini etkiler." if state=="reserve" else "Sonuç doğrudan lig tablosuna işlenir.",16)
			var match_button:=button(middle,"Maça devam et" if Career.session.has("resume") else ("Sıradaki maça çık" if state!="reserve" else "Rezerv maçına çık"),launch,true)
			match_button.disabled=not d.story_pending.is_empty() and not Career.session.has("resume")
			if d.story_pending.get("kind","")=="injury":
				label(middle,"SAĞLIK KARARI: Hafif sakatlık",20,Color("#ffcf83"))
				label(middle,"Dinlenirsen lig maçı sensiz simüle edilir. Oynarsan geçici olarak hız, fizik ve dayanıklılık düşer; risk artar.",16)
				button(middle,"Dinlen ve maçı kaçır",decide_story.bind("rest"),true)
				button(middle,"Riske rağmen oyna",decide_story.bind("play"))
			elif d.story_pending.get("kind","")=="tactics":
				label(middle,"TAKTİK KARARI",20,Color("#72eac3"))
				label(middle,"Bir sonraki lig maçındaki gerçek pas performansın güvenini ve soğukkanlılığını değiştirecek.",16)
				button(middle,"Risk al: baskıda kilit pas",decide_story.bind("risk"),true)
				button(middle,"Güvenli pasla topu koru",decide_story.bind("safe"))
			if not d.story_tactic.is_empty():
				label(middle,"Maç hedefi: "+("Baskıda kilit pas" if d.story_tactic=="risk" else "En az 3 pas, %75 isabet ve en fazla 1 kayıp"),16,Color("#72eac3"))
	if d.stage!="offer" and not c.is_empty() and (d.stage=="academy" or not d.league.get("finished",false)):
		var task:=Career.RoleForm.assignment(str(p.role),state)
		var coach_task:=label(middle,"TEKNİK DİREKTÖR • "+str(task.title),18,Color("#72eac3"))
		coach_task.name="CareerRoleTask"
		label(middle,"%s: %d • Pozisyon kalitesi: ≥%d/100" % [task.metric,task.target,task.zone],16,Color("#adc5cd"))
	label(right,"Son değerlendirme",21)
	if d.last.is_empty():
		label(right,"Henüz tamamlanmış maç yok.",17,Color("#adc5cd"))
	else:
		var e:Dictionary=d.last.stats
		label(right,"%.1f / 10   •   %d - %d" % [d.last.rating,d.last.score[0],d.last.score[1]],26,Color("#72eac3"))
		label(right,"%d dk • Gol %d • Asist %d" % [roundi(float(e.seconds)*90/240),e.goals,e.assists],17)
		label(right,"Pas %d/%d • Şut %d" % [e.pass_completed,e.pass_attempts,e.shots],17)
		label(right,"Top kazanma %d • Kayıp %d" % [e.recoveries,e.losses],17)
		var role_result:Dictionary=d.last.get("role_objective",{})
		if not role_result.is_empty() and bool(role_result.get("measured",false)):
			var role_label:=label(right,"Pozisyon alma: %d/100 • %s" % [role_result.position,"Görev tamamlandı" if role_result.passed else "Görev gelişiyor"],17,Color("#72eac3"))
			role_label.name="CareerPositionResult"
			label(right,"%s: %d/%d • Forma puanı %d" % [role_result.metric,role_result.actual,role_result.target,role_result.points],16)
		label(right,"Güven %+d" % d.last.trust_change,18)
		label(right,"+%d XP • +%d gelişim puanı" % [d.last.get("xp",0),d.last.get("earned_points",0)],16,Color("#72eac3"))
		label(right,"xG %.2f • Kilit pas %d" % [e.get("xg",0.0),e.get("key_passes",0)],16)
		if int(e.get("pressured_passes",0))>0:
			label(right,"Baskı altında pas %d/%d" % [e.get("pressured_completed",0),e.get("pressured_passes",0)],16)
		if not str(d.get("coach_feedback","")).is_empty():
			label(right,"Teknik direktör: "+str(d.coach_feedback),16,Color("#adc5cd"))
		var penalties:Array=d.last.get("penalties",[])
		if not penalties.is_empty():
			label(right,"Penaltılar (simüle): %d-%d" % [penalties[0],penalties[1]],16)
		if int(d.last.get("wages",0))+int(d.last.get("bonus",0))>0:
			label(right,"Maaş ₺%d • Prim ₺%d" % [d.last.get("wages",0),d.last.get("bonus",0)],16,Color("#72eac3"))
		var microcard:Dictionary=d.last.get("microcard",{})
		if not microcard.is_empty():
			var reaction:=panel(right)
			label(reaction,"MAÇ SONU • "+str(microcard.source),18,Color("#72eac3"))
			label(reaction,str(microcard.context),15,Color("#adc5cd"))
			label(reaction,str(microcard.text),16)
	if d.stage=="professional":
		var competitions:=panel(content)
		label(competitions,"KUPALAR VE MİLLİ TAKIM",24)
		for kind in ["club_cup","national"]:
			var comp:Dictionary=d[kind]
			var is_national:bool=kind=="national"
			var card:=panel(competitions)
			label(card,("Milli kupa" if is_national else "Kulüp kupası")+" • "+Competitions.status_text(comp),21,Color("#72eac3"))
			var fixture:=Career.competition_fixture(kind,Profile.current,d)
			if not fixture.is_empty():
				label(card,fixture.label+" • "+fixture.opponent_name,18)
				button(card,"Milli maça çık" if is_national else "Kupa maçına çık",launch_competition.bind(kind),true)
			elif comp.status=="active":
				if is_national and comp.country.is_empty():
					label(card,"Davet: en az 64 GEN, 65 güven, 6,7 sezon ortalaması ve 4. hafta.",16,Color("#adc5cd"))
				else:
					var waits: Array=[4,8,12] if is_national else [2,6,10]
					label(card,"Sonraki tur lig haftası %d tamamlanınca açılır." % waits[clampi(int(comp.round),0,2)],16)
			if not comp.history.is_empty():
				var last_game:Dictionary=comp.history[-1]
				label(card,"Son maç %d - %d" % [last_game.score[0],last_game.score[1]]+(" • Penaltılar %d-%d (sim.)" % [last_game.penalties[0],last_game.penalties[1]] if not last_game.penalties.is_empty() else ""),16)
		label(competitions,"Milli maç %d  •  Gol %d  •  Asist %d" % [d.national_caps,d.national_goals,d.national_assists],18)
		label(competitions,"Ödül ve kupalar: %d" % d.trophies.size(),21)
		for award in d.trophies.slice(-8):
			label(competitions,"%d. sezon • %s" % [award.season,award.title],17,Color("#72eac3"))
	if d.stage=="professional" and d.league.finished:
		var market:=panel(content)
		section_links["market"]=market.get_parent()
		label(market,"TRANSFER VE SÖZLEŞME DÖNEMİ",24)
		label(market,"Sezon ortalaman %.1f • güven %d • GEN %d" % [Career.season_average(d),d.trust,Profile.rating(p)],18,Color("#adc5cd"))
		var scout:=Career.RoleForm.scouting(d)
		if scout.samples>0:
			label(market,"Mevki gözlemi: %d maç • %d/100 performans • %d görev" % [scout.samples,scout.points,scout.tasks],17,Color("#72eac3"))
		for offer in Career.offers(Profile.current,d):
			var offer_panel:=panel(market)
			var club_data:=Career.club(offer.club)
			var heading:String="Mevcut sözleşmeye devam" if offer.kind=="stay" else ("Sözleşmeni yenile" if offer.kind=="renew" else "Transfer teklifi")
			label(offer_panel,heading+" • "+club_data.name,21,Color("#72eac3"))
			if offer.kind=="transfer" and int(offer.get("scout",{}).get("samples",0))>=3:
				label(offer_panel,"Mevki performansın izleme barajını geçti.",16,Color("#72eac3"))
			label(offer_panel,"%d sezon • ₺%d / ay • ₺%d imza primi" % [offer.years,offer.salary,offer.bonus],17)
			var delta:int=int(offer.salary)-int(d.contract.get("salary",0))
			label(offer_panel,"Mevcut maaşa göre %+d ₺/ay • %s" % [delta,"Yeni kulüpte güven yeniden hesaplanır" if offer.kind=="transfer" else "Kulüp ve güven korunur"],16,Color("#adc5cd"))
			var actions_row:=HBoxContainer.new()
			offer_panel.add_child(actions_row)
			var review:=button(actions_row,"Teklifi incele",review_market.bind(offer.id),true)
			review.name="ContractReview_"+str(offer.id).replace(":","_")
			review.disabled=not Career.session.is_empty()
			if offer.kind=="transfer":
				var counter_btn:=button(actions_row,"%10 daha iste",counter.bind(offer.id))
				counter_btn.disabled=offer.get("negotiated",false) or not Career.session.is_empty()
				var decline:=button(actions_row,"Reddet",review_rejection.bind(offer.id))
				decline.disabled=not Career.session.is_empty()
				if offer.get("negotiated",false):
					label(offer_panel,"Karşı teklif kabul edildi." if offer.get("counter_accepted",false) else "Karşı teklif reddedildi; ilk teklif geçerli.",16)
	if d.stage=="professional":
		var league_panel:=panel(content)
		section_links["league"]=league_panel.get_parent()
		label(league_panel,"LİG TABLOSU  •  %d. SEZON" % d.league.season,24)
		var table:=GridContainer.new()
		table.columns=9
		table.add_theme_constant_override("h_separation",12)
		table.add_theme_constant_override("v_separation",4)
		league_panel.add_child(table)
		for col in ["#", "Takım","O","G","B","M","A","Y","P"]:
			label(table,col,17,Color("#adc5cd"))
		var standings:=League.standings(d.league)
		for i in range(standings.size()):
			var data:Dictionary=standings[i]
			var own:bool=data.id==d.club
			var team_name:String=Career.club(d.club).name if own else League.opponent(data.id).get("name","")
			var ink:=Color("#72eac3") if own else Color("#e8f4f0")
			for entry in [i+1,team_name,data.played,data.wins,data.draws,data.losses,data.gf,data.ga,data.points]:
				var cell:=label(table,str(entry),17,ink)
				cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if not d.previous_season.is_empty():
			label(league_panel,"Önceki sezon: %d. sıra • %d puan" % [d.previous_season.rank,d.previous_season.points],17)
		if not d.transfers.is_empty():
			label(league_panel,"TRANSFER GEÇMİŞİ",20)
			for entry in d.transfers.slice(-5):
				label(league_panel,"%d. sezon: %s → %s | ₺%d/ay" % [entry.season,Career.club(entry.from).get("name",entry.from),Career.club(entry.to).get("name",entry.to),entry.salary],16)
		if not d.league.history.is_empty():
			label(league_panel,"Son haftanın diğer maçları",19)
			for game in d.league.history[-1]:
				if d.club in [game.home,game.away]:
					continue
				label(league_panel,"%s  %d - %d  %s" % [League.opponent(game.home).get("name",""),game.hs,game.as,League.opponent(game.away).get("name","")],16)
	var journey:=panel(content)
	section_links["journey"]=journey.get_parent()
	label(journey,"KARİYER YOLCULUĞU",24)
	if d.milestones.is_empty():
		label(journey,"İlk hedef: akademi seçmelerini başarıyla tamamla.",17,Color("#adc5cd"))
	else:
		for milestone in d.milestones:
			label(journey,"✓ "+str(milestone.title),17,Color("#72eac3"))
	if not d.story_history.is_empty():
		label(journey,"Karar günlüğü",19)
		for entry in d.story_history.slice(-4):
			label(journey,str(entry.text),16,Color("#adc5cd"))
	if d.press_history.size()>1:
		label(journey,"Önceki maçlardan",19)
		for entry in d.press_history.slice(maxi(0,d.press_history.size()-4),d.press_history.size()-1):
			label(journey,str(entry.source)+" • "+str(entry.context),15,Color("#adc5cd"))
			label(journey,str(entry.text),16)
	var drill_panel:=panel(content)
	section_links["training"]=drill_panel.get_parent()
	label(drill_panel,"HAFTALIK SAHA ANTRENMANLARI",24)
	label(drill_panel,"Pas hedefi, şut bölgesi veya depar/denge parkuru seç. En çok 60 saniye, altı hedef. Haftanın ilk tamamlanan çalışmasında isabet başına 5 XP (toplam en çok 30 XP); sonraki tekrarlar ödülsüz." ,17,Color("#adc5cd"))
	var drill_last:Dictionary=d.get("weekly_training_last",{})
	var can_reward:=Career.weekly_drill_available(d)
	var can_practice:=Career.weekly_drill_access(d)
	var drill_names:Dictionary={"pass":"Pas hedefi","shot":"Şut bölgesi","sprint":"Depar ve denge"}
	var this_week:bool=not drill_last.is_empty() and drill_last.get("week_key","")==Career.weekly_drill_week_key(d)
	var reward_status:="Bu haftanın ödüllü çalışması hazır: en çok 30 XP." if can_reward else ("Bu haftanın ödülü alındı • tekrarlar +0 XP." if this_week else "Şu anda ödüllü çalışma kapalı.")
	if int(d.level)>=99 and can_reward:
		reward_status="Azami seviye: çalışma tamamlanabilir, XP kazanılmaz."
	var status_label:=label(drill_panel,reward_status,18,Color("#72eac3") if can_reward else Color("#adc5cd"))
	status_label.name="WeeklyRewardStatus"
	if not drill_last.is_empty():
		var last_text:="Bu hafta" if this_week else "Son ödüllü çalışma (geçmiş hafta)"
		var last_label:=label(drill_panel,"%s: %s • %d / %d hedef • +%d XP" % [last_text,drill_names.get(drill_last.get("mode","pass"),"Pas hedefi"),drill_last.hits,drill_last.attempts,drill_last.xp],18,Color("#72eac3"))
		last_label.name="WeeklyLastResult"
		var result_bar:=ProgressBar.new()
		result_bar.name="WeeklyResultProgress"
		result_bar.max_value=Career.WEEKLY_DRILL_ATTEMPTS
		result_bar.value=drill_last.hits
		result_bar.show_percentage=false
		result_bar.custom_minimum_size.y=8
		drill_panel.add_child(result_bar)
	var ids:Dictionary={"pass":"WeeklyDrillButton","shot":"WeeklyShotButton","sprint":"WeeklySprintButton"}
	for mode in Career.WEEKLY_DRILL_MODES:
		var caption: String=drill_names[mode]+(" • XP kazan" if can_reward else " • Serbest çalışma")
		var drill_button:=button(drill_panel,caption,launch_weekly_drill.bind(mode,not can_reward),can_reward)
		drill_button.name=ids[mode] if can_reward else ids[mode]+"Practice"
		drill_button.disabled=not can_practice
	if not can_practice:
		label(drill_panel,"Kulüp seçimi, sakatlık, bekleyen kariyer kararı veya aktif maç antrenmanı engelleyebilir.",17,Color("#adc5cd"))
	var training_panel:=panel(content)
	label(training_panel,"FUTBOLCU GELİŞİMİ   •   %d puan" % d.skill_points,24)
	label(training_panel,"Maç performansından kazandığın puanları özelliklerine dağıt. Üç anlamlı maçtaki istikrarlı performans da özellik gelişimi sağlar.",17,Color("#adc5cd"))
	label(training_panel,"Gelişim değerlendirmesi: %d / %d maç" % [d.growth_window.size(),Career.GROWTH_MATCHES],17,Color("#72eac3"))
	var grid:=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",8)
	training_panel.add_child(grid)
	var names: Dictionary={"speed":"Hız","shot":"Şut","pass":"Pas","dribble":"Top sürme","defense":"Savunma","stamina":"Dayanıklılık","physical":"Fizik"}
	for key in Career.SKILL_KEYS:
		var value:int=p.get(key,60)
		var cost:=Career.training_cost(Profile.current,key,d)
		var title_text:String="%s  %d  →  %d   (%d puan)" % [names[key],value,value+1,cost] if cost>0 else "%s  %d  •  MAKS" % [names[key],value]
		var upgrade:=button(grid,title_text,train.bind(key))
		upgrade.disabled=cost<=0 or d.skill_points<cost
	info=label(content,d.message,17,Color("#adc5cd"))
	animate_cards()

func animate_cards() -> void:
	var card_index:=0
	for child in content.get_children():
		if not child is Control or card_index>=7:
			continue
		child.modulate.a=0.0
		child.scale=Vector2(0.985,0.965)
		var fade:=child.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fade.tween_property(child,"modulate:a",1.0,0.24).set_delay(0.045*card_index)
		fade.tween_property(child,"scale",Vector2.ONE,0.27).set_delay(0.045*card_index)
		card_index+=1

func decide_story(choice:String) -> void:
	if Career.choose_story(choice):
		render()
	else:
		info.text="Karar kaydedilemedi."

func jump_to(section:String) -> void:
	var target:Variant=section_links.get(section)
	if is_instance_valid(target) and is_instance_valid(scroll):
		scroll.ensure_control_visible.call_deferred(target)

func current_market_offer(id:String) -> Dictionary:
	for offer in Career.offers(Profile.current,Career.current):
		if offer.id==id:
			return offer
	return {}

func review_market(id:String) -> void:
	var offer:=current_market_offer(id)
	if offer.is_empty() or not Career.session.is_empty():
		info.text="Teklif artık geçerli değil veya aktif maç var."
		return
	var current_salary:int=int(Career.current.contract.get("salary",0))
	var terms:="%s\n%d sezon • ₺%d / ay (%+d ₺/ay)\nİmza primi: ₺%d\n%s\nOnay yeni sezonu başlatır." % [Career.club(offer.club).get("name",offer.club),offer.years,offer.salary,int(offer.salary)-current_salary,offer.bonus,"Yeni kulüpte teknik direktör güveni yeniden hesaplanır." if offer.kind=="transfer" else "Mevcut kulüpte kalırsın."]
	show_market_dialog("Sözleşmeyi onayla",terms,"İmzala",accept_market.bind(id))

func review_rejection(id:String) -> void:
	var offer:=current_market_offer(id)
	if offer.is_empty() or offer.kind!="transfer" or not Career.session.is_empty():
		return
	show_market_dialog("Transfer teklifini reddet","%s teklifi bu sezon yeniden gösterilmeyecek. Mevcut sözleşmeni etkilemez." % Career.club(offer.club).get("name",offer.club),"Reddet",reject_market.bind(id))

func show_market_dialog(heading:String,terms:String,ok_text:String,on_confirm:Callable) -> void:
	if is_instance_valid(market_dialog):
		market_dialog.queue_free()
	var dialog:=ConfirmationDialog.new()
	dialog.name="MarketDecisionDialog"
	dialog.title=heading
	dialog.dialog_text=terms
	dialog.ok_button_text=ok_text
	dialog.cancel_button_text="Vazgeç"
	add_child(dialog)
	market_dialog=dialog
	dialog.confirmed.connect(on_confirm)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(460,220))

func accept_market(id:String) -> void:
	if Career.accept_contract(Profile.current,id):
		render()
	else:
		info.text="Teklif artık geçerli değil."

func counter(id:String) -> void:
	if Career.negotiate(Profile.current,id):
		render()
	else:
		info.text="Karşı teklif yapılamadı."

func reject_market(id:String) -> void:
	if Career.decline_transfer(Profile.current,id):
		render()
	else:
		info.text="Teklif reddedilemedi."

func train(key:String) -> void:
	if Career.train(Profile.current,key):
		render()
	else:
		info.text="Yeterli puan yok veya antrenman şu an kullanılamıyor."

func if_choose(id:String) -> void:
	if Career.choose(id):
		render()
	else:
		info.text="Akademi seçimi kaydedilemedi."

func accept() -> void:
	if Career.sign_offer():
		render()
	else:
		info.text="Sözleşme kaydedilemedi."

func launch_competition(kind:String) -> void:
	if Career.session.has("resume"):
		SceneLoading.open(get_tree(),"res://main.tscn")
		return
	if Career.begin_competition(kind,Profile.current):
		SceneLoading.open(get_tree(),"res://main.tscn")
	else:
		info.text="Turnuva maçı henüz açılmadı."

func launch() -> void:
	if Career.session.has("resume"):
		SceneLoading.open(get_tree(),"res://main.tscn")
		return
	if Career.begin():
		SceneLoading.open(get_tree(),"res://main.tscn")
	else:
		info.text="Maç başlatılamadı."

func select_slot()->void:
	SceneLoading.open.call_deferred(get_tree(),"res://entry.tscn")

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		select_slot()

func _enter_tree()->void:
	get_tree().node_added.connect(allow_scroll)

func allow_scroll(node:Node)->void:
	if is_instance_valid(content) and node is Control and content.is_ancestor_of(node) and node.mouse_filter==Control.MOUSE_FILTER_STOP:
		node.mouse_filter=Control.MOUSE_FILTER_PASS


func launch_weekly_drill(mode:String="pass",practice:bool=false) -> void:
	# A failed loading overlay can return here without instantiating training.
	# Discard only an unconsumed ticket while still on this career scene.
	if get_tree().get_first_node_in_group("scene_loading_overlay")!=null:
		return
	Career.cancel_weekly_drill(Career.weekly_drill_ticket.duplicate(true))
	var ticket:=Career.begin_weekly_drill(mode,practice)
	if ticket.is_empty():
		return
	if SceneLoading.open(get_tree(),"res://training.tscn")!=OK:
		Career.cancel_weekly_drill(ticket)
