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
	mesh_node.mesh=Visual.npc_body(original,Visual.npc_build(actor.jersey_number,actor.team),true) if actor.identity.is_empty() else Visual.face_mesh(original,face,true)
	for i in mesh_node.mesh.get_surface_count():
		var material_name:=mesh_node.mesh.surface_get_material(i).resource_name
		for j in actor.athlete_mesh.mesh.get_surface_count():
			if actor.athlete_mesh.mesh.surface_get_material(j).resource_name==material_name:
				mesh_node.set_surface_override_material(i,actor.athlete_mesh.get_surface_override_material(j))
				break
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
				fingers.append({"bone":bone,"axis":axis,"side":side_index,"factor":[0.62,0.88,0.50][k-1]*(0.50 if f==1 else 1.0)})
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
	for i in source_bones.size():
		var from:=source_bones[i]
		var to:=target_bones[i]
		skeleton.set_bone_pose_position(to,base.get_bone_pose_position(from))
		skeleton.set_bone_pose_rotation(to,base.get_bone_pose_rotation(from))
		skeleton.set_bone_pose_scale(to,base.get_bone_pose_scale(from))
	# Anatomical finger chains curl individually toward the palm. A keeper
	# opens the hands before reaching the ball; a punch/fist closes them.
	var reaction:String=actor.celebration_style
	for j in range(2):
		var wanted:float=0.22+0.22*actor.locomotion.activity
		if actor.is_keeper:
			wanted=0.30 if actor.keeper_hands else 0.10
			if actor.save_form=="punch" and actor.save_time>0.0: wanted=0.90
		if reaction in ["fist_pump","victory_jump"] and j==actor.kick_leg: wanted=0.95
		elif reaction in ["arms_wide","team_response","team_embrace","disappointed"]: wanted=0.10
		grip[j]=lerpf(grip[j],wanted,1.0-exp(-maxf(dt,0.0)*24.0))
		var clavicle:=float(2*j-1)*clampf(absf(actor.arms[j].rotation.z)*0.065,0.0,0.10)
		skeleton.set_bone_pose_rotation(clavicles[j],Quaternion.from_euler(Vector3(0,0,clavicle)))
		# Do not curl a planted, contact or keeper boot. Only the free swing
		# phase gets a slight forefoot flex in the close shot.
		var toe:=0.0
		if not actor.is_keeper and actor.anim_bridge.active==actor.AnimBridge.Action.LOCOMOTION and reaction=="" and not actor.planted[j]:
			toe=0.14*actor.locomotion.foot(j).y*actor.locomotion.activity
		skeleton.set_bone_pose_rotation(toes[j],Quaternion(Vector3.RIGHT,toe))
	for finger in fingers:
		skeleton.set_bone_pose_rotation(finger.bone,Quaternion(finger.axis,float(grip[finger.side])*float(finger.factor)))
	for palm in metacarpals:
		skeleton.set_bone_pose_rotation(palm.bone,Quaternion(Vector3.FORWARD,float(grip[palm.side])*float(palm.sign)*0.08))
	# Small local skin corrections on top of the source root pose, no change
	# to the shoulder/head/hip/ankle world position used by the match.
	for i in spine.size():
		skeleton.set_bone_pose_rotation(spine[i],Quaternion.from_euler(actor.upper_balance*0.08*float(3-i)))
	skeleton.set_bone_pose_rotation(neck,Quaternion.from_euler(-actor.upper_balance*0.08))
	var expression:=0.0
	if reaction!="":
		var t:=clampf(actor.celebration_elapsed/actor.CELEBRATION_DURATION,0.0,1.0)
		expression=smoothstep(0.0,0.18,t)*(1.0-smoothstep(0.70,1.0,t))*(-1.0 if reaction=="disappointed" else 1.0)
	skeleton.set_bone_pose_rotation(jaw,Quaternion(Vector3.RIGHT,0.06*absf(expression)))
	if absf(last_expression-expression)>0.002:
		mesh_node.set_instance_shader_parameter("reaction_expression",expression)
		last_expression=expression
	mesh_node.set_instance_shader_parameter("match_wear",actor.match_wear)
