"""Rendu pré-calculé (Blender Cycles, module bpy) d'un maillage de mesh.py. Usage : python render.py monogramme sortie.png [largeur] [lacet] [tangage]"""
import sys,math,numpy as np,bpy
sys.path.insert(0,__file__.rsplit('/',1)[0] if '/' in __file__ else '.')
import mesh
name,out=sys.argv[1],sys.argv[2];W=int(sys.argv[3]) if len(sys.argv)>3 else 900;yaw=float(sys.argv[4]) if len(sys.argv)>4 else -16;pitch=float(sys.argv[5]) if len(sys.argv)>5 else 9
g,tex=mesh.MODELS[name];m=g();V=m.V;tex().save('/tmp/_mu3d.png')
bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene
me=bpy.data.meshes.new('m');me.from_pydata([tuple(v) for v in V],[],[tuple(map(int,f)) for f in m.F]);uv=me.uv_layers.new()
for l in me.loops: uv.data[l.index].uv=(m.T[l.vertex_index][0],1-m.T[l.vertex_index][1])
for p in me.polygons: p.use_smooth=True
M=bpy.data.materials.new('m');M.use_nodes=True;t=M.node_tree;b=t.nodes['Principled BSDF'];b.inputs['Roughness'].default_value=.86;b.inputs['Sheen Weight'].default_value=.15
I=t.nodes.new('ShaderNodeTexImage');I.image=bpy.data.images.load('/tmp/_mu3d.png');q=t.nodes.new('ShaderNodeBump');q.inputs['Strength'].default_value=.25;q.inputs['Distance'].default_value=.004
t.links.new(I.outputs[0],b.inputs['Base Color']);t.links.new(I.outputs[0],q.inputs['Height']);t.links.new(q.outputs[0],b.inputs['Normal']);me.materials.append(M)
o=bpy.data.objects.new('o',me);S.collection.objects.link(o);from mathutils import Matrix;o.matrix_world=Matrix.Rotation(math.radians(90+pitch),4,'X')@Matrix.Rotation(math.radians(yaw),4,'Y') # même ordre que mesh3d.dart
cam=bpy.data.cameras.new('c');cam.type='PERSP';cam.lens=85;C=bpy.data.objects.new('c',cam);S.collection.objects.link(C);C.location=(0,-4.9,0);C.rotation_euler=(math.radians(90),0,0);S.camera=C
def area(loc,size,e):
    L=bpy.data.lights.new('l','AREA');L.energy=e;L.size=size;O=bpy.data.objects.new('l',L);S.collection.objects.link(O);O.location=loc
    from mathutils import Vector;O.rotation_euler=(-Vector(loc)).to_track_quat('-Z','Y').to_euler()
area((-2.4,-3,3.4),1.6,190);area((3.5,-2.5,.6),3,45)
Wd=bpy.data.worlds.new('w');S.world=Wd;Wd.use_nodes=True;Wd.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1);Wd.node_tree.nodes['Background'].inputs[1].default_value=.55
R=S.render;R.engine='CYCLES';S.cycles.samples=96;S.cycles.use_denoising=True;R.film_transparent=True;R.resolution_x=W;R.resolution_y=int(W*(.84 if name=='monogramme' else .7));R.filepath=out;S.view_settings.view_transform='Standard'
bpy.ops.render.render(write_still=True)
# Le monogramme publié (monogramme_rendu.webp) reçoit ensuite un gamma 1,35 : le reflet de Cycles éclaircissait la
# bande anthracite, et la couleur sautait au premier geste, au passage de l'image fixe à la vraie 3D.
