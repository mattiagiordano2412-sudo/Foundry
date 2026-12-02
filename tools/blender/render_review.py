"""Render studio turnarounds and pose checks from the editable hero source."""
import os
from pathlib import Path
from mathutils import Vector, Matrix
import bpy
import sys

ROOT=Path(__file__).resolve().parents[2]
OUT=Path(os.environ.get("ALPHA_REVIEW_DIR", ROOT/"docs/previews"))
OUT.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(ROOT/"tools/blender/sources/player.blend"))
scene=bpy.context.scene
rig=bpy.data.objects["Rig"]
body=bpy.data.objects["Body"]
blades=[obj for obj in bpy.context.scene.objects if obj.name.endswith("_preview")]

scene.render.engine="CYCLES"
scene.cycles.samples=24
scene.cycles.use_denoising=False
scene.render.threads_mode="FIXED"
scene.render.threads=3
scene.render.resolution_x=400
scene.render.resolution_y=480
scene.render.resolution_percentage=100
scene.world.color=(.25,.25,.25)
scene.view_settings.view_transform="AgX"

def mat(name,color):
    item=bpy.data.materials.new(name)
    item.diffuse_color=(*color,1)
    item.use_nodes=True
    item.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(*color,1)
    return item

bpy.ops.mesh.primitive_plane_add(size=200, location=(0,0,-.013))
floor=bpy.context.object
floor.data.materials.append(mat("Studio slate",(.112,.147,.175)))

def aim(obj, where):
    obj.rotation_euler=(Vector(where)-obj.location).to_track_quat("-Z","Y").to_euler()

for name,place,power,size,color in [
    ("Key",(-2,-3,4),460,4,(1,.89,.79)),("Fill",(2,-2,2.4),165,3,(.72,.84,1)),
    ("Rim",(0,2,3.8),460,2.6,(.79,.88,1))]:
    data=bpy.data.lights.new(name,"AREA")
    data.energy,data.shape,data.size,data.color=power,"DISK",size,color
    obj=bpy.data.objects.new(name,data)
    scene.collection.objects.link(obj)
    obj.location=place
    aim(obj,(0,0,.9))

camera=bpy.data.objects.new("Camera",bpy.data.cameras.new("Studio"))
camera.data.type="ORTHO"
camera.data.ortho_scale=2.05
scene.collection.objects.link(camera)
scene.camera=camera

def rest():
    rig.animation_data.action=None
    for bone in rig.pose.bones:
        bone.matrix_basis=Matrix.Identity(4)
    bpy.context.view_layer.update()

def pose(name, frac):
    rest()
    action=bpy.data.actions[name]
    rig.animation_data.action=action
    scene.frame_set(round(action.frame_range.y*frac))
    bpy.context.view_layer.update()

def render(name,position,show_blades=False, target=(0,0,.85)):
    for blade in blades:
        blade.hide_render=not show_blades
    camera.location=position
    aim(camera,target)
    scene.render.filepath=str(OUT/(name+".png"))
    bpy.ops.render.render(write_still=True)

if "--motion" in sys.argv:
    scene.render.resolution_x=280
    scene.render.resolution_y=320
    scene.cycles.samples=10
    only = next((arg.split("=",1)[1] for arg in sys.argv if arg.startswith("--clip-prefix=")), "")
    for name in [
        "idle_neutral", "walk_cycle", "walk_start", "walk_stop", "run_cycle", "run_start", "run_stop",
        "pivot_180", "jump_takeoff", "jump_airborne", "jump_fall", "jump_land_soft", "jump_land_hard",
        "punch_left", "punch_right", "punch_heavy", "claws_extend", "claws_retract",
        "claws_slash_left", "claws_slash_diagonal", "claws_double_slash", "claws_thrust",
        "hit_react_right", "ragdoll_transition", "fall_front", "fall_back", "get_up_front", "get_up_back",
    ]:
        if not name.startswith(only):
            continue
        for i,(frac,view) in enumerate(((.14,(4,-3,1.19)),(.38,(0,-5,1.17)),(.60,(-4,-2,1.16)),(.88,(-3,-4,1.15)))):
            pose(name,frac)
            render(name+f"-{i+1}",view,name.startswith("claws_") and name not in ("claws_extend","claws_retract"))
    sys.exit(0)

rest()
render("01-front",(0,-5,1.08))
render("02-side",(5,0,1.08))
render("03-back",(0,5,1.08))
render("04-claws",(3,-5,1.3),True)
pose("punch_right",.47)
render("05-punch",(-3,-5,1.15))
pose("jump_land_hard",.28)
render("06-landing",(4,-5,1.15))
pose("claws_slash_diagonal",.47)
render("07-slash",(3,-5,1.30),True)

if "--technical" in sys.argv:
    rest()
    wiremat=mat("Wire overlay",(.038,.11,.14))
    body.data.materials.append(wiremat)
    wire=body.modifiers.new("Wire overlay","WIREFRAME")
    wire.thickness=.0011
    wire.use_replace=False
    wire.material_offset=1
    render("08-wire",(1,-5,1.1))
    body.modifiers.remove(wire)
    for obj in rig.children:
        obj.hide_render=True
    bone_mat=mat("Bone amber",(.86,.43,.13))
    joint_mat=mat("Joint ivory",(.94,.88,.69))
    for b in rig.pose.bones:
        if b.name.startswith(("CTRL_","POLE_")):
            continue
        head=rig.matrix_world @ b.head
        tail=rig.matrix_world @ b.tail
        delta=tail-head
        bpy.ops.mesh.primitive_cone_add(vertices=10,radius1=.027,radius2=.010,depth=delta.length,location=(head+tail)/2)
        cone=bpy.context.object
        cone.rotation_euler=delta.to_track_quat("Z","Y").to_euler()
        cone.data.materials.append(bone_mat)
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=.022,location=head)
        bpy.context.object.data.materials.append(joint_mat)
    render("09-rig",(1,-5,1.1))
