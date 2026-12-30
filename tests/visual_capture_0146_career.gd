extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const League=preload("res://scripts/league.gd")
const OUT:="user://visual_0146_career/"
func _initialize()->void: run.call_deferred()
func run()->void:
	if RenderingServer.get_rendering_device()==null:
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Profile.save_path=OUT+"profile_fixture.json"
	Career.save_path=OUT+"career_fixture.json"
	Profile.current=Profile.defaults()
	Profile.current.first="Deneme"
	Profile.current.last="Futbolcu"
	Profile.current.role="ST"
	Profile.current.number=9
	for key in Profile.STATS: Profile.current[key]=64
	Career.current=Career.fresh()
	var d:=Career.current
	d.stage="professional"
	d.club="anadolu"
	d.contract={"salary":45000,"seasons":1,"club":d.club}
	d.league=League.advance(League.fresh(d.club),d.club,[2,2])
	d.trust=56
	d.matches=1
	d.xp=103
	d.level=2
	d.skill_points=2
	var events:=Career.events()
	events.seconds=90.0
	events.pass_attempts=8
	events.pass_completed=6
	events.shots=1
	d.last={"rating":5.5,"score":[2,2],"stats":events,"trust_change":1,"xp":3,"earned_points":0,"kind":"sub"}
	d.coach_feedback="Doğru konumu al ve pas bağlantısını koru."
	var hub=load("res://career.tscn").instantiate()
	root.add_child(hub)
	for i in range(20): await process_frame
	await RenderingServer.frame_post_draw
	var image:Image=root.get_texture().get_image()
	var result:=image!=null and not image.is_empty() and image.get_width()>=1920 and image.get_height()>=1080
	var portrait:TextureRect=hub.find_child("CareerPlayerAvatar",true,false)
	result=result and portrait!=null and portrait.texture!=null
	if result:
		result=image.save_png(OUT+"02_career_dashboard_fixture.png")==OK
	print("CAREER_0146_CAPTURE actual Vulkan draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," valid=",result)
	hub.queue_free()
	await process_frame
	quit(0 if result else 1)
