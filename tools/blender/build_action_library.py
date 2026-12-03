"""Rebuild an action library or refresh just the player skin before export."""
from pathlib import Path
import sys
import bpy

HERE=Path(__file__).resolve().parent
PROJECT=HERE.parents[1]
sys.path.insert(0,str(HERE))
from motions import author

quad="--quad" in sys.argv
skin_only="--player-skin" in sys.argv
player=quad or skin_only or "--player" in sys.argv
name="player" if player else "enemy"
prefixes=("hero_quad","bipedal_","feral_","jump_run") if quad else ("",) if player else (
    "npc_", "idle_neutral", "idle_variation_01", "idle_variation_02",
)
source=HERE/"sources"/(name+".blend")
bpy.ops.wm.open_mainfile(filepath=str(source))
rig=bpy.data.objects["Rig"]
if skin_only:
    from build_skin import refresh_player_body
    refresh_player_body(rig)
else:
    for track in list(rig.animation_data.nla_tracks):
        if track.name.startswith(prefixes):
            rig.animation_data.nla_tracks.remove(track)
    for action in list(bpy.data.actions):
        if action.name.startswith(prefixes):
            bpy.data.actions.remove(action)
    if quad:
        author(rig,{},library="quad")
    elif player:
        author(rig,{},library="player")
        author(rig,{},library="quad")
    else:
        author(rig,{},library="idle")
        author(rig,{},library="npc")
# Export a runtime rig without the source-only editable controls.
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(source))
bpy.ops.object.select_all(action="DESELECT")
rig.select_set(True)
bpy.context.view_layer.objects.active=rig
for bone in rig.pose.bones:
    for constraint in list(bone.constraints):
        if constraint.name=="Editable two-bone IK":
            bone.constraints.remove(constraint)
for driver in list(rig.animation_data.drivers):
    if "Editable two-bone IK" in driver.data_path:
        rig.driver_remove(driver.data_path,driver.array_index)
control_names=[bone.name for bone in rig.data.bones if bone.name.startswith(("CTRL_","POLE_"))]
bpy.ops.object.mode_set(mode="EDIT")
for control_name in control_names:
    rig.data.edit_bones.remove(rig.data.edit_bones[control_name])
bpy.ops.object.mode_set(mode="OBJECT")
for obj in rig.children:
    if obj.type=="MESH" and not obj.name.endswith("_preview"):
        obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(PROJECT/"assets/characters"/(name+".glb")),use_selection=True,
    export_animations=True,export_animation_mode="NLA_TRACKS",export_force_sampling=True,
    export_frame_range=False,export_all_influences=False)
