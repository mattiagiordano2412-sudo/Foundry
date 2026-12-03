"""Generate and bind the character skin to either a new or an existing rig."""

import os
from pathlib import Path
import subprocess
import tempfile

import bmesh
import bpy
import numpy as np

from skin_weights import point_weights, refine_arm_weights


def build_body(player=False):
    # Polygonize outside Blender so its embedded Python does not need SciPy wheels.
    with tempfile.TemporaryDirectory() as temp_dir:
        surface_file = Path(temp_dir) / "skin.obj"
        command = [os.environ.get("ALPHA_PYTHON", "python3"),
                   str(Path(__file__).with_name("surface_field.py")), str(surface_file)]
        if player:
            command.append("--player")
        subprocess.run(command, check=True)
        vertices, faces = [], []
        with surface_file.open() as stream:
            for line in stream:
                kind, *fields = line.split()
                if kind == "v":
                    vertices.append(tuple(map(float, fields)))
                elif kind == "f":
                    faces.append(tuple(int(field)-1 for field in fields))

    data = bpy.data.meshes.new("Body")
    data.from_pydata(vertices, [], faces)
    topology = bmesh.new()
    topology.from_mesh(data)
    bmesh.ops.recalc_face_normals(topology, faces=list(topology.faces))
    topology.to_mesh(data)
    topology.free()

    body = bpy.data.objects.new("Body", data)
    bpy.context.collection.objects.link(body)
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    relax = body.modifiers.new("Relax junctions", "SMOOTH")
    relax.factor = .74
    relax.iterations = 5
    bpy.ops.object.modifier_apply(modifier=relax.name)
    budget = body.modifiers.new("Runtime triangle budget", "DECIMATE")
    budget.ratio = .135
    bpy.ops.object.modifier_apply(modifier=budget.name)
    for face in body.data.polygons:
        face.use_smooth = True
    return body


def weight_body(body, rig, player=False):
    body.parent = rig
    modifier = body.modifiers.get("Preserve joint volume")
    if modifier is None:
        modifier = body.modifiers.new("Preserve joint volume", "ARMATURE")
        modifier.object = rig
        modifier.use_deform_preserve_volume = True

    specs = {bone.name: (bone.head_local, bone.tail_local, bone.parent, bone.use_deform)
             for bone in rig.data.bones}
    names = [name for name, (_, _, _, deform) in specs.items() if deform]
    body.vertex_groups.clear()
    groups = [body.vertex_groups.new(name=name) for name in names]
    positions = np.array([vertex.co[:] for vertex in body.data.vertices])
    edges = np.array([edge.vertices[:] for edge in body.data.edges])
    weights = point_weights(positions, edges, specs, names, player=player)
    if player:
        refine_arm_weights(positions, weights, specs, names)
    for index, channels in enumerate(np.argsort(weights, axis=1)[:, -4:]):
        channels = [channel for channel in channels if weights[index, channel] > .0001]
        total = sum(weights[index, channel] for channel in channels)
        for channel in channels:
            groups[channel].add([index], weights[index, channel]/total, "REPLACE")


def refresh_player_body(rig):
    body = bpy.data.objects["Body"]
    previous = body.data
    replacement = build_body(player=True)
    body.data = replacement.data
    body.data.materials.append(previous.materials[0])
    bpy.data.objects.remove(replacement, do_unlink=True)
    bpy.data.meshes.remove(previous)
    body.data.name = "Body"
    weight_body(body, rig, player=True)
