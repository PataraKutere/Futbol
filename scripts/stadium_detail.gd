extends Node3D
## Purely visual bowl dressing: two spectator batches and one architecture
## batch. Stable instance distribution (never uses match RNG), no collisions,
## animation/skeletons, light/shadow draw passes or per-frame CPU work.
const ROWS:=5
const InstanceBuffer=preload("res://scripts/multimesh_buffer.gd")
var roof_bulk_uploads:=0
var roof_variant_hits:=0
var crowd_bindings:Array[Dictionary]=[]
var crowd_bulk_uploads:=0
var crowd_culled_instances:=0
var crowd_render_enabled:=DisplayServer.get_name()!="headless"
const CameraClearance=preload("res://scripts/stadium_camera_clearance.gd")
const Venue=preload("res://scripts/stadium_venue.gd")
const Turf=preload("res://turf.gdshader")
const TurfNoise=preload("res://assets/turf_noise_210.png")
static var turf_texture_bound:=false
const PALETTE:Array[Color]=[
	Color("#9ab0c5"),Color("#596d84"),Color("#a85555"),Color("#8594a9"),
	Color("#c8ccd0"),Color("#526873"),Color("#7693a0"),Color("#ba9260"),
	Color("#707c9e"),Color("#a9b2a6"),Color("#4f5d71")]
var spectator_count:=0
var architecture_count:=0
var roof_bounds:Dictionary={}
var occluder_bindings:Array[Dictionary]=[]
var hidden_roof_sides:Array[String]=[]
var home_spectators:=0
var visiting_spectators:=0
var fascia_color:=Color.TRANSPARENT
# Identical geometry across venues; cache static meshes, never shared
# mutable colors, instance buffers or atmosphere materials.
static var shared_spectator_mesh:ArrayMesh
static var shared_architecture_mesh:BoxMesh

func populate(atmosphere:Node3D) -> void:
	# Shared default sampler on the existing field shader, bound before
	# match pitch creation. No modification to match material setup.
	if not turf_texture_bound:
		Turf.set_default_texture_parameter("turf_noise",TurfNoise)
		turf_texture_bound=true
	if shared_spectator_mesh==null: shared_spectator_mesh=spectator_mesh()
	if shared_architecture_mesh==null: shared_architecture_mesh=BoxMesh.new()
	var crowd_mesh:=shared_spectator_mesh
	var venue:Dictionary=atmosphere.venue_profile
	var side_transforms:Array[Transform3D]=[]
	var side_colors:Array[Color]=[]
	var end_transforms:Array[Transform3D]=[]
	var end_colors:Array[Color]=[]
	# Align with existing seats. Leave deliberate family/group gaps and aisles
	# completely open; a deterministic local integer hash creates variation.
	for side in [-1,1]:
		for row in range(ROWS):
			for block in range(9):
				for seat in range(14):
					var h:=hash_seat(side,row,block,seat,13)
					if h%100>=int(venue.side_density):
						continue
					var z:float=-51.0+block*12.0+seat*0.72
					var x:float=side*(39.0+row*1.8)
					append_person(side_transforms,side_colors,Vector3(x,row*0.66+0.47,z),-side*PI*0.5,h,venue,Venue.visiting_sector(venue,false,side,block))
	for end in [-1,1]:
		for row in range(ROWS):
			for block in range(8):
				for seat in range(8):
					var h:=hash_seat(end,row,block,seat,91)
					if h%100>=int(venue.end_density):
						continue
					var x:float=-36.4+block*9.7+seat*0.82
					var z:float=end*(57.2+row*1.8)
					append_person(end_transforms,end_colors,Vector3(x,row*0.66+0.52,z),PI if end>0 else 0.0,h,venue,Venue.visiting_sector(venue,true,end,block))
	var side_crowd:=create_batch("SideSpectators",crowd_mesh,side_transforms,side_colors,true)
	var end_crowd:=create_batch("EndSpectators",crowd_mesh,end_transforms,end_colors,true)
	register_crowd_batch(side_crowd,side_transforms,side_colors,true)
	register_crowd_batch(end_crowd,end_transforms,end_colors,false)
	atmosphere.register_stand_material(side_crowd.material_override,Color.WHITE)
	atmosphere.register_stand_material(end_crowd.material_override,Color.WHITE)
	spectator_count=side_transforms.size()+end_transforms.size()
	var style_transforms:Array[Transform3D]=[]
	var style_colors:Array[Color]=[]
	var rails:=Color("#77818a")
	var fascia:=Venue.fascia(venue)
	var stair:=Color("#777e7d")
	var rear:=Venue.rear(venue)
	# Roof depth, underside lattice, front parapet and discrete concrete treads.
	# All geometry is the same architecture MultiMesh with instance colors.
	for side in [-1,1]:
		add_box(style_transforms,style_colors,Vector3(side*39.1,6.46,0),Vector3(0.22,0.52,112),fascia)
		add_box(style_transforms,style_colors,Vector3(side*48.7,4.44,0),Vector3(0.22,4.22,112),rear)
		add_box(style_transforms,style_colors,Vector3(side*38.0,0.44,0),Vector3(0.16,0.13,105),rails)
		for z in range(-48,49,12):
			add_box(style_transforms,style_colors,Vector3(side*44,6.32,z),Vector3(9.8,0.20,0.15),rails)
			add_box(style_transforms,style_colors,Vector3(side*38.1,0.24,z),Vector3(0.14,0.48,0.14),rails)
		for block in range(8):
			var z:float=-51.0+block*12.0+10.6
			for row in range(ROWS):
				add_box(style_transforms,style_colors,Vector3(side*(39.0+row*1.8),row*0.66+0.337,z),Vector3(1.7,0.035,1.45),stair.lerp(rear,float(row)*0.024))
				add_box(style_transforms,style_colors,Vector3(side*(39.0+row*1.8),row*0.66+0.68,z+0.8),Vector3(0.09,0.66,0.09),rails)
	for end in [-1,1]:
		add_box(style_transforms,style_colors,Vector3(0,6.46,end*56.15),Vector3(78,0.52,0.22),fascia)
		add_box(style_transforms,style_colors,Vector3(0,0.43,end*56.2),Vector3(77,0.13,0.14),rails)
		for x in range(-36,37,12):
			add_box(style_transforms,style_colors,Vector3(x,6.32,end*61),Vector3(0.15,0.20,9.8),rails)
		for block in range(7):
			var x:float=-36.4+block*9.7+7.4
			for row in range(ROWS):
				add_box(style_transforms,style_colors,Vector3(x,row*0.66+0.337,end*(57.2+row*1.8)),Vector3(1.6,0.035,1.7),stair.lerp(rear,float(row)*0.024))
				add_box(style_transforms,style_colors,Vector3(x+0.9,row*0.66+0.68,end*(57.2+row*1.8)),Vector3(0.09,0.66,0.09),rails)
	# Two technical-area shelters with bench backs, a low rear wall and
	# roof ribs. Behind advertising and entirely outside the playable pitch.
	# Reuse the existing architecture batch: no new materials or draw passes.
	for side in [-1,1]:
		for offset in [-10.0,10.0]:
			var x:float=side*37.25
			var z:float=offset
			var charcoal:=Color("#263441")
			var metallic:=Color("#637687")
			add_box(style_transforms,style_colors,Vector3(x,1.92,z),Vector3(1.24,0.10,6.4),charcoal)
			add_box(style_transforms,style_colors,Vector3(x+side*0.56,1.16,z),Vector3(0.12,1.47,6.4),charcoal)
			add_box(style_transforms,style_colors,Vector3(x,0.17,z),Vector3(1.24,0.15,6.4),metallic)
			add_box(style_transforms,style_colors,Vector3(x,0.62,z),Vector3(0.60,0.13,6.0),fascia)
			add_box(style_transforms,style_colors,Vector3(x+side*0.25,0.93,z),Vector3(0.14,0.62,6.0),fascia)
			for end in [-1,1]:
				add_box(style_transforms,style_colors,Vector3(x,1.06,z+end*3.1),Vector3(1.16,1.70,0.10),metallic)
			for rib in [-2.2,0.0,2.2]:
				add_box(style_transforms,style_colors,Vector3(x,1.98,z+rib),Vector3(1.32,0.08,0.07),metallic)
	# Genuine 3D upper level: visible press boxes, structural pillars and
	# deep layered roof edges behind the occupied lower bowl. Every part
	# reuses this existing batch; no collision, shadow pass, or new draw call.
	var upper_dark:=Color("#263441")
	var glass_blue:=Color("#344f60")
	var pillar:=Color("#64727b")
	for side in [-1,1]:
		add_box(style_transforms,style_colors,Vector3(side*50.2,6.92,0),Vector3(3.8,0.22,111.5),upper_dark)
		add_box(style_transforms,style_colors,Vector3(side*51.5,8.26,0),Vector3(0.20,2.35,112.0),rear)
		add_box(style_transforms,style_colors,Vector3(side*49.4,9.67,0),Vector3(5.45,0.24,112.5),upper_dark)
		add_box(style_transforms,style_colors,Vector3(side*46.8,9.48,0),Vector3(0.18,0.42,112.5),fascia)
		for z in range(-48,49,12):
			var reflection:=0.08+float(posmod(z/12+side*3,5))*0.035
			add_box(style_transforms,style_colors,Vector3(side*48.75,8.12,z),Vector3(0.22,1.68,10.9),glass_blue.lerp(Color("#91a8b2"),reflection))
			add_box(style_transforms,style_colors,Vector3(side*48.57,8.12,z-5.72),Vector3(0.26,2.42,0.32),pillar)
			add_box(style_transforms,style_colors,Vector3(side*49.3,9.42,z),Vector3(4.4,0.12,0.20),pillar)
	for end in [-1,1]:
		add_box(style_transforms,style_colors,Vector3(0,6.92,end*67.0),Vector3(78,0.22,3.4),upper_dark)
		add_box(style_transforms,style_colors,Vector3(0,8.26,end*68.2),Vector3(78,2.34,0.2),rear)
		add_box(style_transforms,style_colors,Vector3(0,9.67,end*66.3),Vector3(78.4,0.24,5.4),upper_dark)
		add_box(style_transforms,style_colors,Vector3(0,9.48,end*63.6),Vector3(78.4,0.42,0.18),fascia)
		for x in range(-32,33,16):
			var reflection:=0.07+float(posmod(x/16+end*2,5))*0.035
			add_box(style_transforms,style_colors,Vector3(x,8.12,end*65.4),Vector3(14.8,1.68,0.22),glass_blue.lerp(Color("#91a8b2"),reflection))
			add_box(style_transforms,style_colors,Vector3(x-7.65,8.12,end*65.22),Vector3(0.32,2.42,0.26),pillar)
	# Reallocate the eighteen subpixel press-box mullions to real
	# pitch-facing section fascia. The lowering edge of the grandstand
	# reads as a structural frame and venue-specific colored panels.
	# Same count/triangles; existing pillars preserve window rhythm.
	for side in [-1,1]:
		for z in range(-48,49,12):
			var panel_color:=fascia.lerp(upper_dark,0.26 if posmod(z+48,24)==0 else 0.55)
			add_box(style_transforms,style_colors,Vector3(side*38.94,6.46,z),Vector3(0.19,0.37,10.95),panel_color)
	# Concourses have a believable access doorway between stand sections.
	# Four recessed portals reuse the same colored-box draw batch.
	var portal_dark:=Color("#17222a")
	var concrete:=Color("#a1a8ac")
	for side in [-1,1]:
		for z in [-18.0,18.0]:
			var x:float=side*48.48
			add_box(style_transforms,style_colors,Vector3(x,2.22,z),Vector3(0.16,2.25,2.75),portal_dark)
			add_box(style_transforms,style_colors,Vector3(x-side*0.13,2.22,z-1.46),Vector3(0.28,2.40,0.20),concrete)
			add_box(style_transforms,style_colors,Vector3(x-side*0.13,2.22,z+1.46),Vector3(0.28,2.40,0.20),concrete)
			add_box(style_transforms,style_colors,Vector3(x-side*0.13,3.46,z),Vector3(0.28,0.25,3.12),fascia)
	var architecture:=create_batch("StadiumArchitecture",shared_architecture_mesh,style_transforms,style_colors,false)
	atmosphere.register_stand_material(architecture.material_override,Color.WHITE)
	architecture_count=style_transforms.size()
	fascia_color=style_colors[0]
	var categories:Array[String]=[]
	for t in style_transforms: categories.append(CameraClearance.category(t.origin,t.basis.get_scale().abs()))
	register_occluder_batch(architecture,style_transforms,categories,style_colors)

# Roof instances keep their original shared material/batch and geometry.
# Only when the facing stand changes, move visible instances to the prefix
# of each MultiMesh. visible_instance_count removes the hidden geometry
# from rendering entirely without extra draws, shaders or degenerate meshes.
func register_occluder_batch(batch:MultiMeshInstance3D,transforms:Array[Transform3D],categories:Array[String],colors:Array[Color]=[])->void:
	var tagged:=false
	for i in categories.size():
		var category:=categories[i]
		if category.is_empty(): continue
		tagged=true
		if not roof_bounds.has(category): roof_bounds[category]=[]
		roof_bounds[category].append(transforms[i]*AABB(Vector3.ONE*-0.5,Vector3.ONE))
	if tagged:
		occluder_bindings.append({"batch":batch,"transforms":transforms,"categories":categories,"colors":colors,
			"source":InstanceBuffer.pack(transforms,colors),"variants":{}})

func apply_roof_visibility()->void:
	var normalized:=hidden_roof_sides.duplicate()
	normalized.sort()
	var key:=str(normalized)
	for binding in occluder_bindings:
		var batch:MultiMeshInstance3D=binding.batch
		var mm:=batch.multimesh
		var categories:Array=binding.categories
		var colors:Array=binding.colors
		var variants:Dictionary=binding.variants
		if variants.has(key):
			roof_variant_hits+=1
		else:
			var order:Array[int]=[]
			var hidden_indices:Array[int]=[]
			for i in categories.size():
				if hidden_roof_sides.has(categories[i]): hidden_indices.append(i)
				else: order.append(i)
			var visible_count:=order.size()
			order.append_array(hidden_indices)
			if variants.size()>=8: variants.erase(variants.keys()[0])
			variants[key]={"buffer":InstanceBuffer.reorder(binding.source,12 if colors.is_empty() else 16,order),"visible":visible_count}
		var variant:Dictionary=variants[key]
		mm.buffer=variant.buffer
		mm.visible_instance_count=variant.visible
		roof_bulk_uploads+=1

# Each MultiMesh still contains both original stands, with the same static
# mesh, materials and complete roster. When an entire stand is outside a
# camera-frustum plane by a conservative margin, submit only the other
# prefix. No visible person's triangles can intersect the viewport.
func register_crowd_batch(batch:MultiMeshInstance3D,transforms:Array[Transform3D],colors:Array[Color],side_stand:bool)->void:
	var groups:Array=[[],[]]
	var bounds:Array[AABB]=[AABB(),AABB()]
	var mesh_bounds:=batch.multimesh.mesh.get_aabb()
	for i in transforms.size():
		var t:=transforms[i]
		var g:=0 if (t.origin.x if side_stand else t.origin.z)<0.0 else 1
		var instance_bounds:=t*mesh_bounds
		if groups[g].is_empty(): bounds[g]=instance_bounds
		else: bounds[g]=bounds[g].merge(instance_bounds)
		groups[g].append(i)
	var source:=InstanceBuffer.pack(transforms,colors)
	# Keep the full original bounds fixed across prefix changes. Godot's
	# automatic MultiMesh bounds can change with visible_instance_count,
	# affecting Mobile renderer light selection for the remaining spectators.
	var full_bounds:AABB=bounds[0] if not groups[0].is_empty() else bounds[1]
	if not groups[1].is_empty(): full_bounds=full_bounds.merge(bounds[1])
	batch.multimesh.custom_aabb=full_bounds
	batch.multimesh.visible_instance_count=transforms.size()
	# No buffer copy is required when zero or all groups are drawn; one
	# contiguous prefix may also use the same source allocation.
	var variants:Dictionary={0:{"buffer":source,"visible":0},3:{"buffer":source,"visible":transforms.size()}}
	for mask in [1,2]:
		var order:Array[int]=[]
		for g in 2:
			if mask&(1<<g): order.append_array(groups[g])
		var visible:=order.size()
		for g in 2:
			if not (mask&(1<<g)): order.append_array(groups[g])
		var source_order:=true
		for i in order.size():
			if order[i]!=i:
				source_order=false
				break
		variants[mask]={"buffer":source if source_order else InstanceBuffer.reorder(source,16,order),"visible":visible}
	crowd_bindings.append({"batch":batch,"bounds":bounds,"groups":groups,"mask":3,"variants":variants})

# The camera interior point establishes the sign independently of the
# renderer's plane orientation. Test the entire transformed mesh AABB,
# never an athlete center or distance LOD. Margin prevents edge flicker.
static func bounds_outside(bounds:AABB,planes:Array[Plane],interior:Vector3,margin:float)->bool:
	var center:=bounds.get_center()
	var half:=bounds.size*0.5
	for plane in planes:
		var radius:=plane.normal.abs().dot(half)
		var gap:=plane.distance_to(center)
		var inside:=plane.distance_to(interior)
		if inside< -0.0001 and gap-radius>margin: return true
		if inside>0.0001 and gap+radius< -margin: return true
	return false

func update_crowd_visibility(camera:Camera3D)->void:
	var planes:=camera.get_frustum()
	var interior:=camera.project_position(camera.get_viewport().get_visible_rect().size*0.5,maxf(camera.near*2.0,minf(5.0,camera.far*0.5)))
	crowd_culled_instances=0
	for binding in crowd_bindings:
		var batch:MultiMeshInstance3D=binding.batch
		var mask:=0
		for g in 2:
			if binding.groups[g].is_empty(): continue
			var formerly_visible:bool=(int(binding.mask)&(1<<g))!=0
			var margin:=1.0 if formerly_visible else 0.5
			if not bounds_outside(batch.global_transform*binding.bounds[g],planes,interior,margin): mask|=1<<g
		if mask!=int(binding.mask):
			var variant:Dictionary=binding.variants[mask]
			batch.multimesh.buffer=variant.buffer
			batch.multimesh.visible_instance_count=variant.visible
			binding.mask=mask
			crowd_bulk_uploads+=1
		crowd_culled_instances+=batch.multimesh.instance_count-int(binding.variants[mask].visible)

func update_camera_occlusion(camera:Camera3D)->void:
	var hidden:=CameraClearance.hidden_sides(camera.global_position,camera.global_basis.z,hidden_roof_sides)
	if hidden==hidden_roof_sides: return
	hidden_roof_sides=hidden
	apply_roof_visibility()

func _process(_dt:float)->void:
	# Also follows the actual camera in replay, capture and menu views.
	var camera:=get_viewport().get_camera_3d()
	if is_instance_valid(camera):
		update_camera_occlusion(camera)
		if crowd_render_enabled: update_crowd_visibility(camera)

func camera_roof_blocks(from:Vector3,to:Vector3,include_hidden:bool=false)->bool:
	# Real source mesh-instance bounds, not an invented camera envelope.
	for category in roof_bounds:
		if not include_hidden and hidden_roof_sides.has(category): continue
		for bounds in roof_bounds[category]:
			if bounds.intersects_segment(from,to)!=null: return true
	return false

func hash_seat(side:int,row:int,block:int,seat:int,salt:int) -> int:
	var n:int=(side+2)*17891+(row+1)*132607+(block+1)*9767+(seat+1)*28181+salt*3167
	n=(n^(n>>13))*1274126177
	return absi(n^(n>>16))

func append_person(transforms:Array[Transform3D],colors:Array[Color],position:Vector3,yaw:float,h:int,venue:Dictionary,visiting:bool) -> void:
	var height:float=0.90+float((h/100)%19)*0.012
	var width:float=0.88+float((h/1700)%15)*0.018
	var angle:=yaw+float((h/2519)%13-6)*0.023
	var basis:=Basis(Vector3.UP,angle).scaled_local(Vector3(width,height,width))
	transforms.append(Transform3D(basis,position))
	var original:=PALETTE[(h/10000)%PALETTE.size()]
	# Varied fabric intensity keeps rows from reading as a repeated wall.
	original=original.lerp(Color("#8d9295"),float((h/2900)%4)*0.045)
	if visiting: visiting_spectators+=1
	else: home_spectators+=1
	if venue.active and (h/100)%100<76:
		# Shirts keep realistic variety instead of a single monochrome wall.
		var index:=0 if (h/9700)%3!=0 else 1
		var club_color:Color=venue.visitor_colors[index] if visiting else (venue.primary if index==0 else venue.secondary)
		colors.append(club_color.lerp(original,0.16+float((h/7300)%4)*0.045))
	else:
		colors.append(original)

func add_box(transforms:Array[Transform3D],colors:Array[Color],position:Vector3,size:Vector3,color:Color) -> void:
	transforms.append(Transform3D(Basis.from_scale(size),position))
	colors.append(color)

func create_batch(batch_name:String,mesh:Mesh,transforms:Array[Transform3D],colors:Array[Color],vertex_colors:bool) -> MultiMeshInstance3D:
	var batch:=MultiMeshInstance3D.new()
	batch.name=batch_name
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	mm.instance_count=transforms.size()
	mm.buffer=InstanceBuffer.pack(transforms,colors)
	batch.multimesh=mm
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	# Palette and vertex colors were authored as display RGB. Convert
	# before lighting to avoid chalk-white spectator faces and railings.
	material.vertex_color_is_srgb=true
	material.roughness=0.94
	material.metallic=0.0
	if vertex_colors:
		# No per-person shadows. Character silhouettes stay visible from behind,
		# the usual broadcast camera and the set-piece view.
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
	batch.material_override=material
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	return batch

func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color) -> void:
	for p in [a,b,c,a,c,d]:
		st.set_color(color)
		st.add_vertex(p)

# Keep the exact 18 triangles per spectator and two shared batches.
# Explicit ellipsoid normals avoid the hard diamond lighting on the old
# head; smaller seated human proportions and vertex-color hair give
# more believable silhouettes at broadcast distance.
func spectator_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a:=Vector3(-0.155,0.0,-0.105)
	var b:=Vector3(0.155,0.0,-0.105)
	var c:=Vector3(0.155,0.0,0.12)
	var d:=Vector3(-0.155,0.0,0.12)
	var e:=Vector3(-0.197,0.37,-0.115)
	var f:=Vector3(0.197,0.37,-0.115)
	var g:=Vector3(0.213,0.405,0.13)
	var j:=Vector3(-0.213,0.405,0.13)
	# Seated torso rather than a squared pedestal: smooth radial shoulder
	# normals and darker underarm sides. Preserve existing team tint.
	for pair in [[a,b,f,e],[b,c,g,f],[c,d,j,g],[d,a,e,j],[e,f,g,j]]:
		var top_face:bool=pair[0]==e and pair[1]==f
		for vertex in [pair[0],pair[1],pair[2],pair[0],pair[2],pair[3]]:
			var v:Vector3=vertex
			var radial:=Vector3(v.x/0.215,0.20 if v.y>0.30 else 0.03,v.z/0.125).normalized()
			if top_face: radial=(radial*0.66+Vector3.UP*0.9).normalized()
			st.set_normal(radial)
			var shoulder:=smoothstep(0.0,0.4,v.y)
			st.set_color(Color(0.77,0.78,0.80).lerp(Color(0.96,0.96,0.94),shoulder))
			st.add_vertex(v)
	# Eight head triangles are still an actual closed 3D mesh. The
	# broader belt is the temple/cheek line, not a huge floating diamond.
	var top:=Vector3(0,0.665,0.005)
	var bottom:=Vector3(0,0.405,-0.005)
	var center:=Vector3(0,0.535,0)
	var belt:Array[Vector3]=[Vector3(-0.088,0.549,0.005),Vector3(0,0.548,0.091),Vector3(0.088,0.549,0.005),Vector3(0,0.536,-0.102)]
	for i in range(4):
		for v in [top,belt[i],belt[(i+1)%4]]:
			st.set_normal(((v-center)/Vector3(0.091,0.135,0.101)).normalized())
			st.set_color(Color("#40372e") if v==top else Color("#c29a7b"))
			st.add_vertex(v)
		for v in [bottom,belt[(i+1)%4],belt[i]]:
			st.set_normal(((v-center)/Vector3(0.091,0.135,0.101)).normalized())
			st.set_color(Color("#94735e") if v==bottom else Color("#c29a7b"))
			st.add_vertex(v)
	return st.commit()
