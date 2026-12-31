extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS RESTORE_BACKUP_0190 ",label)
	else:
		failures+=1
		push_error("RESTORE_BACKUP_0190 "+label)
func _initialize()->void: run.call_deferred()
func run()->void:
	# Copied from a synthetic career written by the actual previous-version
	# engine and save API. Never reads or overwrites an existing user slot.
	var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/edo018_backup.json"))
	var dir:="user://edo019_backup_restore_fixture"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	check(fixture.synthetic_test_only and fixture.source_commit=="42b487d32f1fed9e3749ea1478c0da24fbe4d94c","actual previous source fixture, synthetic athlete only")
	for name in fixture.files:
		var fs:=FileAccess.open(dir+"/"+str(name),FileAccess.WRITE)
		fs.store_buffer(Marshalls.base64_to_raw(fixture.files[name].base64))
		fs.close()
		check(FileAccess.get_sha256(dir+"/"+str(name))==fixture.files[name].sha256,"restored backup SHA "+name)
	Career.save_path=dir+"/fixture_career.json"
	Profile.save_path=dir+"/fixture_profile.json"
	Profile.current=Profile.load_saved(Profile.save_path)
	Career.current={}
	Career.session={}
	Career.ensure()
	check(Profile.current.first=="Yedek" and Profile.current.last=="Test" and Profile.current.pass==67 and Profile.current.role=="CM" and Profile.current.number==8,"profile identity and attributes retained")
	check(Career.current.club=="zirve" and Career.current.stage=="professional" and Career.current.wallet==86300 and Career.current.earnings==96000,"club, stage and economic state retained")
	check(Career.current.level==3 and Career.current.xp==42 and Career.current.skill_points==5 and Career.current.training.pass==8 and Career.current.training.stamina==3,"career progression and training retained")
	check(Career.current.save_version==3 and Career.current.contract.salary==96000 and Career.current.contract.seasons==2,"schema and contract retained")
	check(Career.session.has("resume") and Career.session.resume.clock==72.25 and Career.session.resume.score==[1,0],"saved match resume loads with real clock and score")
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	m.ball.freeze=true
	m.process_mode=Node.PROCESS_MODE_DISABLED
	check(m.career_match and is_equal_approx(m.clock,72.25) and m.score==[1,0],"actual new match restores previous scene state")
	check(m.career_stats.pass_attempts==7 and m.career_stats.pass_completed==5 and m.players.size()==22,"actual resumed stats and roster retained")
	for name in fixture.files:
		check(FileAccess.get_sha256(dir+"/"+str(name))==fixture.files[name].sha256,"read/restore preserves backup bytes "+name)
	m.queue_free()
	await process_frame
	print("RESTORE_BACKUP_0190 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
