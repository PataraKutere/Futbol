extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func _initialize()->void:
	run.call_deferred()
func inspect(size_requested:Vector2i)->void:
	var viewport:=SubViewport.new()
	viewport.size=size_requested
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var hub=load("res://career.tscn").instantiate()
	viewport.add_child(hub)
	for i in range(25): await process_frame
	var header:=hub.find_child("CareerHeader",true,false) as Control
	var deck:=hub.find_child("CareerDashboard",true,false) as BoxContainer
	var cards:Array[Control]=[]
	for name in ["CareerProfileCard","CareerClubCard","CareerEvaluationCard"]:
		var card:=hub.find_child(name,true,false) as Control
		if card!=null: cards.append(card)
	check(cards.size()==3 and deck!=null and not deck.vertical,"three real cards in landscape "+str(size_requested))
	if cards.size()!=3 or header==null or deck==null:
		viewport.queue_free()
		await process_frame
		return
	print("CAREER LAYOUT ",size_requested," header=",header.get_global_rect()," scroll=",hub.scroll.get_global_rect()," cards=",cards.map(func(c):return c.get_global_rect()))
	check(cards[0].get_global_rect().end.x<=cards[1].get_global_rect().position.x+1 and cards[1].get_global_rect().end.x<=cards[2].get_global_rect().position.x+1,"cards never overlap "+str(size_requested))
	check(cards[0].get_global_rect().position.x>=0 and cards[2].get_global_rect().end.x<=float(size_requested.x)+1,"all card widths fit viewport "+str(size_requested))
	check(absf(cards[0].size.x-cards[2].size.x)<8 and absf(cards[0].size.x-cards[1].size.x)<8,"equal dashboard columns "+str(size_requested))
	check(cards[0].get_global_rect().position.y>=header.get_global_rect().end.y,"header stays separate from scroll "+str(size_requested))
	check(cards[0].get_global_rect().end.y<=hub.scroll.get_global_rect().end.y+8,"dashboard fits above scroll fold "+str(size_requested))
	var backdrop:=hub.find_child("CareerStadiumBackdrop",true,false) as TextureRect
	check(not ResourceLoader.exists("res://assets/hud/menu_stadium.webp") or (backdrop!=null and backdrop.texture!=null),"real stadium backdrop loaded when packaged")
	var primary:=hub.find_child("CareerMatchPrimary",true,false) as Button
	check(primary!=null and not primary.disabled and primary.text=="MAÇA DEVAM ET" and primary.get_global_rect().end.y<=hub.scroll.get_global_rect().end.y+1,"green match action accessible above fold "+str(size_requested))
	var rating:=hub.find_child("CareerLastRating",true,false) as Label
	var overall:=hub.find_child("CareerOverall",true,false) as Label
	check(rating!=null and rating.text=="7.5" and overall!=null and overall.text=="75 GEN","real saved performance and profile")
	var overall_font:=overall.get_theme_font("font") as FontFile
	var button_font:=primary.get_theme_font("font") as FontFile
	check(overall_font!=null and not overall_font.multichannel_signed_distance_field and not overall_font.generate_mipmaps and overall_font.oversampling>=1.5,"career headline uses raster glyphs")
	check(button_font!=null and not button_font.multichannel_signed_distance_field and button_font.has_char(0x00c7),"career CTA uses same menu-only proper Turkish font")
	var measured:=hub.find_child("CareerPositionResult",true,false) as Label
	check(measured!=null and measured.text.contains("72/100"),"real role objective linked to position evidence")
	var xp:=hub.find_child("CareerXPBar",true,false) as ProgressBar
	var trust:=hub.find_child("CareerTrustBar",true,false) as ProgressBar
	check(xp!=null and xp.value==Career.current.xp and trust!=null and trust.value==Career.current.trust,"real progress bars")
	var big:=hub.find_child("CareerPlayerAvatar",true,false) as TextureRect
	var small:=hub.find_child("CareerHeaderAvatar",true,false) as TextureRect
	check(big!=null and small!=null and big.texture!=null and big.texture==small.texture and hub.portrait_view.size==Vector2i(256,256),"one cached actual athlete portrait")
	var training:=hub.find_child("CareerJumpTraining",true,false) as Button
	check(training!=null and hub.find_child("CareerJumpJourney",true,false)!=null and hub.find_child("CareerJumpMarket",true,false)!=null and hub.find_child("CareerEditProfile",true,false)!=null and hub.find_child("CareerSelectSlot",true,false)!=null,"all five navigation tabs exist")
	var badge_test:=HBoxContainer.new()
	hub.add_child(badge_test)
	var authentic:Control=hub.badge(badge_test,Career.club("zirve"),34)
	var missing:Control=hub.badge(badge_test,Career.club("anadolu"),34)
	check(authentic is TextureRect and authentic.texture==preload("res://scripts/club_identity.gd").texture_for("zirve"),"real Galatasaray crest in dashboard")
	var identity=preload("res://scripts/club_identity.gd")
	if FileAccess.file_exists(identity.EMBEDDED_PACK):
		check(missing is TextureRect and missing.texture==identity.texture_for("anadolu"),"actual embedded Kasımpaşa shield displayed")
	else:
		check(missing is Label and missing.name=="ClubTextOnly","unverified Kasımpaşa shield never manufactured")
	badge_test.queue_free()
	if size_requested.x==1024:
		viewport.size=Vector2i(760,576)
		for i in range(10): await process_frame
		check(deck.vertical,"very narrow window stacks cards")
		viewport.size=size_requested
		for i in range(10): await process_frame
		check(not deck.vertical,"landscape resize restores columns")
	training.pressed.emit()
	for i in range(10): await process_frame
	check(hub.scroll.scroll_vertical>0 and hub.find_child("WeeklyDrillButton",true,false)!=null,"training shortcut scrolls real menu")
	viewport.queue_free()
	await process_frame

func run()->void:
	Career.save_path="user://career_dashboard_0146.json"
	Profile.save_path="user://career_dashboard_0146_profile.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Berat"
	Profile.current.last="Demir"
	Profile.current.role="CM"
	Profile.current.number=9
	for key in Profile.STATS: Profile.current[key]=75
	check(Profile.save(Profile.current,Profile.save_path),"profile fixture save")
	Career.current=Career.fresh()
	var d:=Career.current
	d.stage="professional"
	d.club="anadolu"
	d.contract={"salary":45000,"seasons":1,"club":d.club}
	d.league=League.fresh(d.club)
	d.league=League.advance(d.league,d.club,[2,1])
	d.trust=80
	d.matches=1
	d.goals=1
	d.assists=1
	d.xp=17
	var events:=Career.events()
	events.seconds=240.0
	events.pass_attempts=8
	events.pass_completed=6
	events.shots=3
	events.goals=1
	events.assists=1
	events.recoveries=2
	events.position_seconds=240.0
	events.position_score_sum=172.8
	d.last={"rating":7.5,"score":[2,1],"stats":events,"trust_change":5,"xp":17,"earned_points":1,"kind":"starter"}
	d.last.role_objective=Career.RoleForm.evaluation(events,"CM","starter",7.5)
	d.coach_feedback="Pas bağlantısını koru ve oyunu yönlendirmeye devam et."
	d.last.microcard={"source":"Kaptan","context":"Lig • Hafta 1","text":"Takım olarak iyi mücadele ettik."}
	check(Career.persist(d),"career save fixture")
	var sha:=FileAccess.get_sha256(Career.save_path)
	for extent in [Vector2i(1280,576),Vector2i(1344,756),Vector2i(1024,576)]:
		await inspect(extent)
	check(FileAccess.get_sha256(Career.save_path)==sha and Career.session.is_empty(),"viewing and navigation preserves save/session byte-for-byte")
	print("CAREER_DASHBOARD_0146: %d/%d checks passed"%[checks-failures,checks])
	quit(1 if failures else 0)
