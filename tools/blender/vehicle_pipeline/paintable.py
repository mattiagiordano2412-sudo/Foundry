"""Blender geometry, authored UVs and signed edge data for paintable assets."""

from pathlib import Path
from math import cos, sin, pi

import bmesh
import bpy
from mathutils import Vector

# Width, height and thickness in metres. These are additions to existing meshes.
IDS = ('work_pickup','short_4x4','station_wagon','family_suv','work_van','nineties_hatch',
       'city_compact','used_sedan','lowrider','muscle','sport_coupe','taxi','delivery_van','minivan','scrambler')
PANELS = {name:(.58,.22,.022) for name in IDS}
TEXTURES = Path(__file__).resolve().parents[3] / "tools/blender/sources/vehicles/paint"



def rounded(width, height, radius):
    points = []
    for x, z, angle in ((1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)):
        cx, cz = x*(width*.5-radius), z*(height*.5-radius)
        for step in range(4):
            a = (angle+step*30)*pi/180
            points.append((cx+cos(a)*radius,cz+sin(a)*radius))
    return points


def front_rect(width, height):
    usable_width = .864
    visible_height = usable_width*height/width
    return (.068, .67-visible_height*.5, .932, .67+visible_height*.5)


def panel(name, material, collection):
    width, height, depth = PANELS[name]
    shape = rounded(width, height, height*.14)
    count = len(shape)
    profile = ((1,0), (1,.44), (.968,.79), (.944,1.0), (.902,1.0), (.865,.57))
    verts = [(x*scale,-depth*level,z*scale) for scale,level in profile for x,z in shape]
    faces = [tuple(reversed(range(count)))]
    for tier in range(len(profile)-1):
        for i in range(count):
            j = (i+1)%count
            a = tier*count
            faces.append((a+i,a+j,a+count+j,a+count+i))
    faces.append(tuple((len(profile)-1)*count+i for i in range(count)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    ob = bpy.data.objects.new(name, mesh)
    collection.objects.link(ob)
    mesh.materials.append(material)
    layer = mesh.uv_layers.new(name="UVMap")
    perimeter = [0.0]
    for i, p in enumerate(shape):
        perimeter.append(perimeter[-1]+(Vector(shape[(i+1)%count])-Vector(p)).length)
    left,bottom,right,top = front_rect(width,height)
    for poly in mesh.polygons:
        if poly.index == 0:
            for i in poly.loop_indices:
                x,y,z = mesh.vertices[mesh.loops[i].vertex_index].co
                layer.data[i].uv = (.50-x/width*.38,.126+z/height*.15)
            continue
        side = poly.index-1
        if side < count:
            u0 = .068+.864*perimeter[side]/perimeter[-1]
            u1 = .068+.864*perimeter[side+1]/perimeter[-1]
            for i, uv in zip(poly.loop_indices,((u0,.231),(u1,.231),(u1,.273),(u0,.273))):
                layer.data[i].uv = uv
            continue
        for i in poly.loop_indices:
            x,y,z = mesh.vertices[mesh.loops[i].vertex_index].co
            layer.data[i].uv = ((left+right)*.5+x/width*(right-left),(top+bottom)*.5+z/height*(top-bottom))
    return ob


def material_for(name):
    key = "Painted · " + name
    if key in bpy.data.materials:
        return bpy.data.materials[key]
    path = TEXTURES / (name+".png")
    material = bpy.data.materials.new(key)
    if path.is_file():
        material.use_nodes = True
        texture = material.node_tree.nodes.new('ShaderNodeTexImage')
        texture.image = bpy.data.images.load(str(path), check_existing=True)
        texture.image.pack()
        bsdf = material.node_tree.nodes.get('Principled BSDF')
        bsdf.inputs['Roughness'].default_value = .83
        material.node_tree.links.new(texture.outputs['Color'], bsdf.inputs['Base Color'])
    return material


def place(name, position, angle, collection):
    # Builders may be run before approval. An unpainted insert never ships.
    if not (TEXTURES / (name+".png")).is_file():
        return None
    ob = panel(name,material_for(name),collection)
    ob.location = position
    ob.rotation_euler.z = angle
    return ob


def guide_data(mesh):
    """Use a baked mesh's active UVs. Convex edges are positive in Blender's convention."""
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.normal_update()
    layer = bm.loops.layers.uv.active
    if layer is None:
        bm.free()
        raise ValueError(f"{mesh.name} has no UV map")
    polygons, lines = [], []
    for face in bm.faces:
        polygons.append([list(loop[layer].uv) for loop in face.loops])
    for edge in bm.edges:
        if not edge.is_manifold:
            continue
        angle = edge.calc_face_angle_signed()
        if abs(angle) < .045:
            continue
        for loop in edge.link_loops:
            lines.append([list(loop[layer].uv), list(loop.link_loop_next[layer].uv), "convex" if angle>0 else "concave"])
    bm.free()
    return {"faces":polygons,"edges":lines}
