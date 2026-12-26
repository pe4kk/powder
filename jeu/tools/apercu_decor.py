import bpy,sys,math
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True); a=sys.argv[-1].split(','); noms=a[1:]; out=a[0]
bpy.ops.import_scene.gltf(filepath='models/decor.glb')
O={o.name:o for o in bpy.data.objects if o.type=='MESH'}
print({n:len(o.data.polygons) for n,o in O.items()})
mt=bpy.data.materials.new('v'); mt.use_nodes=True; nt=mt.node_tree; at=nt.nodes.new('ShaderNodeVertexColor'); at.layer_name=list(O.values())[0].data.color_attributes[0].name; nt.links.new(at.outputs[0],nt.nodes['Principled BSDF'].inputs['Base Color']); nt.nodes['Principled BSDF'].inputs['Roughness'].default_value=.8
cols=4; x=0; i=0
for n,o in O.items(): o.hide_render=n not in noms
for i,n in enumerate(noms):
    o=O[n]; o.location=Vector(((i%cols)*4.2,(i//cols)*6.0,0)); o.data.materials.clear(); o.data.materials.append(mt)
bpy.ops.mesh.primitive_plane_add(size=80,location=(5,5,0)); g=bpy.context.object; g2=bpy.data.materials.new('g'); g2.use_nodes=True; g2.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.8,.84,.92,1); g.data.materials.append(g2)
s=bpy.data.lights.new('s','SUN'); s.energy=3.5; s.angle=.01; so=bpy.data.objects.new('s',s); so.rotation_euler=(math.radians(50),0,math.radians(35)); bpy.context.collection.objects.link(so)
w=bpy.data.worlds.new('w'); bpy.context.scene.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.45,.62,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.7
rows=(len(noms)-1)//cols+1; c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=17.5; co=bpy.data.objects.new('c',c); tgt=Vector((6.3,(rows-1)*3.0,1.0)); d=Vector((.35,-1,.62)).normalized(); co.location=tgt+d*40; co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(co)
sc=bpy.context.scene; sc.camera=co; sc.render.engine='CYCLES'; sc.cycles.samples=12; sc.cycles.use_denoising=False; sc.cycles.device='CPU'; sc.render.threads_mode='FIXED'; sc.render.threads=2; sc.render.resolution_x=1600; sc.render.resolution_y=int(1600*(rows*3.6+2.2)/17.5); sc.render.filepath=out; sc.view_settings.view_transform='Standard'; sc.render.image_settings.file_format='JPEG'; bpy.ops.render.render(write_still=True)
