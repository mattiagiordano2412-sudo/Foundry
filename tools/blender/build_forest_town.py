"""Build the editable forest town kit and export Godot-ready GLBs.
Run from the Godot project root with Blender 4.3:
  blender -b --python tools/blender/build_forest_town.py
"""
from math import atan2, cos, pi, sin
from pathlib import Path
from random import Random
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets/environment/forest_town"
OUT = ROOT / "tools/blender/sources/forest_town.blend"
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
bpy.context.scene.unit_settings.system = "METRIC"
bpy.context.preferences.filepaths.save_version = 0


def material(name, color, roughness=.83):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    return mat


PALETTE = {
    "Cedar": (.43, .215, .105), "Cedar light": (.59, .34, .18),
    "Walnut": (.23, .125, .072), "Cream": (.84, .75, .53),
    "Ink": (.046, .078, .079), "Glass": (.085, .235, .245),
    "Glass reflection": (.18, .38, .39), "Pale metal": (.58, .62, .60),
    "Honey": (.93, .49, .15), "Teal": (.043, .33, .30),
    "Brick": (.45, .13, .080), "Slate": (.11, .16, .168),
    "Shingle": (.48,.23,.16), "Pine upper": (.12, .29, .164), "Pine lower": (.068, .192, .114),
    "Fir upper": (.112, .24, .203), "Fir lower": (.057, .157, .14),
    "Bark": (.181, .116, .072), "Stone": (.24, .29, .25),
    "Leaf": (.29, .36, .141), "Land": (.18, .25, .127),
}
MATS = {name: material(name, color) for name, color in PALETTE.items()}
TEXTURED = {"Cedar":"cedar", "Cedar light":"cedar", "Shingle":"shingle"}
for name, tile in TEXTURED.items():
    mat = MATS[name]
    image = bpy.data.images.load(str(ASSETS.parent / "map_materials" / (tile+".png")), check_existing=True)
    image.pack()
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    mat.node_tree.links.new(node.outputs["Color"],mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
CURRENT = None
PARTS = []


def part(obj, name, mat):
    obj.name = name
    for collection in tuple(obj.users_collection):
        collection.objects.unlink(obj)
    CURRENT.objects.link(obj)
    obj.data.materials.append(MATS[mat])
    PARTS.append(obj)
    return obj


def box(name, p, size, mat, radius=.055, rotate=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=p)
    obj = bpy.context.object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.y = rotate
    part(obj, name, mat)
    if mat in TEXTURED:
        uv = obj.data.uv_layers.active
        metres = 2.85 if mat=="Shingle" else 3.2
        for poly in obj.data.polygons:
            for index in poly.loop_indices:
                x,y,z = obj.data.vertices[obj.data.loops[index].vertex_index].co + Vector(p)
                if abs(poly.normal.z)>.65:
                    uv.data[index].uv = (x/metres,y/metres)
                elif abs(poly.normal.x)>.65:
                    uv.data[index].uv = (y/metres,z/metres)
                else:
                    uv.data[index].uv = (x/metres,z/metres)
    if radius > 0:
        edge = obj.modifiers.new("Rounded molding", "BEVEL")
        edge.width, edge.segments = radius, 2
        edge.affect = "EDGES"
        edge.harden_normals = True
        obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return obj


def sphere(name, p, scale, mat, subdivisions=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1, location=p)
    obj = bpy.context.object
    obj.scale = scale
    part(obj, name, mat)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def cylinder(name, start, end, lower, upper, mat, sides=12):
    a, b = Vector(start), Vector(end)
    d = b - a
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=lower, radius2=upper,
                                  depth=d.length, location=(a+b)*.5)
    obj = bpy.context.object
    obj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    part(obj, name, mat)
    for polygon in obj.data.polygons:
        polygon.use_smooth = len(polygon.vertices) == 4
    return obj


def mesh(name, verts, faces, mat, smooth=False, radius=0):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    CURRENT.objects.link(obj)
    obj.data.materials.append(MATS[mat])
    PARTS.append(obj)
    uv = data.uv_layers.new(name="UVMap")
    for face in data.polygons:
        face.use_smooth = smooth
        for loop_index in face.loop_indices:
            x,y,z = data.vertices[data.loops[loop_index].vertex_index].co
            uv.data[loop_index].uv = (x*.2, (y+z)*.2)
    if radius:
        edge = obj.modifiers.new("Soft corner", "BEVEL")
        edge.width, edge.segments = radius, 2
        obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return obj


def window(x, y, z, width, height):
    box("Window frame", (x,y,z), (width+.16,.14,height+.15), "Cream")
    box("Inset tinted glass", (x,y-.08,z), (width,.052,height), "Glass")
    box("Sky reflection", (x+.13*width,y-.112,z+.23*height),
        (.57*width,.02,.27*height), "Glass reflection", .018)
    box("Mullion", (x,y-.125,z), (.055,.055,height), "Ink", .012)
    box("Sill", (x,y-.12,z-height*.52), (width+.23,.27,.11), "Walnut")


def door(x, y, accent):
    box("Door lining", (x,y,1.108), (1.20,.12,2.14), "Cream")
    box("Door leaf", (x,y-.075,1.10), (1.00,.068,2.00), accent)
    box("Door glazing", (x,y-.12,1.48), (.69,.032,.79), "Glass")
    box("Handle", (x+.33,y-.16,1.0), (.19,.07,.07), "Pale metal", .024)


def gable(width, depth, eaves, ridge, mat):
    xs = [-width/2, 0, width/2]
    ys = [-depth/2, depth/2]
    verts = [(x,y,h) for y in ys for x,h in zip(xs,(eaves,ridge,eaves))]
    mesh("Gable cladding", verts, [(0,2,1),(3,4,5),(0,3,5,2),
         (0,1,4,3),(1,2,5,4)], mat, radius=.035)


def roof_panels(width, depth, eaves, ridge, mat):
    angle = atan2(ridge-eaves,width*.5)
    length = (width*.5)/(cos(angle))
    for side in (-1,1):
        for i in range(7):
            p = (side*width*.25, (i-3)*depth/7, (ridge+eaves)*.5)
            box("Standing seam roof panel", p, (length+.10,depth/7+.025,.15), mat, .036, side*angle)
        for y in (-depth*.5, depth*.5):
            box("Fascia", (side*width*.25,y,(ridge+eaves)*.5-.02),
                (length+.15,.14,.21), "Walnut", .04, side*angle)
    box("Ridge cap", (0,0,ridge+.05), (.25,depth+.05,.14), mat, .052)


def cabin(style):
    siding, roofing, accent = [
        ("Cedar", "Teal", "Teal"), ("Brick", "Slate", "Walnut"),
        ("Cedar light", "Shingle", "Honey"),
    ][style]
    width, depth = (6.2,5.25) if style!=1 else (5.45,5.0)
    front = -depth*.5
    eaves, ridge = (2.76,4.22) if style!=1 else (2.67,3.54)
    box("Stone foundation", (0,0,.19), (width+.12,depth+.1,.39), "Stone")
    for row in range(7):
        z=.53+row*.34
        box("Full-length siding %02d" % row, (0,0,z), (width,depth,.355), siding,.06)
    gable(width, depth, eaves-.04, ridge-.15, siding)
    roof_panels(width+.64,depth+.74,eaves+.02,ridge,roofing)
    for x in (-width*.5+.14,width*.5-.14):
        box("Corner timber", (x,front-.068,1.59), (.17,.17,2.32), "Walnut")
    door(-.72 if style!=1 else .63,front-.08,accent)
    window(-width*.31,front-.07,1.58,1.04,.98)
    if style!=1:
        window(width*.27,front-.07,1.63,1.28,1.08)
    box("Porch deck", (0,front-.63,.17), (width+.08,1.28,.32), "Walnut")
    for i in range(2):
        box("Porch step", (-.66,front-1.42-.27*i,.12-.045*i),
            (2.17,.37,.22-.09*i), "Cedar light")
    if style!=1:
        for x in (-width*.44,width*.44):
            box("Porch post",(x,front-1.08,1.43),(.19,.19,2.50),"Cedar light")
        box("Porch shelter", (0,front-.66,2.66),(width+.21,1.48,.18),roofing,.05)
    if style!=2:
        box("Chimney",(width*.28,.69,3.61),(.58,.65,1.73),"Stone")
        box("Chimney cap",(width*.28,.69,4.52),(.71,.74,.19),"Slate")


def market():
    box("Market foundation", (0,0,.14), (9.1,5.75,.28), "Stone")
    box("Bay volume", (0,0,1.64), (8.85,5.46,3.04), "Teal", .14)
    box("Floor belt", (0,-2.77,.57), (8.88,.18,.42), "Cedar light")
    box("Pitched roof base", (0,0,3.15), (9.18,5.75,.34), "Ink", .1)
    gable(8.9,5.44,3.20,4.01,"Teal")
    roof_panels(9.46,5.98,3.26,4.14,"Slate")
    box("Striped sign backing", (0,-2.80,2.78), (7.94,.27,.59), "Cream")
    for x in (-2.77,-1.23,1.35,2.9):
        window(x,-2.79,1.49,1.18,1.24)
    door(.04,-2.78,"Honey")
    box("Front stoop", (0,-2.99,.10), (8.96,.79,.19), "Stone")
    for x in (-3.82,3.82):
        box("Timber column", (x,-3.14,1.31), (.19,.20,2.39), "Cedar light")
    box("Door awning", (0,-3.13,2.39), (8.02,.92,.16), "Honey")
    box("Service shutter", (1.93,2.77,1.37), (1.84,.12,2.37), "Slate")
    for j in range(6):
        box("Shutter rib", (1.93,2.85,.56+j*.29), (1.73,.076,.055), "Pale metal", .018)


def canopy():
    for x in (-3.75,3.75):
        for y in (-1.88,1.88):
            box("Bollard footing", (x,y,.17), (.49,.49,.33), "Stone", .073)
            box("Canopy post", (x,y,1.91), (.28,.28,3.64), "Cream")
    box("Canopy fascia", (0,0,3.72), (9.23,5.55,.53), "Teal", .18)
    box("Amber trim", (0,0,3.82), (9.28,5.60,.125), "Honey", .058)
    box("Roof cap", (0,0,4.02), (9.31,5.63,.18), "Slate", .085)
    for x in (-2.9,0,2.9):
        box("Recessed lamp", (x,0,3.46), (1.28,.39,.07), "Cream")


def pump():
    box("Island", (0,0,.08), (1.05,2.18,.16), "Stone", .08)
    box("Pump enamel", (0,0,.80), (.68,.55,1.43), "Honey", .105)
    box("Pump head", (0,0,1.30), (.77,.59,.63), "Teal", .092)
    for side in (-1,1):
        box("Display", (0,side*.305,1.365), (.49,.028,.30), "Ink", .035)
        box("Readout", (-.04,side*.324,1.407), (.28,.016,.075), "Glass reflection", .018)
    route = [(.35,.03,1.27),(.53,.04,.99),(.57,.05,.57),(.49,.08,.42),(.38,.09,.63),(.36,.1,1.03)]
    for a,b in zip(route,route[1:]):
        cylinder("Fuel hose", a,b,.033,.033,"Ink",8)


def pickup():
    box("Chassis", (0,0,.49), (1.71,3.60,.35), "Ink", .14)
    box("Lower fenders", (0,0,.72), (1.68,3.55,.63), "Brick", .16)
    box("Cab", (0,-.37,1.18), (1.57,1.35,.76), "Brick", .15)
    for y in (-1.025,.30):
        box("Tempered glass", (0,y,1.27), (1.32,.08,.47), "Glass", .1)
    for x in (-.79,.79):
        box("Door glass", (x,-.39,1.25), (.08,.95,.44), "Glass", .11)
        box("Bed side", (x,1.01,1.04), (.14,1.47,.38), "Brick", .075)
        for y in (-1.07,1.06):
            s = 1 if x>0 else -1
            cylinder("Tire",(x-s*.10,y,.372),(x+s*.21,y,.372),.36,.36,"Ink",18)
            cylinder("Wheel hub",(x+s*.208,y,.372),(x+s*.23,y,.372),.18,.18,"Pale metal",14)
        box("Headlamp", (x*.77,-1.795,.82), (.33,.096,.19), "Cream")
        box("Tail light", (x*.84,1.793,.85), (.18,.095,.18), "Honey")
    box("Rear gate", (0,1.72,1.03), (1.58,.14,.35), "Brick", .06)
    box("Front bumper", (0,-1.80,.49), (1.61,.14,.19), "Pale metal")
    box("Grille", (0,-1.797,.78), (.84,.12,.19), "Ink")


def pine(style):
    rand = Random(31+style)
    h = (6.25, 7.30, 5.2)[style]
    w = (1.45, 1.65, 1.36)[style]
    cylinder("Tapered trunk", (0,0,0), (.10,-.04,h*.94), .24,.074,"Bark",10)
    for tier in range(4):
        base=(.29+tier*.145)*h
        size=w*(1-tier*.182)
        rings = [(-.15,.42),(-.06,.88),(.04,1.00),(.32,.68),(.68,.35),(1.0,.045)]
        sides=12
        offsets=[rand.uniform(.88,1.11) for _ in range(sides)]
        verts=[]
        for k,(fraction,radial) in enumerate(rings):
            for i in range(sides):
                angle=2*pi*i/sides+.22*tier
                radius=size*radial*offsets[i]*(1+.045*cos(3*angle))
                z=base+fraction*h*.29+(.09*sin(3*angle) if k<4 else 0)
                verts.append((.065*tier+radius*cos(angle),radius*sin(angle),z))
        faces=[tuple(reversed(range(sides)))]
        for row in range(len(rings)-1):
            for i in range(sides):
                j=(i+1)%sides
                faces.append((row*sides+i,row*sides+j,(row+1)*sides+j,(row+1)*sides+i))
        faces.append(tuple(range((len(rings)-1)*sides,len(rings)*sides)))
        color = ("Fir" if style==1 else "Pine")+(" upper" if tier%2 else " lower")
        mesh("Sculpted whorl %s"%tier, verts,faces,color,True)


def rock():
    sphere("Large granite shoulder",(.1,0,.50),(1.13,.77,.71),"Stone")
    sphere("Split rock",(-.73,.17,.22),(.64,.42,.49),"Stone")


def undergrowth():
    for idx, (x,y,z,w) in enumerate([(-.32,0,.30,.48),(.26,.17,.35,.54),(.16,-.33,.24,.39)]):
        sphere("Shrub cluster %d"%idx,(x,y,z),(w,w*.8,w*.75),"Leaf" if idx==0 else "Pine upper")


def bench():
    for x in (-.64,.64):
        box("Iron leg",(x,0,.27),(.11,.42,.49),"Ink")
        box("Back support",(x,.235,.62),(.11,.11,.73),"Ink")
    for y in (-.16,.0,.16):
        box("Seat slat",(0,y,.52),(1.72,.14,.09),"Cedar light")
    for z in (.73,.90):
        box("Back slat",(0,.25,z),(1.72,.095,.14),"Cedar light")


def logpile():
    for j in range(3):
        for i in range(5-j):
            x=(i-(4-j)*.5)*.24
            z=.146+j*.21
            cylinder("Split stove wood",(x,-.36,z),(x,.36,z),.136,.122,"Bark",10)
            cylinder("End grain",(x,-.368,z),(x,-.36,z),.107,.11,"Cedar light",10)


def stump():
    cylinder("Stump bark",(0,0,0),(.04,.02,.43),.42,.34,"Bark",11)
    cylinder("Stump end grain",(.04,.02,.43),(.042,.02,.453),.30,.29,"Cedar light",11)


def bin_prop():
    cylinder("Refuse bin",(0,0,0),(0,0,.72),.24,.29,"Teal")
    cylinder("Bin lid",(0,0,.71),(0,0,.81),.32,.30,"Ink")
    box("Lid slot",(0,-.09,.815),(.23,.095,.03),"Slate",.02)


def mailbox():
    cylinder("Mailbox stake",(0,0,0),(0,0,.94),.065,.065,"Cedar",10)
    box("Mailbox",(0,0,.96),(.33,.51,.37),"Teal",.13)
    box("Mailbox flag",(.178,-.04,1.045),(.032,.21,.067),"Honey",.018)


def lamp():
    cylinder("Pedestal",(0,0,0),(0,0,.36),.20,.14,"Stone")
    cylinder("Tapered pole",(0,0,0),(0,0,3.44),.103,.061,"Ink")
    box("Lantern base",(0,0,3.39),(.35,.35,.13),"Ink")
    box("Lantern lens",(0,0,3.56),(.31,.31,.29),"Cream")
    box("Lantern lid",(0,0,3.75),(.43,.43,.12),"Ink")


def fence():
    for x in (-1.34,1.34):
        box("Split cedar post",(x,0,.60),(.18,.22,1.2),"Walnut")
    for z in (.36,.79):
        box("Split cedar rail",(0,0,z),(2.84,.12,.145),"Cedar light")


def mound():
    rings, segments = 5,28
    verts=[(0,0,2.9)]
    for k in range(1,rings+1):
        f=k/rings
        for i in range(segments):
            a=2*pi*i/segments
            deformation=1+.09*sin(3*a)+.06*cos(5*a)
            z=2.90*(1-f*f)**1.4
            verts.append((10.4*f*cos(a)*deformation,6.8*f*sin(a)*deformation,
                          z*(1+.07*sin(2*a))))
    faces=[(0,1+i,1+(i+1)%segments) for i in range(segments)]
    for row in range(rings-1):
        for i in range(segments):
            a=1+row*segments+i
            b=1+row*segments+(i+1)%segments
            faces.append((a,a+segments,b+segments,b))
    mesh("Soft illustrated embankment",verts,faces,"Land",True)


def sign():
    for x in (-.76,.76):
        box("Sign support",(x,0,1.30),(.16,.18,2.6),"Walnut")
    box("Sign panel",(0,0,2.46),(2.13,.26,1.12),"Teal",.14)
    box("Sign border",(0,-.146,2.46),(1.93,.085,.91),"Cream",.105)
    box("Sign enamel",(0,-.20,2.46),(1.82,.051,.79),"Teal",.09)


def picnic_shelter():
    for x in (-1.84,1.84):
        for y in (-1.38,1.38):
            box("Rounded cedar column", (x,y,1.38),(.23,.23,2.77),"Cedar",.045)
            box("Stone foot", (x,y,.15),(.39,.39,.30),"Stone",.062)
    for y in (-1.38,1.38):
        box("Cross beam",(0,y,2.69),(4.18,.23,.22),"Walnut",.047)
    for x in (-1.78,1.78):
        box("Long roof beam",(x,0,2.7),(.22,3.4,.22),"Cedar light",.038)
    gable(4.10,3.40,2.71,3.57,"Cedar light")
    roof_panels(4.35,3.73,2.82,3.61,"Shingle")


def overlook_deck():
    for y in range(-7,8):
        box("Low deck board",(0,y*.255,.016),(3.10,.248,.038),"Cedar",.015)
    for x in (-1.39,1.39):
        for y in (-.87,.0,.87,1.77):
            box("Rail post",(x,y,.58),(.12,.12,1.03),"Walnut",.026)
        box("Long deck rail",(x,.39,1.01),(.14,2.89,.12),"Cedar light",.03)
    box("Looking rail",(0,1.77,1.01),(2.84,.14,.12),"Cedar light",.03)


def picnic_table():
    for y in (-.72,.72):
        cylinder("Splayed table leg",(-.48,y,.04),(.38,y,.70),.065,.063,"Walnut",8)
        cylinder("Splayed table leg",(.48,y,.04),(-.38,y,.70),.065,.063,"Walnut",8)
        box("Seat support",(0,y,.40),(1.54,.12,.12),"Walnut",.026)
    for x in (-.64,.64):
        box("Seat",(x,0,.49),(.29,1.87,.105),"Cedar light",.038)
    for x in (-.28,-.09,.10,.29):
        box("Rounded table plank",(x,0,.79),(.18,1.9,.12),"Cedar",.025)


BUILDERS = {
    "cabin_a": lambda: cabin(0), "cabin_b": lambda: cabin(1), "cabin_c": lambda: cabin(2),
    "market": market, "canopy": canopy, "pump": pump, "pickup": pickup,
    "pine_a": lambda: pine(0), "pine_b": lambda: pine(1), "pine_c": lambda: pine(2),
    "rock": rock, "shrub": undergrowth, "stump": stump, "mound": mound,
    "bench": bench, "woodpile": logpile, "bin": bin_prop, "mailbox": mailbox,
    "lamp": lamp, "fence": fence, "road_sign": sign,
    "picnic_shelter": picnic_shelter, "overlook_deck": overlook_deck, "picnic_table": picnic_table,
}
ASSETS.mkdir(parents=True, exist_ok=True)
for index, (key, builder) in enumerate(BUILDERS.items()):
    CURRENT = bpy.data.collections.new(key)
    bpy.context.scene.collection.children.link(CURRENT)
    PARTS.clear()
    builder()

    # Build one indexed mesh per asset, keeping editable original pieces in the .blend.
    bpy.ops.object.select_all(action="DESELECT")
    evaluated = bpy.context.evaluated_depsgraph_get()
    merged = []
    for source in PARTS:
        converted = bpy.data.meshes.new_from_object(source.evaluated_get(evaluated))
        converted.transform(source.matrix_world)
        obj = bpy.data.objects.new(source.name, converted)
        CURRENT.objects.link(obj)
        obj.select_set(True)
        merged.append(obj)
    bpy.context.view_layer.objects.active = merged[0]
    bpy.ops.object.join()
    export = bpy.context.object
    export.name = key
    if "--extension" not in sys.argv or key in ("cabin_a", "cabin_b", "cabin_c", "picnic_shelter", "overlook_deck", "picnic_table"):
        bpy.ops.export_scene.gltf(filepath=str(ASSETS / (key+".glb")), export_format="GLB",
                                  use_selection=True, export_materials="EXPORT")
    bpy.data.objects.remove(export, do_unlink=True)
    # Catalogue layout for editing. Every GLB retains its local ground-level origin.
    offset = Vector(((index%5)*15, -(index//5)*12, 0))
    pivot = bpy.data.objects.new(key+"_origin",None)
    CURRENT.objects.link(pivot)
    pivot.location = offset
    for obj in PARTS:
        obj.parent = pivot
    print("KIT", key, len(PARTS))

bpy.ops.wm.save_as_mainfile(filepath=str(OUT), compress=True)
