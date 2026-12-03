"""Clean up the Alpha 0.5.0 arm mesh without altering the skeleton, weights or clips."""
import hashlib
import json
import math
import struct
import sys
from pathlib import Path

LEGACY_BLOB = "32dd6dea58e7d3b689a1b6c2c3ec88c2d47eca13"


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x-a)/(b-a)))
    return t*t*(3-2*t)


def gauss(x):
    return math.exp(-x*x)


def center(y, a, b, c):
    if y < .862:
        t = max(0., min(1., (y-.692)/.17))
        return a+(b-a)*t
    t = max(0., min(1., (y-.862)/.222))
    return b+(c-b)*t


def repair(path):
    raw = path.read_bytes()
    blob = hashlib.sha1(f"blob {len(raw)}\0".encode()+raw).hexdigest()
    if blob != LEGACY_BLOB:
        print("Arm cleanup skipped: mesh is not the known oversized Alpha 0.5.0 asset")
        return
    magic, version, length, json_size, kind = struct.unpack_from("<5I", raw)
    if magic != 0x46546C67 or version != 2 or length != len(raw) or kind != 0x4E4F534A:
        raise ValueError("Invalid GLB header")
    doc = json.loads(raw[20:20+json_size])
    bin_size, bin_kind = struct.unpack_from("<2I", raw, 20+json_size)
    if bin_kind != 0x004E4942:
        raise ValueError("GLB has no BIN chunk")
    data = bytearray(raw[28+json_size:28+json_size+bin_size])
    p = next(m for m in doc["meshes"] if m["name"] == "Body")["primitives"][0]
    a = doc["accessors"]
    v = doc["bufferViews"]
    def offset(index, expected_type, stride):
        acc = a[index]
        view = v[acc["bufferView"]]
        if acc["componentType"] != expected_type or view.get("byteStride",stride)!=stride:
            raise ValueError("Unexpected player mesh format")
        return view.get("byteOffset",0)+acc.get("byteOffset",0)
    pos = offset(p["attributes"]["POSITION"],5126,12)
    nor = offset(p["attributes"]["NORMAL"],5126,12)
    joints = offset(p["attributes"]["JOINTS_0"],5121,4)
    weights = offset(p["attributes"]["WEIGHTS_0"],5126,16)
    indices = offset(p["indices"],5123,2)
    n = a[p["attributes"]["POSITION"]]["count"]
    names = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
    points = [list(struct.unpack_from("<3f",data,pos+12*i)) for i in range(n)]
    old = [p[:] for p in points]
    masks = []
    for i, (x,y,z) in enumerate(old):
        side = "L" if x>=0 else "R"
        sign = 1 if x>=0 else -1
        js = struct.unpack_from("<4B",data,joints+4*i)
        ws = struct.unpack_from("<4f",data,weights+16*i)
        own = sum(w for j,w in zip(js,ws) if names[j] in {
            "UpperArm_"+side,"Forearm_"+side,"Hand_"+side})
        mask = smooth(.52,.92,own)*smooth(.225,.318,abs(x))
        envelope = smooth(.595,.731,y)*(1-smooth(.974,1.107,y))
        elbow = gauss((y-.852)/.072)
        ratio = (1+mask*(.26*envelope+.065*elbow))/(1+mask*(.59*envelope+.15*elbow))
        cx = center(y,.386,.319,.208)+.057*gauss((y-.967)/.106)
        cz = -center(y,-.013,.012,.006)
        lateral = abs(x)-cx
        points[i][0] = sign*(cx+lateral*ratio if lateral>=0 else abs(x)+min(.007,-lateral*(1-ratio)*.22))
        points[i][2] = cz+(z-cz)*ratio
        masks.append(mask*smooth(.69,.75,y)*(1-smooth(1.02,1.13,y)))
    triangles = [struct.unpack_from("<3H",data,indices+6*i)
                 for i in range(a[p["indices"]]["count"]//3)]
    neighbors = [set() for _ in points]
    for i,j,k in triangles:
        neighbors[i].update((j,k))
        neighbors[j].update((i,k))
        neighbors[k].update((i,j))
    for _ in range(3):
        out = [p[:] for p in points]
        for i, ns in enumerate(neighbors):
            if masks[i]<.02 or not ns:
                continue
            for d in range(3):
                mean = sum(points[j][d] for j in ns)/len(ns)
                out[i][d] += .22*masks[i]*(mean-points[i][d])
        points = out
    # Cap every adjustment to protect the shape and preserve the wrist/claw anchors.
    for i, (pnt, original) in enumerate(zip(points,old)):
        move = math.dist(pnt,original)
        if move>.045:
            points[i] = [o+(p-o)*(.045/move) for p,o in zip(pnt,original)]
    moves = [math.dist(p,q) for p,q in zip(points,old)]
    if not any(m>.0001 for m in moves):
        raise ValueError("No arm vertices corrected")
    normals = [[0.,0.,0.] for _ in points]
    for i,j,k in triangles:
        u = [points[j][d]-points[i][d] for d in range(3)]
        w = [points[k][d]-points[i][d] for d in range(3)]
        cross = [u[1]*w[2]-u[2]*w[1],u[2]*w[0]-u[0]*w[2],u[0]*w[1]-u[1]*w[0]]
        for q in (i,j,k):
            for d in range(3):
                normals[q][d] += cross[d]
    for i, pnt in enumerate(points):
        struct.pack_into("<3f",data,pos+12*i,*pnt)
        if moves[i]<=.00001 and not any(moves[j]>.00001 for j in neighbors[i]):
            continue
        norm = normals[i]
        length = math.hypot(*norm)
        if length>1e-10:
            original = struct.unpack_from("<3f",data,nor+12*i)
            sign = 1 if sum(x*y for x,y in zip(norm,original))>=0 else -1
            struct.pack_into("<3f",data,nor+12*i,*(sign*x/length for x in norm))
    stored = [struct.unpack_from("<3f",data,pos+12*i) for i in range(n)]
    a[p["attributes"]["POSITION"]]["min"] = [min(q[d] for q in stored) for d in range(3)]
    a[p["attributes"]["POSITION"]]["max"] = [max(q[d] for q in stored) for d in range(3)]
    doc.setdefault("extras",{})["foundry_arm_cleanup"] = 1
    encoded = json.dumps(doc,separators=(",",":"),ensure_ascii=True).encode()
    encoded += b" "*(-len(encoded)%4)
    output = struct.pack("<5I",magic,version,28+len(encoded)+len(data),len(encoded),kind)
    output += encoded+struct.pack("<2I",len(data),bin_kind)+data
    path.write_bytes(output)
    print(f"Arm cleanup: {sum(m>.0001 for m in moves)} vertices, max {max(moves):.4f} m; rig and clips unchanged")


if __name__ == "__main__":
    repair(Path(sys.argv[1]))
