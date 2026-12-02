"""Original compact training blaster for the cartoon sandbox."""
from pathlib import Path
from math import radians
import bpy

root=Path(__file__).resolve().parents[2]
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

def material(name,color,roughness):
    value=bpy.data.materials.new(name)
    value.diffuse_color=(*color,1)
    value.use_nodes=True
    node=value.node_tree.nodes.get("Principled BSDF")
    node.inputs["Base Color"].default_value=(*color,1)
    node.inputs["Roughness"].default_value=roughness
    return value

shell=material("Deep teal polymer",(.06,.23,.26),.54)
trim=material("Saffron safety caps",(.88,.43,.095),.61)
dark=material("Rubber grip",(.035,.076,.085),.72)
light=material("Pulse indicator",(.28,.83,.80),.36)

def box(name,at,dims,corner,mat,roll=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=at,rotation=(radians(roll),0,0))
    object=bpy.context.object
    object.name=name
    object.scale=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    bevel=object.modifiers.new("Soft molded corners","BEVEL")
    bevel.width=corner
    bevel.segments=3
    normal=object.modifiers.new("Weighted shading","WEIGHTED_NORMAL")
    normal.keep_sharp=True
    object.data.materials.append(mat)
    return object

box("Receiver",(0,-.076,.054),(.133,.263,.122),.029,shell)
box("Grip",(0,-.001,-.034),(.091,.109,.138),.033,dark,15)
box("Grip base",(0,.013,-.106),(.104,.104,.040),.012,trim,15)
box("Muzzle housing",(0,-.221,.056),(.124,.100,.105),.025,trim)
box("Muzzle lens",(0,-.276,.056),(.075,.023,.067),.009,dark)
box("Lens cap",(0,-.290,.056),(.051,.009,.046),.004,light)
box("Top ridge",(0,-.051,.122),(.075,.146,.039),.012,dark)
for x in [-.069,.069]:
    box("Charge indicator",(x,-.100,.067),(.012,.090,.03),.005,light)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/"tools/blender/sources/arcade_blaster.blend"))
parts=list(bpy.context.scene.objects)
for part in parts:
    bpy.context.view_layer.objects.active=part
    for modifier in list(part.modifiers):
        bpy.ops.object.modifier_apply(modifier=modifier.name)
bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active=bpy.data.objects["Receiver"]
bpy.ops.object.join()
bpy.context.object.name="Arcade Blaster"
bpy.ops.export_scene.gltf(filepath=str(root/"assets/characters/arcade_blaster.glb"),export_apply=True)
