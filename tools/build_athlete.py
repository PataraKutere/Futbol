"""Build the CC0 athletic base mesh with a compact 15-bone game skeleton.
Run: blender -b --python tools/build_athlete.py -- base.obj default_weights.mhw male.target assets/athlete.glb [preview.png]
Source: makehumancommunity/makehuman@a8bc2d54ff0ac92e78ff71431b1023eda42bf482.
"""
import bpy, bmesh, sys, json, collections, math, os
from mathutils import Vector, Quaternion
from pathlib import Path
args=sys.argv[sys.argv.index("--")+1:]
source,weights_path,male_target,output=map(Path,args[:4])
detail=os.environ.get("EDO_DETAILED_RIG")=="1"
vertices=[]; groups=collections.defaultdict(list); group=""
for line in source.read_text().splitlines():
    if line.startswith("v "): vertices.append(tuple(map(float,line.split()[1:4])))
    elif line.startswith("g "): group=line.split()[1]
    elif line.startswith("f "): groups[group].append([int(v.split("/")[0])-1 for v in line.split()[1:]])
# Official adult male morph; the default MakeHuman base is gender-neutral.
for line in male_target.read_text().splitlines():
    values=line.split()
    if len(values)==4 and values[0].isdigit():
        i=int(values[0]);delta=tuple(map(float,values[1:]))
        vertices[i]=tuple(a+b for a,b in zip(vertices[i],delta))
body=groups["body"]; ids=sorted({i for face in body for i in face})
scale=1.78/(max(vertices[i][1] for i in ids)-min(vertices[i][1] for i in ids))
floor=min(vertices[i][1] for i in ids)
def world(v): return Vector((-v[0]*scale,(v[1]-floor)*scale,-v[2]*scale))
positions=[world(v) for v in vertices]
def joint(name):
    ix={i for f in groups["joint-"+name] for i in f}
    return sum((positions[i] for i in ix),Vector())/len(ix)
def blender_coords(v): return (v.x,-v.z,v.y)
bones={"torso":(Vector((0,.89,0)),None),"head":(Vector((0,1.52,0)),"torso")}
transforms={"torso":None,"head":None}
def add_segment(name,src_a,src_b,dst_a,dst_b,parent):
    rotation=(src_b-src_a).rotation_difference(dst_b-dst_a)
    transforms[name]=(src_a,dst_a,rotation)
    bones[name]=(dst_a,parent)
for side,sgn in [("L",-1),("R",1)]:
    tiny=side.lower()
    hip,knee,ankle=[joint(tiny+"-"+x) for x in ["upper-leg","knee","ankle"]]
    shoulder,elbow,hand=[joint(tiny+"-"+x) for x in ["shoulder","elbow","hand"]]
    dhip=Vector((sgn*.095,.89,0)); dknee=Vector((sgn*.095,.46,0)); dankle=Vector((sgn*.095,.055,0))
    dshoulder=Vector((sgn*.215,1.39,0)); delbow=Vector((sgn*.215,1.10,0)); dhand=Vector((sgn*.215,.845,0))
    add_segment("thigh_"+side,hip,knee,dhip,dknee,"torso")
    add_segment("shin_"+side,knee,ankle,dknee,dankle,"thigh_"+side)
    transforms["foot_"+side]=(ankle,dankle,Quaternion((1,0,0),0))
    bones["foot_"+side]=(dankle,"shin_"+side)
    add_segment("upper_"+side,shoulder,elbow,dshoulder,delbow,"torso")
    add_segment("lower_"+side,elbow,hand,delbow,dhand,"upper_"+side)
    transforms["hand_"+side]=(hand,dhand,transforms["lower_"+side][2])
    bones["hand_"+side]=(dhand,"lower_"+side)
def mapped(name):
    side=name[-1] if name.endswith((".L",".R")) else ""
    if name.startswith("upperleg"): return "thigh_"+side
    if name.startswith("lowerleg"): return "shin_"+side
    if name.startswith(("foot","toe")): return "foot_"+side
    if name.startswith("upperarm"): return "upper_"+side
    if name.startswith("lowerarm"): return "lower_"+side
    if name.startswith(("wrist","finger","metacarpal")): return "hand_"+side
    if name.startswith(("head","jaw","eye","oculi","oris","orbicularis","levator","risorius","special","neck")): return "head"
    return "torso"
# Keep the exact base transform for every vertex, even when weights are
# retained on the higher fidelity secondary skeleton. New joints are in
# the transformed rest space of their original 14-bone owner.
def at_owner(v,owner):
    tr=transforms[owner]
    return tr[1]+tr[2]@(v-tr[0]) if tr else v
def new_joint(name,src,owner,parent):
    bones[name]=(at_owner(joint(src),owner),parent)
detail_map={}
if detail:
    for side in ("L","R"):
        tiny=side.lower()
        for f in range(1,6):
            for k in range(1,4):
                name=f"finger{f}-{k}.{side}"
                parent=f"finger{f}-{k-1}.{side}" if k>1 else "hand_"+side
                new_joint(name,f"{tiny}-finger-{f}-{k}","hand_"+side,parent)
                detail_map[name]=name
        for f in range(1,5):
            name=f"metacarpal{f}.{side}"
            new_joint(name,f"{tiny}-finger-{f+1}-1","hand_"+side,"hand_"+side)
            detail_map[name]=name
        name="clavicle."+side
        new_joint(name,tiny+"-clavicle","torso","torso")
        detail_map[name]=name
        name="toe."+side
        new_joint(name,tiny+"-toe-1-1","foot_"+side,"foot_"+side)
        for f in range(1,6):
            for k in range(1,4): detail_map[f"toe{f}-{k}.{side}"]=name
    for k in range(1,4):
        name=f"spine_detail{k}"
        new_joint(name,f"spine-{k}","torso","torso")
    for k in range(1,6): detail_map[f"spine0{k}"]=f"spine_detail{min(3,(k+1)//2)}"
    new_joint("neck_detail","neck","head","head")
    for k in range(1,4): detail_map[f"neck0{k}"]="neck_detail"
    new_joint("jaw_detail","jaw","head","head")
    detail_map["jaw"]="jaw_detail"
collapsed=collections.defaultdict(lambda:collections.defaultdict(float))
original_weights=json.loads(weights_path.read_text())["weights"]
deform_weights=collections.defaultdict(lambda:collections.defaultdict(float))
for name,pairs in original_weights.items():
    part=mapped(name)
    if part not in bones: part="torso"
    for i,w in pairs:
        collapsed[i][part]+=w
        deform_weights[i][detail_map.get(name,part)]+=w
def retained(i):
    if not detail: return normalized(i)
    ws=sorted(deform_weights[i].items(),key=lambda p:p[1],reverse=True)[:4]
    total=sum(w for _,w in ws)
    return [(k,w/total) for k,w in ws] if total>1e-7 else [("torso",1.)]
def normalized(i):
    ws=sorted(collapsed[i].items(),key=lambda p:p[1],reverse=True)[:4]
    total=sum(w for _,w in ws)
    return [(k,w/total) for k,w in ws] if total>1e-7 else [("torso",1.)]
def transform(i):
    src=positions[i]; dst=Vector()
    for part,w in normalized(i):
        tr=transforms[part]
        dst+=(tr[1]+tr[2]@(src-tr[0]) if tr else src)*w
    return dst
result=[transform(i) for i in ids]
remap={i:j for j,i in enumerate(ids)}
faces=[[remap[i] for i in f] for f in body]
# Fully covered sports kit, color surfaces remain replaceable in Godot.
slots=["skin","shirt","shorts","socks","boots"]
colors=[(.58,.33,.20,1),(.06,.28,.62,1),(.025,.05,.09,1),(.06,.28,.62,1),(.035,.045,.06,1)]
def material_index(face):
    pos=sum((result[j] for j in face),Vector())/len(face)
    influence=collections.defaultdict(float)
    for j in face:
        for part,w in normalized(ids[j]): influence[part]+=w
    dom=max(influence,key=influence.get)
    if dom=="head" or pos.y>1.51: return 0
    if dom.startswith(("hand_","lower_")): return 0
    if dom.startswith("upper_"): return 1 if pos.y>1.27 else 0
    if dom.startswith("foot_") or pos.y<.11: return 4
    if dom.startswith("shin_"): return 3 if pos.y<.36 else 0
    if dom.startswith("thigh_") or pos.y<.96: return 2 if pos.y>.68 else 0
    return 1
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
mesh=bpy.data.meshes.new("AthleteSurface")
mesh.from_pydata([blender_coords(v) for v in result],[],faces);mesh.update()
obj=bpy.data.objects.new("Athlete",mesh);bpy.context.collection.objects.link(obj)
for name,color in zip(slots,colors):
    mat=bpy.data.materials.new(name);mat.diffuse_color=color
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=color;shader.inputs["Roughness"].default_value=.72
    mesh.materials.append(mat)
for poly in mesh.polygons:
    poly.material_index=material_index(list(poly.vertices));poly.use_smooth=True
# Slight outward fabric offset makes the jersey/shorts read as clothing, not painted skin.
coverage=collections.defaultdict(list)
for poly in mesh.polygons:
    for vi in poly.vertices: coverage[vi].append(poly.material_index)
for v in mesh.vertices:
    c=coverage[v.index]
    if c and all(x in [1,2,3,4] for x in c):
        v.co+=v.normal*(.008 if all(x in [1,2] for x in c) else .004)
for name in bones: obj.vertex_groups.new(name=name)
for j,i in enumerate(ids):
    for part,w in retained(i): obj.vertex_groups[part].add([j],w,"REPLACE")
bpy.context.view_layer.objects.active=obj;obj.select_set(True)
dec=obj.modifiers.new("Mobile geometry","DECIMATE");dec.ratio=.72 if detail else .30
bpy.ops.object.modifier_apply(modifier=dec.name)
# Slice the neutral mesh along clothing edges so cuffs, shorts and sock hems
# follow smooth continuous boundaries rather than jagged source face edges.
bm=bmesh.new();bm.from_mesh(obj.data)
for height in [.11,.36,.68,.96,1.27,1.51]:
    bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),
        dist=1e-6,plane_co=(0,0,height),plane_no=(0,0,1),clear_outer=False,clear_inner=False)
deform=bm.verts.layers.deform.active
names={g.index:g.name for g in obj.vertex_groups}
def surface_owner(name):
    if not detail: return name
    if name.startswith(("finger","metacarpal")): return "hand_"+name[-1]
    if name.startswith("toe."): return "foot_"+name[-1]
    if name in ("neck_detail","jaw_detail"): return "head"
    if name.startswith(("spine_detail","clavicle.")): return "torso"
    return name
for face in bm.faces:
    y=sum(v.co.z for v in face.verts)/len(face.verts)
    influence=collections.defaultdict(float)
    for v in face.verts:
        if deform:
            for idx,w in v[deform].items(): influence[surface_owner(names[idx])]+=w
    dom=max(influence,key=influence.get) if influence else "torso"
    if dom=="head" or y>1.51: i=0
    elif dom.startswith(("hand_","lower_")):i=0
    elif dom.startswith("upper_"):i=1 if y>1.27 else 0
    elif dom.startswith("foot_") or y<.11:i=4
    elif dom.startswith("shin_"):i=3 if y<.36 else 0
    elif dom.startswith("thigh_") or y<.96:i=2 if y>.68 else 0
    else:i=1
    face.material_index=i
    face.smooth=True
bm.to_mesh(obj.data);bm.free();obj.data.update()
# Ensure all four-influence weights remain assigned after collapse.
for v in obj.data.vertices:
    ws=sorted([(g.group,g.weight) for g in v.groups],key=lambda x:x[1],reverse=True)[:4]
    if not ws: ws=[(obj.vertex_groups["torso"].index,1)]
    for g in list(v.groups): obj.vertex_groups[g.group].remove([v.index])
    total=sum(w for _,w in ws)
    for g,w in ws:obj.vertex_groups[g].add([v.index],w/max(total,.0001),"REPLACE")
# Closed boot shells are independently authored geometry with foot weights,
# hiding the barefoot toe silhouette beneath a smooth cleat profile.
for side in ("L","R"):
    verts=[result[j] for j,i in enumerate(ids) if max(normalized(i),key=lambda x:x[1])[0]=="foot_"+side]
    if not verts: continue
    xmid=(min(v.x for v in verts)+max(v.x for v in verts))/2
    width=(max(v.x for v in verts)-min(v.x for v in verts))/2+.012
    front=min(v.z for v in verts)-.018
    back=max(v.z for v in verts)+.012
    bottom=min(v.y for v in verts)-.006
    rings=[(0,.50,.040),(.08,.88,.055),(.23,1.0,.070),(.40,.98,.078),(.57,.88,.092),(.78,.78,.095),(.92,.72,.075),(1,.48,.055)]
    boot_v=[]
    for t,w,h in rings:
        z=front+(back-front)*t
        for i in range(12):
            a=math.tau*i/12
            y=bottom+max(0.,h*(.50+.5*math.sin(a)))
            boot_v.append(blender_coords(Vector((xmid+width*w*math.cos(a),y,z))))
    fs=[]
    for j in range(len(rings)-1):
        for i in range(12):
            fs.append([j*12+i,j*12+(i+1)%12,(j+1)*12+(i+1)%12,(j+1)*12+i])
    fs.append(list(reversed(range(12))));fs.append(list(range((len(rings)-1)*12,len(rings)*12)))
    shoe_mesh=bpy.data.meshes.new("Cleat_"+side);shoe_mesh.from_pydata(boot_v,[],fs);shoe_mesh.update()
    shoe=bpy.data.objects.new("Cleat_"+side,shoe_mesh);bpy.context.collection.objects.link(shoe)
    shoe_mesh.materials.append(bpy.data.materials["boots"])
    for poly in shoe_mesh.polygons:poly.use_smooth=True
    vg=shoe.vertex_groups.new(name="foot_"+side);vg.add(list(range(len(boot_v))),1,"REPLACE")
    if detail:
        tv=shoe.vertex_groups.new(name="toe."+side)
        for j in range(len(boot_v)):
            t=rings[j//12][0]
            blend=max(0.,min(1.,(.37-t)/.25))
            if blend>0.:
                vg.add([j],1.-blend,"REPLACE")
                tv.add([j],blend,"REPLACE")
    bpy.ops.object.select_all(action='DESELECT');shoe.select_set(True);obj.select_set(True);bpy.context.view_layer.objects.active=obj
    bpy.ops.object.join()
arm_data=bpy.data.armatures.new("AthleteSkeleton")
arm=bpy.data.objects.new("AthleteSkeleton",arm_data);bpy.context.collection.objects.link(arm)
bpy.context.view_layer.objects.active=arm;arm.select_set(True);obj.select_set(False)
bpy.ops.object.mode_set(mode='EDIT')
for name,(head,parent) in bones.items():
    b=arm_data.edit_bones.new(name);b.head=blender_coords(head);b.tail=b.head+Vector((0,0,.12));b.roll=0
    if parent:b.parent=arm_data.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
mod=obj.modifiers.new("Skeleton deformation","ARMATURE");mod.object=arm
obj.parent=arm
bpy.ops.object.select_all(action="DESELECT");obj.select_set(True);arm.select_set(True)
bpy.context.view_layer.objects.active=arm
output.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(output.resolve()),export_format='GLB',use_selection=True,export_skins=True,export_animations=False)
print("ATHLETE_MESH",len(obj.data.vertices),"verts",sum(len(p.vertices)-2 for p in obj.data.polygons),"triangles",len(bones),"bones")
# Optional QA still in neutral pose on a plain studio ground; not a gameplay screenshot.
if len(args)>4:
    scene=bpy.context.scene;scene.render.engine="CYCLES";scene.cycles.samples=16;scene.cycles.use_denoising=False
    scene.render.resolution_x=440;scene.render.resolution_y=660;scene.render.resolution_percentage=100
    bpy.ops.object.camera_add(location=(3,5,2.0));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,.9))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=2.18;scene.camera=cam
    bpy.ops.object.light_add(type="AREA",location=(3,-4,4));bpy.context.object.data.energy=700;bpy.context.object.data.shape='DISK';bpy.context.object.data.size=4
    bpy.ops.object.light_add(type="AREA",location=(-3,-1,2.5));bpy.context.object.data.energy=400;bpy.context.object.data.size=3
    scene.world.color=(.2,.2,.2)
    if len(args)>5:
        for sample in json.loads(Path(args[5]).read_text()):
            for name,q in sample["bones"].items():
                bone=arm.pose.bones[name]
                bone.rotation_mode="QUATERNION"
                bone.rotation_quaternion=Quaternion((q[3],q[0],q[1],q[2]))
            arm.rotation_euler=(sample["root"][0],-sample["root"][2],sample["root"][1])
            arm.location.z=sample["y"]
            scene.render.filepath=str(Path(args[4]).resolve().parent/(sample["label"]+".png"))
            bpy.ops.render.render(write_still=True)
    else:
        scene.render.filepath=str(Path(args[4]).resolve());bpy.ops.render.render(write_still=True)
