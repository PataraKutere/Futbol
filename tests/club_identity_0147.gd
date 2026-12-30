extends SceneTree
const Identity=preload("res://scripts/club_identity.gd")
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
var failures:=0
var checks:=0
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var expected:={"marmara":"Altınordu","bogaz":"Gençlerbirliği","liman":"İstanbulspor","anadolu":"Kasımpaşa","birlik":"Beşiktaş","zirve":"Galatasaray","yildirim":"Fenerbahçe","marti":"Göztepe","hisar":"Trabzonspor","ova":"Konyaspor","sahil":"Samsunspor","tepe":"Bursaspor","demir":"Adana Demirspor"}
	var expected_art:=["marmara","birlik","zirve"]
	check(Career.CLUBS.size()==3 and Career.PRO_CLUBS.size()==3 and League.OPPONENTS.size()==7,"unchanged roster cardinality")
	check(Career.SAVE_VERSION==3 and League.WEEKS==14,"unchanged save version and schedule")
	for id in expected:
		check(Identity.name_for(id)==expected[id] and not Identity.short_for(id).is_empty() and Identity.color_for(id)!=Color.TRANSPARENT,"real club metadata: "+id)
		var crest:=Identity.texture_for(id)
		check((crest!=null)==(id in expected_art),"verified only crest availability: "+id)
		if crest!=null:
			check(crest.get_width()>20 and crest.get_height()>20 and Identity.artwork_kind(id)=="club_crest","actual valid texture "+id)
	check(Identity.texture_for("Türkiye")!=null and Identity.artwork_kind("Türkiye")=="national_flag" and Identity.short_for("Türkiye")=="TÜR","flag clearly not a federation badge")
	check(Identity.texture_for("fantasy")==null and Identity.name_for("fantasy","unknown")=="unknown","missing artwork never fabricated")
	check(Career.CLUBS.map(func(c):return c.threshold)==[6.25,6.65,7.15],"trial thresholds unchanged")
	check(Career.PRO_CLUBS.map(func(c):return c.min_gen)==[58,65,72],"professional thresholds unchanged")
	check(Career.PRO_CLUBS.map(func(c):return c.min_trust)==[50,65,78],"trust thresholds unchanged")
	var s:=Career.fresh()
	s.stage="professional"
	s.club="birlik"
	s.wallet=23456
	s.matches=2
	s.training={"pass":5}
	s.contract={"salary":68000,"seasons":2,"club":"birlik"}
	s.league=League.advance(League.fresh("birlik"),"birlik",[2,1])
	var path:="user://club_identity_legacy_0147.json"
	check(Career.save(s,path),"old stable ID fixture save")
	var old:=Career.load_saved(path)
	check(old.club=="birlik" and old.wallet==23456 and old.training.pass==5 and old.league.history.size()==1 and old.league.history[0][0].home=="birlik" and old.league.history[0][0].away=="demir" and int(old.league.history[0][0].hs)==2 and int(old.league.history[0][0].as)==1 and old.league.round==1,"stable ID save and league history survived")
	var original_path:=Career.save_path
	Career.save_path=path
	Career.current=old
	Career.session={"kind":"club_cup","club":"birlik","serial":3,"opponent":"yildirim","opponent_name":"Yıldırım FK","enemy_color":"#b34042","short":"YIL","resume":{"clock":15.0}}
	check(Career.save_resume(),"legacy in-progress fixture save")
	Career.session={}
	Career.load_resume()
	check(Career.session.get("opponent")=="yildirim" and Career.session.get("opponent_name")=="Fenerbahçe" and Career.session.get("short")=="FB" and Career.session.resume.clock==15.0,"old resume display refreshed without manipulating match state")
	Career.clear_resume()
	Career.save_path=original_path
	Career.session={}
	Career.current={}
	DirAccess.remove_absolute(path)
	print("CLUB_IDENTITY_0147 ",checks-failures,"/",checks," passed")
	quit(1 if failures else 0)
