"""GLB budget, skeleton, skin and distinct animation checks without Blender."""
from pathlib import Path
import hashlib
import json
import struct

ROOT=Path(__file__).resolve().parents[2]/"assets/characters"
CORE = {
    "Root","Pelvis","SpineLower","SpineUpper","Chest","Neck","Head",
    *(base+"_"+side for side in "LR" for base in
      ("Clavicle","UpperArm","Forearm","Hand","Thigh","Shin","Foot","Claw1","Claw2"))
}

def parse(path):
    with path.open("rb") as stream:
        magic,version,length=struct.unpack("<4sII",stream.read(12))
        assert (magic,version,length)==(b"glTF",2,path.stat().st_size),path
        size,kind=struct.unpack("<I4s",stream.read(8))
        assert kind==b"JSON",path
        doc=json.loads(stream.read(size))
        size,kind=struct.unpack("<I4s",stream.read(8))
        assert kind==b"BIN\0",path
        data=stream.read(size)
        return doc,data

def fingerprint(clip,doc,data):
    digest=hashlib.sha256()
    for channel in clip["channels"]:
        sampler=clip["samplers"][channel["sampler"]]
        for field in ("input","output"):
            accessor=doc["accessors"][sampler[field]]
            view=doc["bufferViews"][accessor["bufferView"]]
            start=view.get("byteOffset",0)
            digest.update(data[start:start+view["byteLength"]])
    return digest.hexdigest()

BUDGETS = [
    ("player",8000,15000,110,3),
    ("enemy",4000,8000,93,3),
    ("claw",0,300,0,1),
    ("arcade_blaster",0,4000,0,4),
]

for name,min_tri,max_tri,clips,maximum_primitives in BUDGETS:
    doc,data=parse(ROOT/(name+".glb"))
    primitives=[p for m in doc["meshes"] for p in m["primitives"]]
    triangles=sum(doc["accessors"][p["indices"]]["count"]//3 for p in primitives)
    assert min_tri<=triangles<=max_tri,(name,triangles,max_tri)
    assert len(primitives)<=maximum_primitives,(name,len(primitives))
    actions=doc.get("animations",[])
    assert len(actions)==clips,(name,len(actions))
    assert len({c["name"] for c in actions})==clips,name
    assert len({fingerprint(a,doc,data) for a in actions})==clips,name
    if clips:
        assert CORE <= {n["name"] for n in doc["nodes"]},name
        for primitive in primitives:
            assert {"JOINTS_0","WEIGHTS_0"} <= primitive["attributes"].keys(),name
            assert "JOINTS_1" not in primitive["attributes"],name
    print(f"PASS {name}: {triangles:,} triangles, {len(primitives)} primitives, {clips} distinct animations")
