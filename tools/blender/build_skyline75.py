"""Generate compact, separately instanced roof silhouettes for Foundry."""
import bpy, math, sys
from pathlib import Path
from mathutils import Vector

dest=Path(sys.argv[sys.argv.index("--")+1])
dest.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
def mat(name, rgb, rough=.42, metal=0., emiss=0.):
    m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*rgb,1)
    p.inputs["Roughness"].default_value=rough
    p.inputs["Metallic"].default_value=metal
    p.inputs["Emission Color"].default_value=(*rgb,1)
    p.inputs["Emission Strength"].default_value=emiss
    return m
bone=mat("Ivory limestone",(.68,.53,.36),.59)
rose=mat("Warm coral ceramic",(.55,.21,.15),.62)
aqua=mat("Turquoise metal",(.07,.28,.31),.31,.25)
glass=mat("Deep sea glass",(.06,.25,.33),.24,.17)
shadow=mat("Blue charcoal",(.052,.09,.13),.44)
gold=mat("Honey bronze",(.70,.40,.14),.36,.30,.05)
mist=mat("Pearl cement",(.63,.67,.59),.55)
def finish(obj, material, width=0.):
    obj.data.materials.append(material)
    if width:
        b=obj.modifiers.new("Rounded clear highlights","BEVEL")
        b.width=width;b.segments=2
        w=obj.modifiers.new("Face normals","WEIGHTED_NORMAL")
        w.keep_sharp=True
    return obj
def cube(pos, dims, material,width=.025):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
    o=bpy.context.object;o.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,material,width)
def disc(pos,rx,ry,z,material,n=28):
    bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=1,depth=z,location=pos)
    o=bpy.context.object;o.scale=(rx,ry,1.)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    for face in o.data.polygons:
        if len(face.vertices)==4: face.use_smooth=True
    return finish(o,material,.012)
def beam(a,b,w,m):
    start=Vector(a); end=Vector(b);d=end-start
    o=cube((start+end)*.5,(w,w,d.length),m,min(w*.15,.012))
    o.rotation_euler=d.to_track_quat("Z","Y").to_euler()
    return o
def crown(name, maker):
    old=set(bpy.data.objects)
    maker()
    objs=[o for o in bpy.data.objects if o not in old]
    for o in objs:
        bpy.context.view_layer.objects.active=o
        for modifier in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.join()
    o=bpy.context.object
    bpy.context.scene.cursor.location=(0,0,0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    o.name=name
    o.data.name=name+"-mesh"
    bpy.ops.object.select_all(action="DESELECT")
def hotel():
    for z,rx,ry,m in [(.02,.48,.35,mist),(.11,.40,.29,glass),(.20,.36,.25,bone),(.26,.26,.18,aqua)]:
        disc((0,0,z),rx,ry,.09,m)
    for i in range(8):
        a=i*math.tau/8
        disc((.29*math.cos(a),.21*math.sin(a),.21),.019,.019,.055,gold,10)
def deco():
    for i,(w,d,h) in enumerate([(.82,.66,.11),(.60,.54,.12),(.42,.42,.13),(.23,.24,.14)]):
        cube((0,0,.06+i*.095),(w,d,h),bone,.026)
        cube((0,-d*.5-.005,.06+i*.095),(w*.81,.017,h*.25),gold,.004)
    disc((0,0,.49),.022,.022,.23,shadow,10)
    disc((0,0,.61),.043,.043,.028,gold,12)
def lantern():
    disc((0,0,.02),.38,.38,.07,aqua)
    disc((0,0,.144),.30,.30,.19,glass,24)
    disc((0,0,.25),.34,.34,.044,mist)
    for i in range(10):
        a=i*math.tau/10
        disc((.294*math.cos(a),.294*math.sin(a),.135),.018,.018,.175,bone,10)
    disc((0,0,.315),.19,.19,.09,gold,16)
def fins():
    cube((0,0,.053),(.78,.68,.106),mist)
    for side in (-1,1):
        for i in range(4):
            y=(i-1.5)*.168
            beam((side*.36,y,.08),(side*.23,y,.41+i*.032),.041,bone)
    cube((0,0,.205),(.44,.55,.215),glass)
    cube((0,0,.33),(.47,.57,.046),aqua)
def roofgarden():
    cube((0,0,.025),(.88,.77,.07),mist)
    for side in (-1,1):
        cube((side*.414,0,.084),(.049,.77,.07),bone)
        cube((0,side*.365,.084),(.79,.045,.07),bone)
    cube((.10,.03,.067),(.49,.27,.055),aqua)
    for x in (-.31,-.18,.27):
        for y in (-.23,.23):
            disc((x,y,.11),.072,.065,.09,mat_green,14)
    for side in (-1,1):
        beam((-.20,side*.17,.09),(-.20,side*.17,.26),.025,shadow)
        beam((-.39,side*.17,.09),(-.39,side*.17,.26),.025,shadow)
    for i in range(6):
        x=-.396+i*.037
        beam((x,-.18,.26),(x,.18,.26),.012,bone)
def harbor():
    cube((0,0,.025),(.85,.67,.08),rose)
    for x in (-.26,0,.26):
        roof=cube((x,-.04,.17),(.21,.60,.11),aqua)
        roof.rotation_euler.y=.22
        cube((x,.27,.108),(.18,.06,.12),glass,.012)
    for x in (-.31,.31):
        disc((x,.17,.182),.05,.05,.19,shadow,14)
        disc((x,.17,.258),.06,.06,.034,gold,14)
def bridge():
    cube((0,0,.04),(.92,.37,.09),bone)
    cube((0,0,.14),(.87,.316,.145),glass)
    for side in (-1,1):
        for j in range(7):
            x=(j-3)*.125
            beam((x,side*.159,.08),(x,side*.159,.21),.022,bone)
    cube((0,0,.229),(.91,.40,.045),mist)
mat_green=mat("Roof planting",(.22,.36,.20),.77)
for name,fn in [("hotel_terrace",hotel),("deco_spire",deco),("round_lantern",lantern),
        ("finned_cap",fins),("roof_garden",roofgarden),("harbor_sawtooth",harbor),("skybridge",bridge)]:
    crown(name,fn)
editable=Path(sys.argv[sys.argv.index("--")+2]) if len(sys.argv)>sys.argv.index("--")+2 else dest
editable.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(editable/"skyline-kit.blend"),compress=True)
bpy.ops.export_scene.gltf(filepath=str(dest/"skyline-kit.glb"),export_format="GLB",
                          export_materials="EXPORT",export_cameras=False,export_lights=False)
