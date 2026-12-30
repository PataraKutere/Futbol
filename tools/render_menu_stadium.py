# Original stadium environment rendered offline, no external assets or fonts.
import bpy, math, random, os
from mathutils import Vector
from math import sin,cos,pi
random.seed(1446)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)

def mat(name,col,rough=.8,emission=0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*col,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*col,1);p.inputs['Roughness'].default_value=rough
 if emission:p.inputs['Emission Color'].default_value=(*col,1);p.inputs['Emission Strength'].default_value=emission
 return m
def cube(name,loc,scale,m):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=name;o.scale=scale;o.data.materials.append(m);return o
def mesh(name,v,f,mats,indices=None):
 data=bpy.data.meshes.new(name);data.from_pydata(v,[],f);data.update()
 o=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(o)
 for m in mats:data.materials.append(m)
 if indices:
  for p,i in zip(data.polygons,indices): p.material_index=i
 return o
def track(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
# turf field with planted alternating broad mower bands + micro texture
grass=mat('Turf cool dark green',(.032,.13,.039))
grass2=mat('Turf second band',(.023,.094,.029))
for gm in [grass,grass2]:
 n=gm.node_tree.nodes;links=gm.node_tree.links;p=n.get('Principled BSDF');base=p.inputs['Base Color'].default_value[:]
 tex=n.new('ShaderNodeTexNoise');tex.inputs['Scale'].default_value=85;tex.inputs['Detail'].default_value=3
 ramp=n.new('ShaderNodeValToRGB');ramp.color_ramp.elements[0].position=.1;ramp.color_ramp.elements[0].color=tuple(x*.62 for x in base[:3])+(1,);ramp.color_ramp.elements[1].color=tuple(x*1.48 for x in base[:3])+(1,)
 links.new(tex.outputs['Fac'],ramp.inputs['Fac']);links.new(ramp.outputs['Color'],p.inputs['Base Color'])
 bump=n.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.14;bump.inputs['Distance'].default_value=.035;links.new(tex.outputs['Fac'],bump.inputs['Height']);links.new(bump.outputs['Normal'],p.inputs['Normal'])
for i in range(14):cube('Mown turf', (0,-52.5+(i+.5)*7.5,-.065),(68,7.5,.10),grass if i%2==0 else grass2)
base=mat('Runoff',(.014,.032,.044));white=mat('Paint chalk',(.50,.61,.56))
cube('Stadium base',(0,0,-.20),(95,130,.30),base)
for x in [-33.7,33.7]:cube('Touchline',(x,0,.001),(.11,105,.015),white)
for y in [-52.2,0,52.2]:cube('Pitch line',(0,y,.008),(67.5,.11,.015),white)
# Centre circle and penalty-area lines
v=[];f=[]
for i in range(128):
 for r in [9.10,9.20]: v.append((r*cos(2*pi*i/128),r*sin(2*pi*i/128),.018))
for i in range(128):j=(i+1)%128;f.append((2*i,2*j,2*j+1,2*i+1))
mesh('Centre ring',v,f,[white])
for side in [-1,1]:
 cube('Penalty box end',(0,side*36,.012),(40.3,.11,.02),white)
 for x in [-20.15,20.15]:cube('Penalty box side',(x,side*44.2,.014),(.11,16.4,.02),white)
# Superellipse bowl, tapered grandstand rows. Open roof centre, rim beams.
concrete=mat('Slate terrace',(.045,.066,.09));trim=mat('Blue fascia',(.02,.061,.085),.66);roof=mat('Roof dark blue',(.045,.084,.13),.58)
metal=mat('Frame steel',(.12,.18,.22),.52);lamp=mat('White-blue floodlight',(.64,.84,1),.25,4.0)
seatm=[mat('Spectator/seat color '+str(i),c) for i,c in enumerate([(.046,.08,.12),(.075,.12,.18),(.16,.24,.32),(.22,.23,.26),(.10,.15,.19),(.15,.10,.12),(.24,.19,.14),(.07,.10,.11)])]
N=144
def ring(a,b,z):
 return [(a*math.copysign(abs(cos(2*pi*i/N))**.54,cos(2*pi*i/N)),b*math.copysign(abs(sin(2*pi*i/N))**.54,sin(2*pi*i/N)),z) for i in range(N)]
def band(name,a,b,z,a2,b2,z2,m):
 v=ring(a,b,z)+ring(a2,b2,z2);f=[(i,(i+1)%N,(i+1)%N+N,i+N) for i in range(N)];return mesh(name,v,f,[m])
# tiers. each tread + riser; fascia bars and walkway.
for tier,(a,b,h,rows) in enumerate([(38,56,1.0,13),(49,67,10.8,15)]):
 for row in range(rows):
  d=row*.72;z=h+row*.65
  band('Tier tread',a+d,b+d,z,a+d+.72,b+d+.72,z,concrete)
  band('Tier riser',a+d+.72,b+d+.72,z,a+d+.72,b+d+.72,z+.65,trim)
 band('Tier lip',a,b,h-.45,a,b,h,trim)
 band('Tier back',a+rows*.72,b+rows*.72,h+rows*.65,a+rows*.72,b+rows*.72,h+rows*.65+.55,metal)
# Seats/spectators consolidated as low poly individual three-dimensional chips, not runtime.
sv=[];sf=[];si=[]
def thing(x,y,z,w,d,h,idx):
 start=len(sv)
 for zz in [z,z+h]:
  sv.extend([(x-w/2,y-d/2,zz),(x+w/2,y-d/2,zz),(x+w/2,y+d/2,zz),(x-w/2,y+d/2,zz)])
 for face in [(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)]:
  sf.append(tuple(start+i for i in face));si.append(idx)
for a,b,h,rows in [(38,56,1.0,13),(49,67,10.8,15)]:
 for row in range(rows):
  d=row*.72;z=h+row*.65+.02
  pts=ring(a+d+.32,b+d+.32,z)
  for i in range(N):
   p=Vector(pts[i]);q=Vector(pts[(i+1)%N]);dist=(q-p).length;count=max(1,int(dist/.59))
   for j in range(count):
    if (i%12==0 and j==0) or random.random()<.07:continue
    v=p.lerp(q,(j+.5)/count)
    thing(v.x,v.y,z,.36,.35,.38,random.randrange(len(seatm)))
    if random.random()<.72:
     thing(v.x,v.y,z+.32,.23,.22,.40,random.randrange(len(seatm)))
     thing(v.x,v.y,z+.69,.17,.17,.15,random.randrange(len(seatm)))
mesh('Stadium crowd sections',sv,sf,seatm,si)
# Dark roof canopy crescent + overhanging rim. Fixed architectural edges.
band('Roof lower face',48,67,22.5,66,84,27.5,roof)
band('Roof fascia inner',48,67,22.5,48,67,23.3,metal)
band('Roof edge exterior',66,84,27.5,66,84,28.2,trim)
for i in range(36):
 ang=2*pi*i/36; x=65*math.copysign(abs(cos(ang))**.54,cos(ang));y=83*math.copysign(abs(sin(ang))**.54,sin(ang))
 cube('Upper supports',(x,y,14),(.45,.45,28),metal)
# Two visible long luminous roof strips and segmented luminaire arrays.
pnts=ring(47.8,66.8,22.1)
for i in range(N):
 p=Vector(pnts[i]);q=Vector(pnts[(i+1)%N])
 # create short luminous segment aligned with inner rim
 o=cube('Floodlight array',(p+q)*.5,((q-p).length*.76,.28,.28),lamp)
 o.rotation_euler[2]=math.atan2((q-p).y,(q-p).x)
# Real pitch illumination, broad area lights.
for x,y in [(-39,-37),(39,-37),(-39,37),(39,37),(-30,58),(30,58)]:
 l=bpy.data.lights.new('Cool bank','AREA');l.energy=13500;l.color=(.77,.86,1.0);l.shape='DISK';l.size=18
 ob=bpy.data.objects.new('Cool bank',l);bpy.context.collection.objects.link(ob);ob.location=(x,y,24);track(ob,(0,y*.30,0))
# Atmospheric blue environment, no exterior branding.
world=bpy.data.worlds.new('Deep navy sky') if not bpy.data.worlds else bpy.data.worlds[0];world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.018,.036,.075,1);world.node_tree.nodes['Background'].inputs[1].default_value=.28;bpy.context.scene.world=world
bpy.ops.object.camera_add(location=(0,-29,2.8));cam=bpy.context.object;cam.data.lens=19;cam.data.clip_end=250;track(cam,(0,31,8.5));bpy.context.scene.camera=cam
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=40;scene.cycles.use_denoising=False;scene.render.resolution_x=1280;scene.render.resolution_y=720;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.filepath=os.environ.get('MENU_STADIUM_PNG','/tmp/menu_stadium.png');scene.view_settings.view_transform='AgX';scene.view_settings.look='AgX - Medium High Contrast';scene.view_settings.exposure=-.8
scene.render.threads_mode='FIXED';scene.render.threads=4
# Optional glare compositor for realistic bank bloom.
try:
 scene.use_nodes=True;nt=scene.node_tree;nt.nodes.clear();r=nt.nodes.new('CompositorNodeRLayers');g=nt.nodes.new('CompositorNodeGlare');g.glare_type='FOG_GLOW';g.quality='MEDIUM';o=nt.nodes.new('CompositorNodeComposite');nt.links.new(r.outputs['Image'],g.inputs['Image']);nt.links.new(g.outputs['Image'],o.inputs['Image'])
except Exception:pass
scene.camera.location.z=2.0
bpy.ops.render.render(write_still=True)
