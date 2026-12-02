"""Check torso isolation and sample exported-style linear skinning in Blender."""
import argparse
import csv
import sys
from pathlib import Path

import bpy
import numpy as np


def load_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=Path(__file__).parent/"sources/player.blend")
    parser.add_argument("--csv", type=Path)
    parser.add_argument("--report-only", action="store_true", help="compare older assets without applying assertions")
    return parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])


def count_sections(positions, edges):
    # A horizontal band below the shoulders contains a torso and two separate arms.
    inside = (positions[:, 2]>.748) & (positions[:, 2]<.900)
    neighbours = {int(index): [] for index in np.flatnonzero(inside)}
    for a, b in edges[inside[edges].all(axis=1)]:
        neighbours[a].append(b)
        neighbours[b].append(a)
    sizes = []
    while neighbours:
        queue = neighbours.pop(next(iter(neighbours)))
        size = 1
        while queue:
            adjacent = neighbours.pop(queue.pop(), None)
            if adjacent is not None:
                queue.extend(adjacent)
                size += 1
        sizes.append(size)
    return sum(size>=12 for size in sizes)


def strain_report(body, rig, positions, edges, source_name):
    body.modifiers[0].use_deform_preserve_volume = False
    rig.animation_data.action = None
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    actions = [action for action in bpy.data.actions if action.users>0]
    if source_name == "enemy":
        actions = [action for action in actions if action.name.startswith(("idle", "hit", "fall", "stumble", "ragdoll", "get_up", "npc_"))]
    lengths = np.linalg.norm(positions[edges[:, 0]]-positions[edges[:, 1]], axis=1)
    middle = positions[edges].mean(axis=1)
    x, _, z = middle.T
    flank = (np.abs(x)>.12) & (np.abs(x)<.245) & (z>.70) & (z<1.005) & (lengths>.009)
    hip = (np.abs(x)>.045) & (np.abs(x)<.245) & (z>.48) & (z<.72) & (lengths>.009)
    scene = bpy.context.scene
    evaluations = bpy.context.evaluated_depsgraph_get()
    for action in sorted(actions, key=lambda a: a.name):
        rig.animation_data.action = action
        first, last = map(float, action.frame_range)
        greatest = np.zeros(2)
        for frame in sorted(set(np.rint(np.linspace(first,last,11)).astype(int))):
            scene.frame_set(int(frame))
            deformed = body.evaluated_get(evaluations).data.vertices
            xyz = np.empty(len(positions)*3,dtype=np.float32)
            deformed.foreach_get("co", xyz)
            xyz = xyz.reshape(-1,3)
            ratios = np.linalg.norm(xyz[edges[:, 0]]-xyz[edges[:, 1]], axis=1)/np.maximum(lengths,1e-8)
            greatest = np.maximum(greatest, [np.percentile(ratios[flank],99),np.percentile(ratios[hip],99)])
        yield action.name, *greatest


def run():
    args = load_args()
    bpy.ops.wm.open_mainfile(filepath=str(args.source.resolve()))
    body = bpy.data.objects["Body"]
    rig = bpy.data.objects["Rig"]
    positions = np.array([vertex.co[:] for vertex in body.data.vertices])
    edges = np.array([edge.vertices[:] for edge in body.data.edges])
    sections = count_sections(positions,edges)
    side, _, height = positions.T
    waist = (np.abs(side)<.225) & (height>.59) & (height<.84)
    arm_groups = {group.index for group in body.vertex_groups
                  if group.name.startswith(("Clavicle", "UpperArm", "Forearm", "Hand"))}
    arm_leak = max(sum(weight.weight for weight in body.data.vertices[i].groups if weight.group in arm_groups)
                   for i in np.flatnonzero(waist))
    print(f"Profile sections below the shoulders: {sections}; maximum waist arm weight: {arm_leak:.3f}")
    report = list(strain_report(body, rig, positions, edges, args.source.stem))
    if args.csv:
        with args.csv.open("w", newline="") as stream:
            writer = csv.writer(stream)
            writer.writerow(("clip", "flank_peak_edge_ratio_p99", "hip_peak_edge_ratio_p99"))
            writer.writerows((name, f"{flank:.3f}", f"{hip:.3f}") for name, flank, hip in report)
    for column, region in [(1,"flank"), (2,"hip")]:
        worst = sorted(report,key=lambda sample: sample[column],reverse=True)[:5]
        print(f"{region}, largest 99th-percentile edge ratios over {len(report)} clips:",
              ", ".join(f"{sample[0]} {sample[column]:.2f}×" for sample in worst))
    if not args.report_only:
        assert sections == 3, "The arm and waist must be separate below the shoulder"
        assert arm_leak < .07, "Arm weights drive the waist"
        assert max(row[1] for row in report) < 4.1, "Excessive flank strain across the pose scan"
        assert max(row[2] for row in report) < 3.2, "Excessive hip strain across the pose scan"


if __name__ == "__main__":
    run()
