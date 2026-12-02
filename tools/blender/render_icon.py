"""Render the existing protagonist for the launcher icon."""
from mathutils import Vector
from pathlib import Path
import bpy

root=Path(__file__).resolve().parents[2]
bpy.ops.wm.open_mainfile(filepath=str(root/"tools/blender/sources/player.blend"))
scene=bpy.context.scene
rig=bpy.data.objects["Rig"]
rig.animation_data.action=None
for track in rig.animation_data.nla_tracks:
    track.mute=True
for bone in rig.pose.bones:
    bone.location=(0,0,0)
    bone.rotation_quaternion=(1,0,0,0)
for object in bpy.data.objects:
    if object.name.endswith("_preview"):
        object.hide_render=True

world=bpy.data.worlds.new("Icon background")
world.use_nodes=True
world.node_tree.nodes["Background"].inputs[0].default_value=(.018,.032,.054,1)
world.node_tree.nodes["Background"].inputs[1].default_value=.56
scene.world=world

def point(object, target):
    object.rotation_euler=(Vector(target)-object.location).to_track_quat("-Z","Y").to_euler()

def area(name,location,color,energy,size):
    settings=bpy.data.lights.new(name,"AREA")
    settings.energy=energy
    settings.color=color
    settings.shape="DISK"
    settings.size=size
    object=bpy.data.objects.new(name,settings)
    scene.collection.objects.link(object)
    object.location=location
    point(object,(0,0,1.42))

area("Soft portrait key",(-.71,-.82,2.1),(1,.92,.82),36,.66)
area("Cool fill",(.62,-.52,1.47),(.56,.78,1),20,.56)
area("Amber edge",(.55,.41,1.73),(1,.48,.22),18,.43)
settings=bpy.data.cameras.new("Launcher portrait")
camera=bpy.data.objects.new("Launcher portrait",settings)
scene.collection.objects.link(camera)
camera.location=(.024,-1.7,1.474)
point(camera,(0,0,1.43))
settings.type="ORTHO"
settings.ortho_scale=.80
scene.camera=camera
scene.render.engine="CYCLES"
scene.cycles.samples=64
scene.cycles.use_denoising=False
scene.render.resolution_x=scene.render.resolution_y=512
scene.render.resolution_percentage=100
scene.render.image_settings.file_format="PNG"
scene.render.filepath=str(root/"assets/icon.png")
bpy.ops.render.render(write_still=True)
