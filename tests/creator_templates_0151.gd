extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Templates=preload("res://scripts/player_templates.gd")
var checks:=0
var failures:=0
func check(value:bool,label:String) -> void:
	checks+=1
	if not value:
		failures+=1
		push_error(label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var old_path:=Profile.save_path
	var old_current:=Profile.current.duplicate(true)
	Profile.save_path="user://creator_presets_test.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.save_path))
	var creator=load("res://creator.tscn").instantiate()
	root.add_child(creator)
	await process_frame
	check(creator.fresh,"New profile")
	for id in Templates.PRESETS:
		var button:Button=creator.find_child("CreatorTemplate_"+id,true,false)
		check(is_instance_valid(button),"Preset button "+id)
		button.pressed.emit()
		var expected:Dictionary=Templates.make(id)
		check(creator.data==expected,"Preset all values "+id)
		check(creator.avatar.identity==expected,"Actual preview data "+id)
		check(creator.fields.first.text==expected.first and creator.fields.last.text==expected.last,"Name inputs "+id)
		check(creator.fields.height.value==expected.height and creator.fields.weight.value==expected.weight,"Body inputs "+id)
		check(creator.fields.country.selected==Profile.COUNTRIES.find(expected.country),"Nationality input "+id)
		check(creator.fields.role.selected==Profile.ROLES.find(expected.role),"Role input "+id)
		check(creator.fields.face.selected==expected.face and creator.fields.hair.selected==expected.hair and creator.fields.beard.selected==expected.beard,"Appearance inputs "+id)
		for stat in Profile.STATS:
			check(creator.data[stat]==Profile.defaults()[stat],"No adult stat bonus "+id+stat)
		await process_frame
	var random:Button=creator.find_child("CreatorRandomEverything",true,false)
	check(is_instance_valid(random),"Random visible")
	random.pressed.emit()
	check(creator.avatar.identity==creator.data,"Random actual preview")
	check(creator.fields.first.text==creator.data.first and creator.fields.last.text==creator.data.last,"Random name inputs")
	check(not FileAccess.file_exists(Profile.save_path),"Draft not saved before tryout")
	var rng:=RandomNumberGenerator.new()
	rng.seed=91921
	var roles:Dictionary={}
	var countries:Dictionary={}
	var identities:Dictionary={}
	var faces:Dictionary={}
	var feet:Dictionary={}
	for i in 100:
		var p:=Templates.random_profile(rng)
		var bmi:=float(p.weight)/pow(float(p.height)/100.0,2)
		check(bmi>=19.0 and bmi<=25.4 and p.age>=16 and p.age<=19,"Plausible youth body "+str(i))
		roles[p.role]=true
		countries[p.country]=true
		identities[p.first+" "+p.last]=true
		faces[p.face]=true
		feet[p.foot]=true
	check(roles.size()==Profile.ROLES.size() and countries.size()==Profile.COUNTRIES.size(),"Independent country and role coverage")
	check(identities.size()>65 and faces.size()==8 and feet.size()==2,"Random variation")
	creator.apply_template("messi")
	creator.hits=7
	creator.assign_skills()
	check(creator.data.dribble==56 and creator.data.pass==53 and creator.data.shot==52,"Ordinary tryout scores")
	creator.start_match()
	check(creator.playing and not creator.apply_template("arda") and not creator.randomize_draft(),"No draft replacement during tryout")
	creator.queue_free()
	await process_frame
	var legacy:=Profile.defaults()
	legacy.erase("beard")
	legacy.first="Berat"
	legacy.last="Test"
	legacy.speed=73
	legacy.shot=70
	legacy.face=2
	var f:=FileAccess.open(Profile.save_path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema":1,"profile":legacy}))
	f.close()
	var bytes:=FileAccess.get_file_as_string(Profile.save_path)
	creator=load("res://creator.tscn").instantiate()
	root.add_child(creator)
	await process_frame
	check(not creator.fresh and creator.data.beard==0,"Old save migration defaults")
	check(creator.data.speed==73 and creator.data.shot==70 and creator.data.face==2,"Old stats and face unchanged")
	check(not creator.apply_template("messi") and not creator.randomize_draft(),"No existing career draft reset")
	check(creator.find_child("CreatorRandomEverything",true,false)==null,"No random in saved editor")
	check(FileAccess.get_file_as_string(Profile.save_path)==bytes,"Old save bytes untouched")
	creator.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.save_path))
	Profile.save_path=old_path
	Profile.current=old_current
	print("CREATOR_TEMPLATES ",checks-failures,"/",checks)
	quit(1 if failures else 0)
