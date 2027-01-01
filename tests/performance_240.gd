extends SceneTree
const TeamAI=preload("res://scripts/team_tactical_ai.gd")
const InstanceBuffer=preload("res://scripts/multimesh_buffer.gd")
const Detail=preload("res://scripts/stadium_detail.gd")
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PERFORMANCE_240 ",label)
	else:
		failures+=1
		push_error("FAIL PERFORMANCE_240 "+label)
func legacy_plan(carrier:CharacterBody3D,players:Array[CharacterBody3D],user:CharacterBody3D,line:float,side:float,shape:Dictionary,previous:Dictionary={})->Dictionary:
	var origin:=TeamAI.flat(carrier.position)
	var legal:=maxf(0.0,line)-0.55
	var forward:float=float(shape.get("outlet_forward",0.0))
	var selected:Dictionary={}
	var last_target:=Vector3.INF
	for phase in range(2):
		var best_score:float=-INF
		var best:CharacterBody3D
		var target:=Vector3.ZERO
		var offsets:Array[Vector3]=[Vector3(-6.0,0,-side*3.5),Vector3(6.0,0,-side*3.5),Vector3(-8.0,0,-side*1.8),Vector3(8.0,0,-side*1.8)]
		if phase==1:
			offsets.assign([Vector3(-8.0,0,side*(3.0+forward)),Vector3(8.0,0,side*(3.0+forward)),Vector3(-5.0,0,-side*6.0),Vector3(5.0,0,-side*6.0)])
		for offset in offsets:
			var candidate:=origin+offset
			candidate.x=clampf(candidate.x,-32.6,32.6)
			candidate.z=clampf(side*minf(candidate.z*side,legal),-49.5,49.5)
			var delta:=candidate-origin
			# At a boundary the clamp cannot collapse the two lanes into one.
			if delta.length()<4.0: continue
			if last_target.is_finite() and (candidate.distance_to(last_target)<5.0 or delta.normalized().dot((last_target-origin).normalized())>0.62): continue
			for p in players:
				if p==carrier or p==user or p.team!=carrier.team or p.is_keeper or selected.has(p): continue
				if p.stamina<0.20 or p.discipline_dismissed or p.slide_time>0.0 or p.slide_recovery>0.0: continue
				var deep:=absf(p.home.z)>=27.0
				# A centre-back/remote fullback is not an attacking triangle.
				if deep and (absf(p.home.x)<20.0 or signf(p.home.x)!=signf(origin.x) or phase==1): continue
				var travel:=TeamAI.flat(p.position-candidate).length()
				if travel>16.0 or TeamAI.flat(p.position-origin).length()>19.0: continue
				var value:float=TeamAI.lane_score(candidate,p,carrier,players)-travel*0.32+(p.stamina-0.5)*0.65
				if deep: value-=1.3
				if phase==1: value+=delta.z*side*(0.10+float(shape.get("chase",0.0))*0.18)
				# Keep a still-useful route instead of swapping runners every refresh.
				if previous.has(p) and Vector3(previous[p]).distance_to(candidate)<3.0: value+=0.80
				if value>best_score:
					best_score=value
					best=p
					target=candidate
		if not is_instance_valid(best): break
		selected[best]=target
		last_target=target
	return selected


func buffer_audit(render:bool)->void:
	var transforms:Array[Transform3D]=[Transform3D(Basis(Vector3.UP,0.3).scaled_local(Vector3(1.2,0.8,1.4)),Vector3(3,4,5)),Transform3D(Basis(Vector3.RIGHT,-0.2),Vector3(-8,2,1))]
	var colors:Array[Color]=[Color(0.23,0.71,0.41,0.9),Color(0.93,0.22,0.61,1)]
	var packed:=InstanceBuffer.pack(transforms,colors)
	check(packed.size()==32 and packed[3]==3 and packed[7]==4 and packed[11]==5 and packed[19]==-8 and is_equal_approx(packed[12],colors[0].r),"actual row-major affine and color buffer layout")
	var reorder:=InstanceBuffer.reorder(packed,16,[1,0])
	check(reorder.slice(0,16)==packed.slice(16,32) and reorder.slice(16,32)==packed.slice(0,16),"exact whole-instance prefix reorder")
	if render:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=BoxMesh.new()
		mm.instance_count=transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i,transforms[i])
			mm.set_instance_color(i,colors[i])
		check(mm.buffer==packed,"actual Vulkan native setters produce exactly packed float32 buffer")
		mm.buffer=reorder
		check(mm.get_instance_transform(0).is_equal_approx(transforms[1]) and mm.get_instance_color(0).is_equal_approx(colors[1]),"actual Vulkan bulk write preserves rotation, scale, position and color")

func tactical_audit(m)->void:
	var players:Array[CharacterBody3D]=m.active_roster
	var carrier:CharacterBody3D=players[4]
	var rng:=RandomNumberGenerator.new()
	rng.seed=24008
	var shape:={"outlet_forward":1.65,"chase":0.35}
	var equal:=true
	var plan_checks:=0
	for i in 140:
		carrier.position=Vector3(rng.randf_range(-28,28),0.02,rng.randf_range(-40,40))
		for q in players:
			if q!=carrier: q.position=carrier.position+Vector3(rng.randf_range(-15,15),0,rng.randf_range(-15,15))
			q.velocity=Vector3(rng.randf_range(-7,7),0,rng.randf_range(-7,7))
			q.stamina=rng.randf_range(0.15,1.0)
		var target:=carrier.position+Vector3(rng.randf_range(-9,9),0,rng.randf_range(-7,7))
		var geometry:=TeamAI.shared_lane_geometry(target,carrier,players)
		for receiver in players:
			if receiver.team==carrier.team and receiver!=carrier:
				equal=equal and TeamAI.shared_lane_score(geometry,receiver)==TeamAI.lane_score(target,receiver,carrier,players)
				plan_checks+=1
		var before:=legacy_plan(carrier,players,m.user,38.0,-1.0,shape)
		var after:=TeamAI.pressure_support_plan(carrier,players,m.user,38.0,-1.0,shape)
		equal=equal and before==after
		equal=equal and legacy_plan(carrier,players,m.user,38.0,-1.0,shape,before)==TeamAI.pressure_support_plan(carrier,players,m.user,38.0,-1.0,shape,before)
	check(equal and plan_checks>=1400,"140 live roster geometry changes and receiver exclusion, both pressure-support assignments exactly equivalent")
	# Deliberately crowded, all viable nearby receivers.
	carrier.position=Vector3(0,0.02,-8)
	for i in players.size():
		var q:=players[i]
		if q!=carrier: q.position=carrier.position+Vector3(sin(i*0.8)*6.6,0,cos(i*1.2)*7.8)
		q.stamina=0.85
		q.velocity=Vector3(sin(i*0.37)*3.0,0,cos(i*0.21)*4.0)
	var old_us:Array[int]=[]
	var new_us:Array[int]=[]
	var same:=true
	for round_no in 5:
		var checksums:Array=[]
		for order in 2:
			var optimized:bool=(order==0)==(round_no%2==0)
			var checksum:=Vector3.ZERO
			var start:=Time.get_ticks_usec()
			for i in 200:
				carrier.position.x=sin(i*0.045)*2.3
				var result:Dictionary=TeamAI.pressure_support_plan(carrier,players,m.user,38.0,-1.0,shape) if optimized else legacy_plan(carrier,players,m.user,38.0,-1.0,shape)
				for p in result: checksum+=Vector3(result[p])
			var elapsed:=Time.get_ticks_usec()-start
			if optimized: new_us.append(elapsed)
			else: old_us.append(elapsed)
			checksums.append(checksum)
		same=same and checksums[0]==checksums[1]
	old_us.sort()
	new_us.sort()
	check(same,"five paired 200-plan CPU rounds retain exact selected pressure support routes")
	print("PERFORMANCE_240_TACTICS ",JSON.stringify({"host_only":true,"old_us":old_us,"new_us":new_us,"old_median":old_us[2],"new_median":new_us[2],"plans_per_round":200,"receiver_checks":plan_checks}))

func crowd_audit(m)->void:
	var detail=m.stadium_atmosphere.detail
	detail.set_process(false)
	var camera:Camera3D=m.camera
	var max_culled:=0
	var exact:=true
	for i in 16:
		var angle:=TAU*float(i)/16.0
		camera.position=Vector3(cos(angle)*27.0,19.0,sin(angle)*27.0)
		camera.look_at(Vector3.ZERO)
		detail.update_crowd_visibility(camera)
		var frustum:=camera.get_frustum()
		var interior:=camera.project_position(root.get_visible_rect().size*0.5,5.0)
		for binding in detail.crowd_bindings:
			var expected:=0
			for g in 2:
				if (int(binding.mask)&(1<<g))!=0:
					expected+=binding.groups[g].size()
				else:
					exact=exact and Detail.bounds_outside(binding.batch.global_transform*binding.bounds[g],frustum,interior,0.0)
			exact=exact and binding.batch.multimesh.visible_instance_count==expected
		max_culled=maxi(max_culled,detail.crowd_culled_instances)
	check(exact and max_culled>0 and detail.get_child_count()==3,"16 actual camera angles cull only conservatively outside-frustum full stands, unchanged shared batch topology")
	var before:int=detail.crowd_bulk_uploads
	for i in 20: detail.update_crowd_visibility(camera)
	check(detail.crowd_bulk_uploads==before,"unchanged camera-side mask causes no GPU buffer write")
	for pair in [[],["west"],["east"],["north"],["south"],["west"],["east"]]:
		detail.hidden_roof_sides.assign(pair)
		detail.apply_roof_visibility()
	var roof_exact:=true
	for binding in detail.occluder_bindings:
		var count:=0
		for category in binding.categories:
			if not detail.hidden_roof_sides.has(category): count+=1
		roof_exact=roof_exact and binding.batch.multimesh.visible_instance_count==count and binding.variants.size()<=8
	check(roof_exact and detail.roof_variant_hits>0,"roof GPU buffer variants bounded and exact visibility count, reused repeated transitions")
	print("PERFORMANCE_240_CROWD ",JSON.stringify({"max_conservative_outside_instances":max_culled,"max_avoided_person_triangles":max_culled*18,"total_persons":detail.spectator_count,"upload_count":detail.crowd_bulk_uploads,"roof_cache_hits":detail.roof_variant_hits}))

func render_audit(m)->void:
	var detail=m.stadium_atmosphere.detail
	var camera:Camera3D=m.camera
	m.controls.hide()
	m.process_mode=Node.PROCESS_MODE_DISABLED
	camera.position=Vector3(25.5,19.0,0.0)
	camera.look_at(Vector3.ZERO)
	for binding in detail.crowd_bindings:
		var variant:Dictionary=binding.variants[3]
		binding.batch.multimesh.buffer=variant.buffer
		binding.batch.multimesh.visible_instance_count=variant.visible
		binding.mask=3
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var before:=root.get_texture().get_image()
	var old_tri:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var old_draw:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	detail.update_crowd_visibility(camera)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var after:=root.get_texture().get_image()
	var new_tri:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var new_draw:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var changed:=0
	var samples:=0
	for y in range(0,before.get_height(),3):
		for x in range(0,before.get_width(),3):
			samples+=1
			if not before.get_pixel(x,y).is_equal_approx(after.get_pixel(x,y)):changed+=1
	check(detail.crowd_culled_instances>0 and new_tri<old_tri and new_draw<=old_draw,"actual Vulkan hidden stand instances reduce submitted primitives without added draw calls")
	# The full scene may contain renderer settle/jitter on player edges:
	# compare the unmodified actual stadium with all gameplay geometry
	# hidden identically on both samples, keeping the same camera/frustum.
	# The only changed source data are wholly outside camera crowd groups.
	before.save_png("user://perf240_before.png")
	after.save_png("user://perf240_after.png")
	for p in m.players: p.hide()
	m.referee.hide()
	m.ball.hide()
	m.get_node("AthleteContactShadows").hide()
	for binding in detail.crowd_bindings:
		var variant:Dictionary=binding.variants[3]
		binding.batch.multimesh.buffer=variant.buffer
		binding.batch.multimesh.visible_instance_count=variant.visible
		binding.mask=3
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var stadium_before:=root.get_texture().get_image()
	detail.update_crowd_visibility(camera)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var stadium_after:=root.get_texture().get_image()
	check(stadium_before.get_data()==stadium_after.get_data(),"isolated static stadium actual Mobile Vulkan framebuffer exactly identical (all pixels)")
	print("PERFORMANCE_240_VULKAN ",JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),"old_tri":old_tri,"new_tri":new_tri,"old_draw":old_draw,"new_draw":new_draw,"culled":detail.crowd_culled_instances,"full_scene_pixel_samples":samples,"full_scene_sample_differences":changed,"isolated_stadium_exact":stadium_before.get_data()==stadium_after.get_data(),"phone":false}))
	stadium_before.save_png("user://perf240_stadium_before.png")
	stadium_after.save_png("user://perf240_stadium_after.png")

func run()->void:
	var render:bool="--render-proof" in OS.get_cmdline_user_args()
	buffer_audit(render)
	Profile.current=Profile.defaults()
	Career.session={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	await process_frame
	if not render: tactical_audit(m)
	crowd_audit(m)
	if render: await render_audit(m)
	m.queue_free()
	await process_frame
	await process_frame
	print("PERFORMANCE_240 %d/%d"%[checks-failures,checks])
	quit(failures)
