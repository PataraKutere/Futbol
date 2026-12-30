extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const NX:=16
const NZ:=10
const DX:=68.0/NX
const DZ:=105.0/NZ
const R:=20.0
var positions:Array[PackedVector2Array]=[PackedVector2Array(),PackedVector2Array()]
var buckets:Array[Dictionary]=[{},{}]
func _initialize(): call_deferred("run")
func coord(v:Vector2)->Vector2i:
	return Vector2i(floori((v.x+34.0)/DX),floori((v.y+52.5)/DZ))
func reset(players:Array)->void:
	for team in range(2):
		positions[team].clear()
		buckets[team].clear()
	for p in players:
		var v:=Vector2(p.position.x,p.position.z)
		positions[p.team].append(v)
		var key:=coord(v)
		if not buckets[p.team].has(key): buckets[p.team][key]=PackedVector2Array()
		var q:PackedVector2Array=buckets[p.team][key]
		q.append(v)
		buckets[p.team][key]=q
func scan(v:Vector2,team:int)->float:
	var g:=R
	for p in positions[1-team]: g=minf(g,v.distance_to(p))
	return g
func squared_scan(v:Vector2,team:int)->float:
	var g:=R*R
	for p in positions[1-team]: g=minf(g,v.distance_squared_to(p))
	return sqrt(g)
func grid(v:Vector2,team:int)->float:
	var g:=R*R
	var lower:=coord(v-Vector2(R,R))
	var upper:=coord(v+Vector2(R,R))
	var team_buckets:=buckets[1-team]
	for ix in range(lower.x,upper.x+1):
		var xmin:=ix*DX-34.0
		var dx:=maxf(maxf(xmin-v.x,v.x-xmin-DX),0.0)
		if dx*dx>g: continue
		for iz in range(lower.y,upper.y+1):
			var zmin:=iz*DZ-52.5
			var dz:=maxf(maxf(zmin-v.y,v.y-zmin-DZ),0.0)
			if dx*dx+dz*dz>g: continue
			var key:=Vector2i(ix,iz)
			if not team_buckets.has(key): continue
			for p in team_buckets[key]: g=minf(g,v.distance_squared_to(p))
	return sqrt(g)
func benchmark(points:Array[Vector2],teams:PackedInt32Array,which:int)->Dictionary:
	var total:=0.0
	var started:=Time.get_ticks_usec()
	for i in range(points.size()):
		match which:
			0: total+=scan(points[i],teams[i])
			1: total+=squared_scan(points[i],teams[i])
			2: total+=grid(points[i],teams[i])
	return {"microseconds":Time.get_ticks_usec()-started,"checksum":total}
func run():
	Profile.current={}
	Career.session={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	reset(m.players)
	var rng:=RandomNumberGenerator.new()
	rng.seed=1948
	var points:Array[Vector2]=[]
	var teams:=PackedInt32Array()
	for i in range(30000):
		points.append(Vector2(rng.randf_range(-34,34),rng.randf_range(-52.5,52.5)))
		teams.append(i%2)
	var err:=0.0
	for i in range(1000):
		var ref:=scan(points[i],teams[i])
		err=maxf(err,absf(ref-squared_scan(points[i],teams[i])))
		err=maxf(err,absf(ref-grid(points[i],teams[i])))
	var results:Dictionary={"queries":points.size(),"actual_players":m.players.size(),"grid":"16x10","exact_max_error_m":err,"linear":benchmark(points,teams,0),"squared":benchmark(points,teams,1),"grid_query_only":benchmark(points,teams,2),"device":false,"note":"Cloud GDScript query microbenchmark. Grid build omitted; actual mobile performance not measured."}
	print("SECTOR_PROBE ",JSON.stringify(results))
	m.queue_free()
	await process_frame
	quit(0 if err<0.0001 else 1)
