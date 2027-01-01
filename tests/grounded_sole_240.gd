extends SceneTree
## Measure actual skinned boot vertices on a physical flat pitch, not a
## nominal ankle height. The original 2.3 source penetrated 23–40mm.
const Player=preload("res://scripts/player.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("GROUNDED_SOLE_240 "+message)
func boot_data(actor)->Dictionary:
	var mesh:Mesh=actor.athlete_mesh.mesh
	var skin:Skin=actor.athlete_mesh.skin
	var sk:Skeleton3D=actor.athlete_skeleton
	var a:Array
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name=="boots": a=mesh.surface_get_arrays(i)
	var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var bind_bones:=PackedInt32Array()
	var binds:Array[Transform3D]=[]
	for i in skin.get_bind_count():
		bind_bones.append(sk.find_bone(skin.get_bind_name(i)))
		binds.append(skin.get_bind_pose(i))
	return {"vertices":a[Mesh.ARRAY_VERTEX],"bones":bones,"weights":a[Mesh.ARRAY_WEIGHTS],"bind_bones":bind_bones,"binds":binds}
func sole_height(actor,data:Dictionary,index:int)->float:
	var sk:Skeleton3D=actor.athlete_skeleton
	sk.force_update_all_bone_transforms()
	var transforms:Array[Transform3D]=[]
	for j in data.binds.size():
		transforms.append(sk.get_bone_global_pose(data.bind_bones[j])*data.binds[j])
	var vertices:PackedVector3Array=data.vertices
	var weights:PackedFloat32Array=data.weights
	var bones:PackedInt32Array=data.bones
	var minimum:=INF
	for k in vertices.size():
		if (vertices[k].x<0.0)!=(index==0): continue
		var local:=Vector3.ZERO
		for w in 4:
			var ix:=k*4+w
			if weights[ix]>0.0: local+=(transforms[bones[ix]]*vertices[k])*weights[ix]
		minimum=minf(minimum,sk.to_global(local).y)
	return minimum
func reset(actor,hz:int)->void:
	actor.clear_tackle()
	actor.position=Vector3(0,0.02,0)
	actor.velocity=Vector3.ZERO
	actor.rig.rotation.y=0
	actor.facing=Vector3.FORWARD
	actor.stamina=1.0
	for i in 24: actor.animate(1.0/float(hz),0.0,Vector3.ZERO)
func measure(actor,data:Dictionary,hz:int,amount:float,sprint:bool)->void:
	Engine.physics_ticks_per_second=hz
	reset(actor,hz)
	var n:=0
	var minimum:=INF
	var maximum:=-INF
	var anchor_error:=0.0
	var sides:=Vector2.ZERO
	var phase_error:=0.0
	for i in roundi(float(hz)*1.3):
		await physics_frame
		var prior:float=actor.phase
		actor.drive(Vector3.FORWARD*amount,sprint,1.0/float(hz))
		var pace:float=Vector2(actor.velocity.x,actor.velocity.z).length()
		var expected:=fposmod(prior+lerpf(0.90,2.65,clampf(pace/7.4,0.0,1.0))*actor.gait/float(hz),1.0)
		phase_error=maxf(phase_error,absf(expected-actor.phase))
		var bias:float=actor.locomotion.support_bias()
		sides.x=minf(sides.x,bias)
		sides.y=maxf(sides.y,bias)
		for j in 2:
			if not actor.planted[j]: continue
			n+=1
			var y:=sole_height(actor,data,j)
			minimum=minf(minimum,y)
			maximum=maxf(maximum,y)
			anchor_error=maxf(anchor_error,actor.ankle_world(j).distance_to(actor.plant_anchor[j]))
	var label:="%dHz %.2f speed=%s scale=%.2f"%[hz,amount,sprint,actor.rig.scale.y]
	print("GROUNDED_SOLE_240 ",label," samples=",n," sole_mm=",minimum*1000,"..",maximum*1000," anchor_error=",anchor_error," balance=",sides)
	check(n>hz*0.55 and minimum>=-0.006 and maximum<0.018,"actual skinned soles grounded "+label)
	check(anchor_error<0.018 and phase_error<0.00001,"world anchors and physical contact clock unchanged "+label)
	check(sides.x<-0.45 and sides.y>0.45,"both loaded support sides + airborne transitions "+label)
func run()->void:
	var ground:=StaticBody3D.new()
	root.add_child(ground)
	ground.position.y=-0.5
	var collision:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(100,1,100)
	collision.shape=shape
	ground.add_child(collision)
	for height in [155,178,200]:
		var actor=Player.new()
		root.add_child(actor)
		actor.setup(0,Vector3.ZERO,false,9,{"height":height,"weight":70,"speed":60,"physical":60,"stamina":60,"dribble":60})
		var data:=boot_data(actor)
		var lowest:=INF
		for vertex in data.vertices: lowest=minf(lowest,vertex.y)
		check(absf(0.055-lowest-Player.BOOT_ANKLE_SOLE)<0.00001,"calibrated original imported boot mesh "+str(height))
		for hz in [60,120]:
			for scenario in [[0.32,false],[0.55,false],[1.0,true]]:
				await measure(actor,data,hz,scenario[0],scenario[1])
		check(actor.athlete_mesh.mesh.get_surface_count()==5 and actor.athlete_skeleton.get_bone_count()==14,"weighted body and surface budget unchanged")
		actor.queue_free()
		await process_frame
	ground.queue_free()
	await process_frame
	print("GROUNDED_SOLE_240 ",checks-failures,"/",checks)
	quit(failures)
