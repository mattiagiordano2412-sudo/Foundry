"""Reproducibly pack only selected CC0 source models, with local origins."""
import sys
import bpy
import re
import json
import struct
from mathutils import Vector
from pathlib import Path
src,out=(Path(p).resolve() for p in sys.argv[sys.argv.index('--')+1:][:2])
out.mkdir(parents=True,exist_ok=True)
city_root=next(src.glob('kaycity/*/addons/*/Assets/gltf'))
city_set={
    **{'block_'+k.lower():'building_'+k+'_withoutBase' for k in 'ABCDEFGH'},
    'street_seat':'bench','retail_crate':'box_A','parcel':'box_B','road_hydrant':'firehydrant',
    'workshop_skip':'dumpster','sorting_bin':'trash_A','recycle_bin':'trash_B','tall_tank':'watertower',
    'road_signal_a':'trafficlight_A','road_signal_b':'trafficlight_B','lane_lantern':'streetlight','garden_bush':'bush',
}
nature_set={
    'pine_01':'PineTree_1','pine_03':'PineTree_3','pine_05':'PineTree_5',
    'birch_01':'BirchTree_1','birch_04':'BirchTree_4','maple_04':'MapleTree_4','maple_05':'MapleTree_5',
    'palmetto_01':'PalmTree_1','palmetto_02':'PalmTree_2','palmetto_04':'PalmTree_4',
    'dead_log':'DeadTree_9','ledge_rock':'Rock_1','rounded_rock':'Rock_2','split_rock':'Rock_3',
    'flat_rock':'Rock_4','rough_boulder':'Rock_5',
    'evergreen_hedge':'Bush','hedge_broad':'Bush_Large','flowering_hedge':'Bush_Large_Flowers',
    'flowering_low':'Bush_Small_Flowers','flowers_wild':'Flower_1_Clump','flowers_gold':'Flower_2_Clump',
    'flowers_pink':'Flower_5_Clump','ground_body':'Grass_Large_Extruded','ground_bright':'Grass_Large','shore_leaf':'Plant_1','shore_bloom':'Plant_Flowers',
}
def new_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def reset_mesh(obj, orig, key):
    bpy.context.scene.collection.objects.link(obj)
    obj.data=orig.data.copy()
    obj.data.transform(orig.matrix_world)
    low=Vector((min(v.co[i] for v in obj.data.vertices) for i in range(3)))
    high=Vector((max(v.co[i] for v in obj.data.vertices) for i in range(3)))
    center=Vector(((low.x+high.x)*.5,(low.y+high.y)*.5,low.z))
    for v in obj.data.vertices: v.co-=center
    obj.name=key
    obj.data.name=key
def replace_nature(m):
    if not m or not m.node_tree: return
    name=m.name
    textures=src/'nature-textures'
    if name.startswith('Rock'): texture='Rocks.jpg'
    elif name.startswith('BirchTree_Bark'): texture='BirchTree_Bark.jpg'
    elif name.endswith('_Trunk'): texture=name+'.jpg'
    elif name.endswith('_Bark'): texture=name+'.jpg'
    else: texture=name.split('.')[0]+'.png'
    material_tree=m.node_tree
    material_tree.nodes.clear()
    sh=material_tree.nodes.new('ShaderNodeBsdfPrincipled')
    sh.inputs['Roughness'].default_value=.91
    sh.inputs['Metallic'].default_value=0.0
    sh.inputs['Base Color'].default_value=(.24,.39,.18,1) if ('Leaves' in texture or 'Grass' in texture) else (.28,.22,.15,1)
    output=material_tree.nodes.new('ShaderNodeOutputMaterial')
    material_tree.links.new(sh.outputs['BSDF'],output.inputs['Surface'])
    target=textures/texture
    if not target.is_file(): return
    q=material_tree.nodes.new('ShaderNodeTexImage')
    q.image=bpy.data.images.load(str(target),check_existing=True)
    material_tree.links.new(q.outputs['Color'],sh.inputs['Base Color'])
    if texture.endswith('.png'):
        material_tree.links.new(q.outputs['Alpha'],sh.inputs['Alpha'])
        try: m.surface_render_method='DITHERED'
        except AttributeError: m.blend_method='CLIP'
        m.alpha_threshold=.51
    m.use_backface_culling=False
def export(path,objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),use_selection=True,export_format='GLB',export_apply=True,export_image_format='AUTO',export_animations=False,export_yup=True)
    print(path, len(objs))
new_scene()
city=[]
for key, asset in city_set.items():
    initial=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(city_root/(asset+'.gltf')))
    added=set(bpy.data.objects)-initial
    geo=[o for o in added if o.type=='MESH']
    assert len(geo)==1,(key,len(geo))
    old=geo[0]
    new=bpy.data.objects.new(key,old.data)
    reset_mesh(new,old,key+'__asset')
    city.append(new)
    for o in added: bpy.data.objects.remove(o,do_unlink=True)
images=[i for i in bpy.data.images if i.name.startswith('citybits_texture')]
for tex in images[1:]:
    tex.user_remap(images[0])
export(out/'city_district_atlas.glb',city)
bpy.ops.wm.open_mainfile(filepath=str(src/'stylized.blend'))
old_objects=list(bpy.data.objects)
nature=[]
materials=set()
for key,asset in nature_set.items():
    old=bpy.data.objects.get(asset)
    assert old is not None,asset
    new=bpy.data.objects.new(key,old.data)
    reset_mesh(new,old,key+'__asset')
    nature.append(new)
    materials.update(m for m in new.data.materials if m)
for o in old_objects:
    bpy.data.objects.remove(o,do_unlink=True)
for m in materials: replace_nature(m)
export(out/'nature_district_atlas.glb',nature)
# The foliage uses cutout masks, not many layered transparent passes.
nature_glb=out/'nature_district_atlas.glb'
data=nature_glb.read_bytes()
length,kind=struct.unpack_from('<II',data,12)
manifest=json.loads(data[20:20+length])
for material in manifest.get('materials',[]):
    if material.get('alphaMode')=='BLEND':
        material.update(alphaMode='MASK',alphaCutoff=.49)
json_chunk=json.dumps(manifest,separators=(',',':')).encode()
json_chunk+=b' '*(-len(json_chunk)%4)
tail=data[20+length:]
nature_glb.write_bytes(struct.pack('<4sII',b'glTF',2,20+len(json_chunk)+len(tail))+
                       struct.pack('<II',len(json_chunk),kind)+json_chunk+tail)
