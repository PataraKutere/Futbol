extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	if ok: print("PASS CLEARANCE ",label)
	else:
		failures+=1
		push_error("FAIL CLEARANCE "+label)
func legacy(m,point:Vector3,team:int)->float:
	var gap:=20.0
	for q in m.players:
		if q.team!=team:
			gap=minf(gap,m.flat(q.position-point).length())
	return gap
func bench(m,points:Array[Vector3],teams:PackedInt32Array,optimized:bool)->Dictionary:
	var started:=Time.get_ticks_usec()
	var checksum:=0.0
	for i in range(points.size()):
		checksum+=m.clearance(points[i],teams[i]) if optimized else legacy(m,points[i],teams[i])
	return {"microseconds":Time.get_ticks_usec()-started,"checksum":checksum}
func run()->void:
	Profile.current={}
	Career.session={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	check(m.players.size()==22,"actual 22-player pitch scene")
	var points:Array[Vector3]=[]
	var teams:=PackedInt32Array()
	var rng:=RandomNumberGenerator.new()
	rng.seed=1948
	for i in range(30000):
		points.append(Vector3(rng.randf_range(-34,34),rng.randf_range(-1,2),rng.randf_range(-52.5,52.5)))
		teams.append(i%2)
	var max_error:=0.0
	for i in range(5000):
		max_error=maxf(max_error,absf(legacy(m,points[i],teams[i])-m.clearance(points[i],teams[i])))
	check(max_error==0.0,"5000 real-position queries match exact original distance")
	check(m.clearance(Vector3(1000,0,1000),0)==20.0,"20m cap remains")
	var rival=m.players[11]
	rival.position=Vector3(3,0,0)
	check(m.clearance(Vector3(3,0,0),0)==0.0,"live opponent move is immediately reflected without stale cache")
	var old:=bench(m,points,teams,false)
	var next:=bench(m,points,teams,true)
	check(old.checksum==next.checksum,"all 30000 query sums identical")
	print("CLEARANCE_PERF ",JSON.stringify({"queries":points.size(),"max_error_m":max_error,"legacy":old,"optimized":next,"physical_phone":false,"warning":"Timing is cloud GDScript query-only, not POCO FPS"}))
	m.queue_free()
	await process_frame
	quit(failures)
