extends Node3D
## A separate, skinned presentation LOD. The authoritative 14-bone rig,
## collision, contact IK and replay snapshots remain unchanged.
const SCENE=preload("res://assets/athlete_detail.glb")
const Visual=preload("res://scripts/athlete_visuals.gd")
var skeleton:Skeleton3D
var mesh_node:MeshInstance3D
var source_bones:=PackedInt32Array()
var target_bones:=PackedInt32Array()
var fingers:Array[Dictionary]=[]
var spine:=PackedInt32Array()
var clavicles:=PackedInt32Array()
var metacarpals:Array[Dictionary]=[]
var toes:=PackedInt32Array()
var jaw:=-1
var neck:=-1
var grip:=[0.0,0.0]
var last_expression:=0.0
var last_wear:=-1.0
var last_cloth_load:=-1.0
var spread:=[0.0,0.0]
var last_skin_revision:=-1
var native_pose_writes:=0
var source_pose_copies:=0
var secondary_rotation:Dictionary={}

# Native setters upload dirtied bones to rendering. Avoid sending the same
# pose again when the render loop runs faster than the 60 Hz simulation.
func write_rotation(bone:int,rotation:Quaternion)->void:
	if secondary_rotation.has(bone) and Quaternion(secondary_rotation[bone]).is_equal_approx(rotation): return
	skeleton.set_bone_pose_rotation(bone,rotation)
	secondary_rotation[bone]=rotation
	native_pose_writes+=1


func setup(actor:CharacterBody3D)->bool:
	var model:=SCENE.instantiate() as Node3D
	add_child(model)
	skeleton=model.find_children("*","Skeleton3D",true,false)[0]
	mesh_node=model.find_children("*","MeshInstance3D",true,false)[0]
	if skeleton.get_bone_count()!=61: return false
	var base:Skeleton3D=actor.athlete_skeleton
	for i in base.get_bone_count():
		var target:=skeleton.find_bone(base.get_bone_name(i))
		if target<0 or not skeleton.get_bone_global_rest(target).is_equal_approx(base.get_bone_global_rest(i)): return false
		source_bones.append(i)
		target_bones.append(target)
	var original:=mesh_node.mesh
	var face:int=clampi(int(actor.identity.get("face",Visual.ai_face(actor.jersey_number,actor.team))),0,7)
	# Three shared close NPC builds retain the low-detail body silhouette
	# but receive true facial geometry instead of a painted generic head.
	if actor.npc_visual_build>=0:
		face=3+actor.npc_visual_build
		mesh_node.mesh=Visual.face_mesh(Visual.npc_body(original,actor.npc_visual_build,true),face,true)
	else:
		mesh_node.mesh=Visual.face_mesh(original,face,true)
	for i in mesh_node.mesh.get_surface_count():
		var material_name:=mesh_node.mesh.surface_get_material(i).resource_name
		for j in actor.athlete_mesh.mesh.get_surface_count():
			if actor.athlete_mesh.mesh.surface_get_material(j).resource_name==material_name:
				var original_material:Material=actor.athlete_mesh.get_surface_override_material(j)
				if material_name=="skin" and actor.npc_visual_build>=0:
					var skin:=original_material as ShaderMaterial
					original_material=Visual.skin(skin.get_shader_parameter("skin_tint"),skin.get_shader_parameter("brow_tint"),skin.get_shader_parameter("stubble"),face,skin.get_shader_parameter("beard_style"),skin.get_shader_parameter("hair_style"))
				mesh_node.set_surface_override_material(i,original_material)
				break
	mesh_node.set_instance_shader_parameter("keeper_kit",actor.is_keeper)
	mesh_node.cast_shadow=actor.athlete_mesh.cast_shadow
	mesh_node.layers=actor.athlete_mesh.layers
	for side_index in range(2):
		var side:="L" if side_index==0 else "R"
		var palm:=Vector3.RIGHT if side=="L" else Vector3.LEFT
		for f in range(1,6):
			for k in range(1,4):
				var bone:=skeleton.find_bone("finger%d-%d.%s"%[f,k,side])
				var direction:Vector3
				if k<3: direction=skeleton.get_bone_rest(skeleton.find_bone("finger%d-%d.%s"%[f,k+1,side])).origin.normalized()
				else: direction=skeleton.get_bone_rest(bone).origin.normalized()
				var axis:=direction.cross(palm).normalized()
				if axis.length_squared()<0.5: axis=Vector3.FORWARD
				fingers.append({"digit":f,"segment":k,"splay":direction.cross(axis).normalized(),"bone":bone,"axis":axis,"side":side_index,"factor":[0.62,0.88,0.50][k-1]*(0.50 if f==1 else 1.0)})
		for f in range(1,5):
			metacarpals.append({"bone":skeleton.find_bone("metacarpal%d.%s"%[f,side]),"side":side_index,"sign":1.0 if side=="L" else -1.0})
		clavicles.append(skeleton.find_bone("clavicle."+side))
		toes.append(skeleton.find_bone("toe."+side))
	for i in range(1,4): spine.append(skeleton.find_bone("spine_detail%d"%i))
	jaw=skeleton.find_bone("jaw_detail")
	neck=skeleton.find_bone("neck_detail")
	return true

func sync(actor:CharacterBody3D,dt:float)->void:
	transform=actor.rig.transform
	var base:Skeleton3D=actor.athlete_skeleton
	if last_skin_revision!=actor.skin_uploads:
		last_skin_revision=actor.skin_uploads
		source_pose_copies+=1
		for i in source_bones.size():
			var from:=source_bones[i]
			var to:=target_bones[i]
			var pos:=base.get_bone_pose_position(from)
			var rot:=base.get_bone_pose_rotation(from)
			var scale_pose:=base.get_bone_pose_scale(from)
			if not skeleton.get_bone_pose_position(to).is_equal_approx(pos):
				skeleton.set_bone_pose_position(to,pos)
				native_pose_writes+=1
			if not skeleton.get_bone_pose_rotation(to).is_equal_approx(rot):
				skeleton.set_bone_pose_rotation(to,rot)
				native_pose_writes+=1
			if not skeleton.get_bone_pose_scale(to).is_equal_approx(scale_pose):
				skeleton.set_bone_pose_scale(to,scale_pose)
				native_pose_writes+=1
	# Secondary hand language does not alter the authoritative glove/ball
	# contact, even while an accepted save is being presented.
	var reaction:String=actor.celebration_style
	for j in range(2):
		var wanted:float=0.22+0.22*actor.locomotion.activity
		var open_hand:=0.16
		if actor.is_keeper:
			wanted=0.47 if actor.keeper_hands else 0.10
			open_hand=0.14 if actor.keeper_hands else 0.52
			if actor.save_time>0.0:
				var progress:=clampf(1.0-actor.save_time/0.38,0.0,1.0)
				if actor.save_form=="punch":
					wanted=lerpf(0.95,0.20,smoothstep(0.28,0.95,progress))
					open_hand=0.05
				elif actor.keeper_hands:
					wanted=lerpf(0.13,0.58,smoothstep(0.0,0.30,progress))
					open_hand=lerpf(0.64,0.10,smoothstep(0.0,0.42,progress))
				else:
					wanted=lerpf(0.07,0.28,smoothstep(0.30,1.0,progress))
					open_hand=lerpf(0.90,0.30,smoothstep(0.32,1.0,progress))
		elif actor.slide_phase()!=actor.SlidePhase.NONE:
			wanted=0.09
			open_hand=0.82
		elif actor.shield_weight>0.08 or actor.shoulder_reaction_time>0.0:
			wanted=0.15
			open_hand=0.48
		if reaction in ["fist_pump","victory_jump"] and j==actor.kick_leg:
			wanted=0.95
			open_hand=0.02
		elif reaction in ["arms_wide","team_response","team_embrace","disappointed"]:
			wanted=0.10
			open_hand=0.65
		var blend:=1.0-exp(-maxf(dt,0.0)*24.0)
		grip[j]=lerpf(grip[j],wanted,blend)
		spread[j]=lerpf(spread[j],open_hand,blend)
		var clavicle:=float(2*j-1)*clampf(absf(actor.arms[j].rotation.z)*0.065,0.0,0.10)
		write_rotation(clavicles[j],Quaternion.from_euler(Vector3(0,0,clavicle)))
		# Do not curl a planted, contact or keeper boot. Only the free swing
		# phase gets a slight forefoot flex in the close shot.
		var toe:=0.0
		if not actor.is_keeper and actor.anim_bridge.active==actor.AnimBridge.Action.LOCOMOTION and reaction=="" and not actor.planted[j]:
			toe=0.14*actor.locomotion.foot(j).y*actor.locomotion.activity
		write_rotation(toes[j],Quaternion(Vector3.RIGHT,toe))
	for finger in fingers:
		var curl:=Quaternion(finger.axis,float(grip[finger.side])*float(finger.factor))
		var fan:=0.0
		if finger.segment==1:
			# Adjacent digits splay progressively, with a separate thumb
			# opposition curl instead of moving the whole palm as a block.
			fan=(float(finger.digit)-3.0)*0.10*float(spread[finger.side])
		var rotation:=curl*Quaternion(finger.splay,fan)
		write_rotation(finger.bone,rotation)
	for palm in metacarpals:
		write_rotation(palm.bone,Quaternion(Vector3.FORWARD,float(grip[palm.side])*float(palm.sign)*0.08))
	# Small local skin corrections on top of the source root pose, no change
	# to the shoulder/head/hip/ankle world position used by the match.
	for i in spine.size():
		write_rotation(spine[i],Quaternion.from_euler(actor.upper_balance*0.08*float(3-i)))
	write_rotation(neck,Quaternion.from_euler(-actor.upper_balance*0.08))
	var expression:=0.0
	if reaction!="":
		var t:=clampf(actor.celebration_elapsed/actor.CELEBRATION_DURATION,0.0,1.0)
		expression=smoothstep(0.0,0.18,t)*(1.0-smoothstep(0.70,1.0,t))*(-1.0 if reaction=="disappointed" else 1.0)
	write_rotation(jaw,Quaternion(Vector3.RIGHT,0.06*absf(expression)))
	if absf(last_expression-expression)>0.002:
		mesh_node.set_instance_shader_parameter("reaction_expression",expression)
		last_expression=expression
	if absf(last_wear-actor.match_wear)>0.002:
		mesh_node.set_instance_shader_parameter("match_wear",actor.match_wear)
		last_wear=actor.match_wear
	if last_cloth_load!=actor.cloth_load:
		mesh_node.set_instance_shader_parameter("cloth_load",actor.cloth_load)
		last_cloth_load=actor.cloth_load
