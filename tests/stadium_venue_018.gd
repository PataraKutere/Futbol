extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const League=preload("res://scripts/league.gd")
const Venue=preload("res://scripts/stadium_venue.gd")
var failures:=0
var checks:=0
var capture:=false
var neutral_triangles:=0
var neutral_draw_calls:Dictionary={}

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS STADIUM_VENUE_018 ",label)
	else:
		failures+=1
		push_error("STADIUM_VENUE_018 "+label)

func _initialize()->void: run.call_deferred()

func match_fixture(session:Dictionary,themed:bool=true)->Node3D:
	Career.current=Career.fresh()
	Career.current.club=str(session.get("club","zirve"))
	Career.current.stage="professional"
	Career.current.league=League.fresh(Career.current.club,1)
	Career.session=session.duplicate(true)
	Profile.current=Profile.defaults()
	var m=load("res://main.tscn").instantiate()
	m.stadium_venue_profiles_enabled=themed
	root.add_child(m)
	# A render investigation must not advance a real match. Merely disabling
	# the parent _physics_process leaves children and rigid-body physics live.
	m.set_physics_process(false)
	m.ball.freeze=true
	m.ball.linear_velocity=Vector3.ZERO
	m.ball.angular_velocity=Vector3.ZERO
	m.process_mode=Node.PROCESS_MODE_DISABLED
	await physics_frame
	await process_frame
	m.apply_atmosphere("day")
	# Same fixed view of the real end stand for each visual check.
	m.camera.position=Vector3(7,10,39)
	m.camera.look_at(Vector3(3,3,61))
	return m

func release_match(m:Node3D)->void:
	m.queue_free()
	await process_frame
	await process_frame

func stand_geometry(m:Node3D,label:String)->int:
	var d=m.stadium_atmosphere.detail
	var side:=d.get_node("SideSpectators") as MultiMeshInstance3D
	var ends:=d.get_node("EndSpectators") as MultiMeshInstance3D
	var architecture:=d.get_node("StadiumArchitecture") as MultiMeshInstance3D
	var seats:=m.find_children("StandSeats*","MultiMeshInstance3D",false,false)
	var people:int=side.multimesh.instance_count+ends.multimesh.instance_count
	var triangles:int=people*18+architecture.multimesh.instance_count*12
	check(d.get_child_count()==3 and seats.size()==3,label+" unchanged shared batch count")
	var seat_matches:=0
	for n in seats:
		if n.material_override.albedo_color.is_equal_approx(m.stadium_atmosphere.seat_tint(0,0,1,true)): seat_matches+=1
	check(seat_matches==1,label+" actual seat materials use venue palette")
	check(people==d.spectator_count and people==d.home_spectators+d.visiting_spectators,label+" actual fan counts agree")
	check(triangles<31000 and (neutral_triangles==0 or triangles<=neutral_triangles),label+" cosmetic triangle budget not increased")
	check(d.find_children("*","PhysicsBody3D",true,false).is_empty() and d.find_children("*","CollisionShape3D",true,false).is_empty(),label+" visual-only stadium")
	for n in [side,ends,architecture]:
		check(n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and n.multimesh.use_colors and n.get_child_count()==0,label+" no added shadows/per-person nodes "+n.name)
	print("STADIUM_VENUE_GEOMETRY ",label," spectators=",people," triangles=",triangles," seat_batches=",seats.size()," away_fans=",d.visiting_spectators)
	return triangles

func render(m:Node3D,label:String)->int:
	if not capture: return 0
	for i in range(6): await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var calls:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	check(image!=null and not image.is_empty() and image.get_size()==Vector2i(1280,720),label+" actual Vulkan framebuffer")
	var neutral_calls:=int(neutral_draw_calls.get(m.atmosphere_mode,0))
	check(calls>0 and (neutral_calls==0 or calls<=neutral_calls+2),label+" bounded actual draw calls in same light mode")
	print("STADIUM_VENUE_VULKAN ",label," ",image.get_size()," draw_calls=",calls," renderer=",RenderingServer.get_current_rendering_driver_name())
	return calls

func fixture_signature(m:Node3D)->Dictionary:
	var athletes:Array=[]
	for athlete in m.players:
		athletes.append([athlete.team,athlete.jersey_number,athlete.position,athlete.shirt,athlete.kit_secondary,athlete.kit_pattern,athlete.club_badge,athlete.identity.duplicate(true)])
	return {"career":Career.current.duplicate(true),"session":Career.session.duplicate(true),"rng":m.match_rng.state,"athletes":athletes,"score":m.score.duplicate(),"ball":m.ball.position,"camera":m.camera.transform,"tactics":m.tactic_profiles.duplicate()}

func run()->void:
	# The paired venues differ only in visual theme, not random match setup.
	OS.set_environment("FUTBOL_MATCH_SEED","18018")
	capture="--render-proof" in OS.get_cmdline_user_args()
	if capture:
		check(RenderingServer.get_rendering_device()!=null and RenderingServer.get_current_rendering_driver_name()=="vulkan","real Vulkan device")
	var palettes:Dictionary={}
	for id in Venue.CLUBS:
		var p:=Venue.for_session({"kind":"starter","club":id,"home":true,"opponent":"yildirim"})
		check(p.active and p.host==id and not p.neutral,"actual club venue profile "+id)
		var color_key:="%s/%s" % [p.primary.to_html(),p.secondary.to_html()]
		palettes[color_key]=true
		var colors:Dictionary={}
		for row in 5:
			for block in 9:
				for seat in 14: colors[Venue.seat_tint(p,block,row,seat)]=true
		check(colors.size()==3 and p.side_density<=73 and p.end_density<=66,"fixed budget, distinct seat palette "+id)
	check(palettes.size()==Venue.CLUBS.size(),"all 16 club palette pairs differ")
	check(not Venue.for_session({}).active and not Venue.for_session({"club":"unknown"}).active,"legacy neutral fallback")
	var cup:=Venue.for_session({"kind":"club_cup","club":"zirve","opponent":"yildirim"})
	check(cup.active and cup.neutral and cup.host.is_empty() and cup.visitor.is_empty(),"cup gets neutral venue rather than invented home fixture")
	check(Venue.visiting_sector(cup,true,1,0) and not Venue.visiting_sector(cup,true,-1,7) and Venue.visiting_sector(cup,false,1,7),"neutral cup shares stands")
	var nat:=Venue.for_session({"kind":"national","club":"zirve","country":"Türkiye","opponent":"Almanya"})
	check(nat.active and nat.neutral and nat.primary==Color("#b53238") and nat.visitor_colors[0]==Color("#e8e7e0"),"international supporters use country colors")
	var stadium=await match_fixture({})
	material_snapshot(stadium)
	neutral_triangles=stand_geometry(stadium,"neutral")
	await release_match(stadium)
	# Resolve real scheduled home/away fixtures, not invented boolean tags.
	var state:=League.fresh("zirve",1)
	var home:Dictionary={}
	var away:Dictionary={}
	for week in range(League.WEEKS):
		state.round=week
		var fixture:=League.next_fixture(state,"zirve")
		if fixture.home and home.is_empty(): home=fixture
		if not fixture.home and away.is_empty(): away=fixture
	check(not home.is_empty() and not away.is_empty(),"actual schedule provides home and away")
	var home_session:Dictionary={"kind":"starter","club":"zirve","serial":1}
	home_session.merge(home,true)
	# Use the exact same career fixture and therefore the exact same kits,
	# HUD, players and match view for both variants. A noncareer friendly
	# has different kit/crest HUD elements and is not a fair render baseline.
	stadium=await match_fixture(home_session,false)
	check(stadium.career_match and Career.session==home_session and not stadium.stadium_atmosphere.venue_profile.active,"neutral home fixture retains real opponent/career UI, disables only venue themes")
	var neutral_home_signature:=fixture_signature(stadium)
	if capture:
		for mode in ["day","sunset","night"]:
			stadium.apply_atmosphere(mode)
			neutral_draw_calls[mode]=await render(stadium,"neutral_home_"+mode)
	await release_match(stadium)
	stadium=await match_fixture(home_session)
	check(fixture_signature(stadium)==neutral_home_signature,"paired home gameplay, RNG, uniforms, career and camera identical")
	var p:Dictionary=stadium.stadium_atmosphere.venue_profile
	check(p.host=="zirve" and p.visitor==home.opponent and p.primary==Color("#bf3036"),"actual home match supports home club")
	check(stadium.stadium_atmosphere.detail.visiting_spectators>0 and stadium.stadium_atmosphere.detail.home_spectators>stadium.stadium_atmosphere.detail.visiting_spectators*4,"dedicated away sector is a minority")
	stand_geometry(stadium,"home")
	var before:Dictionary=Career.session.duplicate(true)
	var before_stats:Dictionary=Career.current.duplicate(true)
	var rng_state:int=stadium.match_rng.state
	var ball:Vector3=stadium.ball.position
	var score:Array=stadium.score.duplicate()
	var day_crowd:Color=stadium.stadium_atmosphere.detail.get_child(0).material_override.albedo_color
	var day_fascia:Color=stadium.stadium_atmosphere.detail.fascia_color
	if capture:
		check(stadium.stadium_atmosphere.detail.get_child(2).multimesh.get_instance_color(0).is_equal_approx(day_fascia),"actual render instance uses club facade tint")
	var home_seat:Color=stadium.stadium_atmosphere.seat_tint(0,0,1,true)
	for mode in ["day","sunset","night"]:
		check(stadium.apply_atmosphere(mode),"home stadium "+mode)
		check(stadium.stadium_atmosphere.detail.fascia_color.is_equal_approx(day_fascia),"club facade survives "+mode)
		await render(stadium,"home_"+mode)
	check(stadium.stadium_atmosphere.detail.get_child(0).material_override.albedo_color.get_luminance()<day_crowd.get_luminance(),"night tints crowd, not club identity")
	check(Career.session==before and Career.current==before_stats and stadium.match_rng.state==rng_state and stadium.ball.position==ball and stadium.score==score,"venue and weather leave career, RNG and game physics unchanged")
	print("STADIUM_VENUE_SNAPSHOT career_session=",Career.session==before," career_state=",Career.current==before_stats," rng=",stadium.match_rng.state==rng_state," ball=",stadium.ball.position==ball," score=",stadium.score==score)
	await release_match(stadium)
	var away_session:Dictionary={"kind":"starter","club":"zirve","serial":2}
	away_session.merge(away,true)
	stadium=await match_fixture(away_session,false)
	check(stadium.career_match and Career.session==away_session and not stadium.stadium_atmosphere.venue_profile.active,"neutral away fixture retains real opponent/career UI, disables only venue themes")
	var neutral_away_signature:=fixture_signature(stadium)
	if capture:
		neutral_draw_calls.clear()
		neutral_draw_calls["day"]=await render(stadium,"neutral_away_day")
	await release_match(stadium)
	stadium=await match_fixture(away_session)
	check(fixture_signature(stadium)==neutral_away_signature,"paired away gameplay, RNG, uniforms, career and camera identical")
	p=stadium.stadium_atmosphere.venue_profile
	check(p.host==away.opponent and p.visitor=="zirve" and p.primary==Venue.club_colors(away.opponent)[0],"real away fixture wears opponent venue colors")
	check(stadium.stadium_atmosphere.seat_tint(0,0,1,true)!=home_seat,"host-following seat colors actually differ")
	check(not stadium.stadium_atmosphere.detail.fascia_color.is_equal_approx(day_fascia),"actual away facade differs")
	stand_geometry(stadium,"away")
	await render(stadium,"away")
	await release_match(stadium)
	var small_session:Dictionary={"kind":"trial","club":"kayisdagi","serial":1}
	stadium=await match_fixture(small_session)
	check(stadium.stadium_atmosphere.venue_profile.host=="kayisdagi","local academy uses own stand without fabricated opponents")
	check(stadium.stadium_atmosphere.detail.spectator_count<1000,"local academy has visibly smaller gathering")
	stand_geometry(stadium,"academy")
	await release_match(stadium)
	Career.session={}
	Career.current={}
	print("STADIUM_VENUE_018 ",checks-failures,"/",checks)
	quit(1 if failures else 0)

func material_snapshot(m:Node3D)->void:
	# Explicitly preserve the pre-018 neutral seat-color rule, including side
	# stand white accents every nineteenth seat.
	check(m.stadium_atmosphere.seat_tint(0,1,16,true)==Color("#d7dde0"),"historical neutral side seat accent")
