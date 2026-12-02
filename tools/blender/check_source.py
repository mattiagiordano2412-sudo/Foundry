"""Check editable Blender sources for manifold skin, normalized weights and IK controls."""
from pathlib import Path
import bpy
import bmesh

ROOT=Path(__file__).resolve().parent/"sources"
for name in ("player","enemy"):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/(name+".blend")))
    body=bpy.data.objects["Body"]
    rig=bpy.data.objects["Rig"]
    mesh=bmesh.new()
    mesh.from_mesh(body.data)
    assert all(edge.is_manifold for edge in mesh.edges),name
    remaining=set(mesh.verts)
    walk=[remaining.pop()]
    while walk:
        v=walk.pop()
        for edge in v.link_edges:
            other=edge.other_vert(v)
            if other in remaining:
                remaining.remove(other)
                walk.append(other)
    assert not remaining,(name,"disconnected geometry")
    assert mesh.calc_volume(signed=True)>0,(name,"inverted normals")
    mesh.free()
    totals=[sum(g.weight for g in v.groups) for v in body.data.vertices]
    assert all(.98<s<1.02 for s in totals),(name,min(totals),max(totals))
    assert max(len(v.groups) for v in body.data.vertices)<=4,(name,"too many skin influences")
    assert sum(b.name.startswith("CTRL_") for b in rig.data.bones)==4,name
    assert sum(b.name.startswith("POLE_") for b in rig.data.bones)==4,name
    print("PASS",name,"is a connected watertight skin with outward normals, normalized weights and posing controls")
