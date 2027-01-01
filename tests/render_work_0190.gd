extends SceneTree
## CPU microbenchmarks and real scene proofs. Host helper timings are NOT
## physical phone frame rates; optional Vulkan path verifies live radar pixels.
const Motion=preload("res://scripts/cmu_motion.gd")
const Data=preload("res://scripts/cmu_motion_data.gd")
const Extra=preload("res://scripts/cmu_motion_extra_data.gd")
const Atlas=preload("res://scripts/hud_primitives.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
var capture:=false

func _initialize()->void: run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS RENDER_WORK_0190 ",label)
	else:
		failures+=1
		push_error("RENDER_WORK_0190 "+label)

# Exactly the old source sampler. Used only by the benchmark/test.
func original_sample(clip:String,segment:String,phase:float,joint:int,mirror:bool=false)->Quaternion:
	var bank:Dictionary=Data.CLIPS if Data.CLIPS.has(clip) else Extra.CLIPS
	if not bank.has(clip) or not bank[clip].has(segment) or joint<0 or joint>=Data.JOINT_COUNT: return Quaternion.IDENTITY
	var frames:Array=bank[clip][segment]
	var t:=clampf(phase,0.0,1.0)*float(frames.size()-1)
	var a:=floori(t)
	var b:=mini(a+1,frames.size()-1)
	var index:=joint
	if mirror and joint>0: index=joint+5 if joint<=5 else joint-5
	var i:=index*4
	var q0:=Quaternion(frames[a][i],frames[a][i+1],frames[a][i+2],frames[a][i+3]).normalized()
	var q1:=Quaternion(frames[b][i],frames[b][i+1],frames[b][i+2],frames[b][i+3]).normalized()
	var q:=q0.slerp(q1,t-float(a)).normalized()
	if mirror: q=Quaternion(q.x,-q.y,-q.z,q.w)
	return q

func sample_exactness()->Array:
	Motion.normalized_segments.clear()
	var memory_before:=OS.get_static_memory_usage()
	var keys:Array=[]
	var quaternions:=0
	var samples:=0
	var exact:=true
	for bank in [Data.CLIPS,Extra.CLIPS]:
		for clip in bank:
			for segment in bank[clip]:
				keys.append([clip,segment])
				quaternions+=bank[clip][segment].size()*Data.JOINT_COUNT
				for step in range(-1,66):
					var phase:=float(step)/64.0
					for joint in Data.JOINT_COUNT:
						for mirror in [false,true]:
							samples+=1
							if Motion.sample(clip,segment,phase,joint,mirror)!=original_sample(clip,segment,phase,joint,mirror): exact=false
	check(exact,"every recorded clip/segment, all 11 joints and both mirrors exactly equal original sampler")
	check(Motion.sample("unknown","bad",0.5,0)==Quaternion.IDENTITY and Motion.sample("walk","bad",0.5,0)==Quaternion.IDENTITY and Motion.sample("walk","cycle",0.5,11)==Quaternion.IDENTITY,"invalid samples still return identity")
	var cached_count:=0
	var cached_segments:=0
	var readonly:=true
	for clip in Motion.normalized_segments:
		for segment in Motion.normalized_segments[clip]:
			var frames:Array=Motion.normalized_segments[clip][segment]
			cached_segments+=1
			cached_count+=frames.size()
			readonly=readonly and frames.is_read_only()
	check(cached_count==quaternions and cached_segments==keys.size() and readonly,"cache bounded by immutable authored source frames only")
	print("RENDER_WORK_MOCAP samples=",samples," segments=",cached_segments," quaternions=",cached_count," float_payload_bytes=",cached_count*16," host_static_memory_delta_bytes=",OS.get_static_memory_usage()-memory_before)
	return keys

func sample_bench(keys:Array,optimized:bool)->Dictionary:
	# Match-like mix of existing walk/run and action upper-body sampling:
	# 22 players * 8 joint samples * 400 ticks; same ordered inputs.
	var sum:=Vector4.ZERO
	var start:=Time.get_ticks_usec()
	for tick in 400:
		for athlete in 22:
			var phase:=fposmod(float(tick)*0.037+float(athlete)*0.031,1.0)
			for j in 8:
				var k:Array=keys[(tick+athlete+j)%keys.size()] if (tick+athlete)%4==0 else (["walk","cycle"] if j%2==0 else ["run","cycle"])
				var joint:=1+(j/2)%5+(5 if j>=4 else 0)
				var q:=Motion.sample(k[0],k[1],phase,joint,athlete%2==0) if optimized else original_sample(k[0],k[1],phase,joint,athlete%2==0)
				sum+=Vector4(q.x,q.y,q.z,q.w)
	return {"microseconds":Time.get_ticks_usec()-start,"sum":sum}

class OriginalRadar:
	var mesh:=ArrayMesh.new()
	var vertices:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	var indices:=PackedInt32Array()
	func begin()->void:
		vertices.clear()
		uvs.clear()
		indices.clear()
	func quad(rect:Rect2,region:Rect2)->void:
		var base:=vertices.size()
		for local in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			vertices.append(rect.position+rect.size*local)
			uvs.append((region.position+region.size*local)/Atlas.SIZE)
		indices.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3]))
	func finish()->ArrayMesh:
		mesh.clear_surfaces()
		var arrays:=[]; arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		arrays[Mesh.ARRAY_TEX_UV]=uvs
		arrays[Mesh.ARRAY_INDEX]=indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return mesh

func radar_work(batch,h,points:Array[Vector3],tick:int)->void:
	var pitch:Rect2=h.radar_rect().grow(-8.0*h.hud_scale)
	batch.begin()
	batch.quad(pitch.grow(2.0*h.hud_scale),Atlas.PITCH)
	for i in 22:
		var shift:=Vector3(sin(float(tick)*0.02+i)*2.0,0,cos(float(tick)*0.02+i)*2.0)
		batch.quad(Atlas.centered(h.radar_point_in_rect(points[i]+shift,pitch),12.0*h.hud_scale),Atlas.BLUE if i<11 else Atlas.RED)
	batch.quad(Atlas.centered(h.radar_point_in_rect(points[22]+Vector3(float(tick%9)*0.5,0,0),pitch),12.0*h.hud_scale),Atlas.BALL)
	batch.quad(Atlas.centered(h.radar_point_in_rect(points[0],pitch),12.0*h.hud_scale),Atlas.STAR)
	batch.finish()

func radar_bench(batch,h,points:Array[Vector3])->int:
	var start:=Time.get_ticks_usec()
	for tick in 1500: radar_work(batch,h,points,tick)
	return Time.get_ticks_usec()-start

func original_sync_skin(athlete:Node3D)->void:
	var sk:Skeleton3D=athlete.athlete_skeleton
	var upper:=Quaternion.from_euler(athlete.upper_balance)
	var compensate:=upper.inverse()
	if athlete.torso_bone>=0: sk.set_bone_pose_rotation(athlete.torso_bone,upper)
	if athlete.head_bone>=0: sk.set_bone_pose_rotation(athlete.head_bone,Quaternion.from_euler(-athlete.upper_balance*0.58))
	for i in 2:
		var rotations:Array[Vector3]=[athlete.legs[i].rotation,athlete.knees[i].rotation,athlete.ankles[i].rotation,athlete.arms[i].rotation,athlete.elbows[i].rotation,Vector3.ZERO]
		for j in rotations.size():
			var pose:=Quaternion.from_euler(rotations[j])
			sk.set_bone_pose_rotation(athlete.joint_bones[i*6+j],compensate*pose if j==0 else pose)

func skin_bench(athletes:Array,optimized:bool)->int:
	var start:=Time.get_ticks_usec()
	for tick in 220:
		for athlete in athletes:
			athlete.upper_balance.x=sin(float(tick)*0.04)*0.08
			athlete.arms[0].rotation.x=sin(float(tick)*0.07)*0.4
			if optimized: athlete.sync_skin()
			else: original_sync_skin(athlete)
	return Time.get_ticks_usec()-start

func measured_pose(athlete:Node3D)->Array[Quaternion]:
	var expected:Array[Quaternion]=[]
	expected.append(athlete.athlete_skeleton.get_bone_pose_rotation(athlete.torso_bone))
	expected.append(athlete.athlete_skeleton.get_bone_pose_rotation(athlete.head_bone))
	for i in athlete.joint_bones:
		expected.append(athlete.athlete_skeleton.get_bone_pose_rotation(i))
	return expected

func draw_frame(h)->void:
	h.queue_redraw()
	await process_frame
	await process_frame
	if capture: await RenderingServer.frame_post_draw

func blue_at(h,point:Vector2)->float:
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty(): return -10.0
	var pixel_coord:=Vector2i(h.get_global_transform_with_canvas()*point)
	var scale:=Vector2(image.get_size())/root.get_visible_rect().size
	pixel_coord=Vector2i(Vector2(pixel_coord)*scale)
	var total:=0.0
	for x in range(-1,2):
		for y in range(-1,2):
			var sample:=pixel_coord+Vector2i(x,y)
			if not Rect2i(Vector2i.ZERO,image.get_size()).has_point(sample): return -10.0
			var c:=image.get_pixelv(sample)
			total+=c.b-maxf(c.r,c.g)
	return total/9.0

func run()->void:
	capture="--render-proof" in OS.get_cmdline_user_args()
	if capture: check(RenderingServer.get_rendering_device()!=null and RenderingServer.get_current_rendering_driver_name()=="vulkan","actual Vulkan device")
	var keys:=sample_exactness()
	# Actual 11v11 scene and its production HUD.
	Career.session={}
	Profile.current=Profile.defaults()
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	m.set_physics_process(false)
	m.ball.freeze=true
	m.ball.linear_velocity=Vector3.ZERO
	m.restart=""
	m.carrier=m.user
	var h=m.controls
	h.set_process(false)
	h.set_physics_process(false)
	var points:Array[Vector3]=[]
	for p in m.players: points.append(p.position)
	points.append(m.ball.position)
	var exact_pose:=true
	for tick in 8:
		for p in m.players:
			p.upper_balance=Vector3(0.07*tick,0.09,-0.03*tick)
			for j in 2:
				p.legs[j].rotation=Vector3(0.1*tick,-0.04*j,0.06)
				p.knees[j].rotation=Vector3(-0.2*tick,0,0.005*j)
				p.ankles[j].rotation=Vector3(0.08*tick,0.02*j,0)
				p.arms[j].rotation=Vector3(-0.09*tick,0,0.025*j)
				p.elbows[j].rotation=Vector3(0.14*tick,0,0)
			original_sync_skin(p)
			var expected:=measured_pose(p)
			p.sync_skin()
			if expected!=measured_pose(p): exact_pose=false
	check(exact_pose,"actual 22 weighted skeletons preserve all 14 joint rotations across pose updates")
	var previous:=OriginalRadar.new()
	var next:=Atlas.new()
	var exact_geometry:=true
	for tick in 40:
		radar_work(previous,h,points,tick)
		radar_work(next,h,points,tick)
		exact_geometry=exact_geometry and next.vertices==previous.vertices and next.uvs==previous.uvs and next.indices==previous.indices
	check(exact_geometry,"all 100 positions, UVs and 150 indices exactly equal old radar across moving roster")
	check(next.topology_rebuilds==1 and next.vertex_updates==39 and next.mesh.get_surface_count()==1 and next.can_stream_positions,"moving full roster updates only 800-byte position buffer")
	radar_work(next,h,points,39)
	check(next.unchanged_frames==1 and next.vertex_updates==39,"unchanged radar frame requires no GPU upload")
	var moved:=Atlas.new()
	moved.begin()
	moved.quad(Rect2(100,100,40,40),Atlas.PITCH)
	moved.finish()
	moved.begin()
	moved.quad(Rect2(280,170,80,65),Atlas.PITCH)
	moved.finish()
	check(moved.topology_rebuilds==1 and moved.vertex_updates==1 and moved.mesh.custom_aabb==AABB(Vector3(280,170,-0.01),Vector3(80,65,0.02)),"streamed layout changes also update actual mesh bounds")
	if not capture:
		var old_sample_times:Array[int]=[]
		var new_sample_times:Array[int]=[]
		var old_radar_times:Array[int]=[]
		var new_radar_times:Array[int]=[]
		var old_skin_times:Array[int]=[]
		var new_skin_times:Array[int]=[]
		var same_checksum:=true
		for trial in 5:
			var before:Dictionary
			var after:Dictionary
			if trial%2==0:
				before=sample_bench(keys,false); after=sample_bench(keys,true)
				old_radar_times.append(radar_bench(OriginalRadar.new(),h,points)); new_radar_times.append(radar_bench(Atlas.new(),h,points))
				old_skin_times.append(skin_bench(m.players,false)); new_skin_times.append(skin_bench(m.players,true))
			else:
				after=sample_bench(keys,true); before=sample_bench(keys,false)
				new_radar_times.append(radar_bench(Atlas.new(),h,points)); old_radar_times.append(radar_bench(OriginalRadar.new(),h,points))
				new_skin_times.append(skin_bench(m.players,true)); old_skin_times.append(skin_bench(m.players,false))
			same_checksum=same_checksum and before.sum==after.sum
			old_sample_times.append(before.microseconds)
			new_sample_times.append(after.microseconds)
		check(same_checksum,"all five 70,400-sample mocap benchmark rounds have identical output checksum")
		old_sample_times.sort(); new_sample_times.sort(); old_radar_times.sort(); new_radar_times.sort(); old_skin_times.sort(); new_skin_times.sort()
		print("RENDER_WORK_BENCH ",JSON.stringify({"host_cpu_only":true,"phone_fps":false,"mocap_samples_per_round":70400,"sample_original_us":old_sample_times,"sample_cached_us":new_sample_times,"sample_original_median_us":old_sample_times[2],"sample_cached_median_us":new_sample_times[2],"radar_frames_per_round":1500,"radar_original_us":old_radar_times,"radar_streamed_us":new_radar_times,"radar_original_median_us":old_radar_times[2],"radar_streamed_median_us":new_radar_times[2],"skin_athlete_updates_per_round":4840,"skin_original_us":old_skin_times,"skin_direct_us":new_skin_times,"skin_original_median_us":old_skin_times[2],"skin_direct_median_us":new_skin_times[2]}))
	await draw_frame(h)
	var b=h.radar_batch
	var first_rebuilds:int=b.topology_rebuilds
	var first_updates:int=b.vertex_updates
	var new_pos:=Vector3(31,0.02,48)
	var new_center:Vector2=h.radar_point(new_pos)
	var before_blue:=blue_at(h,new_center) if capture else 0.0
	m.players[1].position=new_pos
	await draw_frame(h)
	b=h.radar_batch
	var at:Vector2=(b.vertices[8]+b.vertices[10])*0.5
	check(at.is_equal_approx(new_center) and b.mesh.get_surface_count()==1 and b.topology_rebuilds==first_rebuilds and b.vertex_updates>first_updates,"actual HUD movement streams live vertex position with no new surface")
	if capture:
		var after_blue:=blue_at(h,new_center)
		check(after_blue>0.20 and after_blue-before_blue>0.18,"actual Vulkan framebuffer blue athlete marker arrives at new location")
		var shadows:=m.get_node("AthleteContactShadows") as MultiMeshInstance3D
		var footprint:=shadows.to_global(shadows.multimesh.get_instance_transform(1).origin)
		check(Vector2(footprint.x,footprint.z).distance_to(Vector2(new_pos.x,new_pos.z))<0.001 and absf(footprint.y-0.052)<0.001,"actual Vulkan instance matrix follows moved athlete")
		print("RADAR_STREAM_VULKAN before_blue=",before_blue," after_blue=",after_blue," draw_calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var rebuilds:int=b.topology_rebuilds
	m.players[1].discipline_dismissed=true
	await draw_frame(h)
	check(b.topology_rebuilds==rebuilds+1 and b.vertices.size()==96 and b.indices.size()==144 and b.mesh.get_surface_count()==1,"red-card topology actually removes one marker and rebuilds once")
	if capture:
		check(blue_at(h,new_center)<0.18,"actual Vulkan dismissed marker disappears")
		var shadows:=m.get_node("AthleteContactShadows") as MultiMeshInstance3D
		check(shadows.multimesh.visible_instance_count==21,"actual Vulkan shadow batch excludes dismissed player")
	rebuilds=b.topology_rebuilds
	m.on_field=false
	await draw_frame(h)
	check(b.topology_rebuilds==rebuilds+1 and b.vertices.size()==92 and b.indices.size()==138 and b.uvs[88].is_equal_approx(Atlas.BALL.position/Atlas.SIZE),"bench removes star while ball stays above remaining roster")
	# The comparison batches and the live radar batch own ArrayMesh RIDs.
	# Release the test's strong references before dismantling their CanvasItem,
	# then let the Vulkan server process both deletion and an empty frame.
	# Never force-terminate after printing a pass: the engine must exit normally.
	previous=null
	next=null
	moved=null
	b=null
	m.hide()
	m.queue_free()
	await process_frame
	h=null
	m=null
	if capture:
		for frame in 3:
			await process_frame
			await RenderingServer.frame_post_draw
		RenderingServer.force_sync()
		print("RENDER_WORK_VULKAN_CLEANUP completed")
	print("RENDER_WORK_0190 ",checks-failures,"/",checks)
	# Run returns (releasing coroutine locals) before engine shutdown.
	quit.call_deferred(1 if failures else 0)
