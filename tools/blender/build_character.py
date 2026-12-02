"""Generate editable, skinned characters and original in-place animation clips.

Run from any directory with blender --background --python tools/blender/build_character.py.
Blender coordinates are +Z up and -Y forward. Measurements are in metres.
"""
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).parent))
from math import cos, sin, pi, sqrt
from mathutils import Vector
import bpy

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/characters"
OUT.mkdir(parents=True, exist_ok=True)
SOURCES = ROOT / "tools/blender/sources"
SOURCES.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
bpy.context.scene.render.fps = 60

def activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

def material(name, color, roughness=.55, metal=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metal
    return mat

rubber = material("Porcelain rubber", (.79, .805, .835))
rust = material("Oxide red rubber", (.43, .087, .069))
ink = material("Warm charcoal", (.011, .009, .012), .65)
eye = material("Ivory eye", (.98, .98, .97), .48)
steel = material("Satin silver", (.67, .74, .82), .24, .86)

def mesh(name, vs, fs, mat=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vs, [], fs)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    if mat:
        data.materials.append(mat)
    for poly in data.polygons:
        poly.use_smooth = True
    return obj

specs = {}
def bone(name, a, b, parent=None, deform=True):
    specs[name] = (Vector(a),Vector(b),parent,deform)

bone("Root",(0,0,0),(0,0,.24),deform=False)
bone("Pelvis",(0,.02,.61),(0,.02,.77),"Root")
bone("SpineLower",(0,.02,.77),(0,.014,.90),"Pelvis")
bone("SpineUpper",(0,.014,.90),(0,.01,1.01),"SpineLower")
bone("Chest",(0,.01,1.01),(0,.008,1.139),"SpineUpper")
bone("Neck",(0,.008,1.139),(0,0,1.238),"Chest")
bone("Head",(0,0,1.238),(0,0,1.65),"Neck")
for side,s in [("L",1),("R",-1)]:
    shoulder=(.208*s,.006,1.084)
    elbow=(.319*s,.012,.862)
    wrist=(.386*s,-.013,.692)
    fist=(.405*s,-.025,.616)
    hip=(.126*s,.018,.61)
    knee=(.172*s,-.003,.329)
    ankle=(.197*s,.02,.091)
    toe=(.199*s,-.096,.051)
    bone("Clavicle_"+side,(.038*s,.009,1.093),shoulder,"Chest")
    bone("UpperArm_"+side,shoulder,elbow,"Clavicle_"+side)
    bone("Forearm_"+side,elbow,wrist,"UpperArm_"+side)
    bone("Hand_"+side,wrist,fist,"Forearm_"+side)
    bone("Thigh_"+side,hip,knee,"Pelvis")
    bone("Shin_"+side,knee,ankle,"Thigh_"+side)
    bone("Foot_"+side,ankle,toe,"Shin_"+side)
    for i in (0,1):
        p = Vector((s*(.383+i*.042),-.052,.555))
        bone(f"Claw{i+1}_{side}",p,p+Vector((0,-.015,-.17)),"Hand_"+side,False)

# Polygonize outside Blender so its embedded Python does not need SciPy wheels.
import os
import subprocess
import tempfile
with tempfile.TemporaryDirectory() as temp_dir:
    surface_file = Path(temp_dir) / "skin.obj"
    subprocess.run([os.environ.get("ALPHA_PYTHON","python3"),str(Path(__file__).with_name("surface_field.py")),
                    str(surface_file)],check=True)
    verts,polys=[],[]
    with surface_file.open() as stream:
        for line in stream:
            kind,*fields=line.split()
            if kind=="v":
                verts.append(tuple(map(float,fields)))
            elif kind=="f":
                polys.append(tuple(int(field)-1 for field in fields))
    body=mesh("Body",verts,polys)
activate(body)
import bmesh
topology=bmesh.new()
topology.from_mesh(body.data)
bmesh.ops.recalc_face_normals(topology,faces=list(topology.faces))
topology.to_mesh(body.data)
topology.free()

for name,kind,values in [
    ("Relax junctions","SMOOTH",{"factor":.74,"iterations":5}),
    ("Runtime triangle budget","DECIMATE",{"ratio":.135}),
]:
    mod=body.modifiers.new(name,kind)
    for key,value in values.items():
        setattr(mod,key,value)
    bpy.ops.object.modifier_apply(modifier=mod.name)
for poly in body.data.polygons:
    poly.use_smooth=True
body.data.materials.append(rubber)

arm = bpy.data.armatures.new("Cartoon humanoid")
rig = bpy.data.objects.new("Rig",arm)
bpy.context.collection.objects.link(rig)
activate(rig)
rig.show_in_front = True
arm.display_type = "OCTAHEDRAL"
bpy.ops.object.mode_set(mode="EDIT")
for name,(a,b,parent,deform) in specs.items():
    eb=arm.edit_bones.new(name)
    eb.head,eb.tail,eb.use_deform=a,b,deform
    if parent:
        eb.parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode="OBJECT")

def skin(obj, fixed=None, refine=False):
    obj.parent=rig
    mod=obj.modifiers.get("Preserve joint volume")
    if mod is None:
        mod=obj.modifiers.new("Preserve joint volume","ARMATURE")
        mod.object=rig
        mod.use_deform_preserve_volume=True
    obj.vertex_groups.clear()
    groups={name:obj.vertex_groups.new(name=name) for name,(_,_,_,d) in specs.items() if d}
    if fixed:
        groups[fixed].add(list(range(len(obj.data.vertices))),1,"REPLACE")
        return
    import numpy as np
    from skin_weights import point_weights, refine_arms
    names = list(groups)
    positions = np.array([vertex.co[:] for vertex in obj.data.vertices])
    edges = np.array([edge.vertices[:] for edge in obj.data.edges])
    weights = point_weights(positions, edges, specs, names)
    if refine:
        refine_arms(positions, weights, specs, names)
        obj.data.vertices.foreach_set("co", positions.ravel())
        obj.data.update()
    top=np.argsort(weights,axis=1)[:,-4:]
    for v in obj.data.vertices:
        channels=top[v.index]
        total=sum(weights[v.index,i] for i in channels)
        for i in channels:
            w=weights[v.index,i]/total
            if w>.0001:
                groups[names[i]].add([v.index],w,"REPLACE")
body_rest=[vertex.co.copy() for vertex in body.data.vertices]
skin(body, refine=True)

def surface(x,z,offset):
    depth=.244*sqrt(max(.02,1-(x/.268)**2-((z-1.455)/.261)**2))
    return (x,-depth-offset,z)

def patch(name, points, mat, offset):
    center = (sum(x for x,z in points)/len(points),sum(z for x,z in points)/len(points))
    vs=[surface(*center,offset)]
    for step in (1/3,2/3,1):
        vs.extend(surface(center[0]+(x-center[0])*step,center[1]+(z-center[1])*step,offset) for x,z in points)
    n=len(points)
    fs=[(0,1+i,1+(i+1)%n) for i in range(n)]
    for k in range(2):
        for i in range(n):
            a,b=1+k*n+i,1+k*n+(i+1)%n
            fs.append((a,a+n,b+n,b))
    obj=mesh(name,vs,fs,mat)
    for poly in obj.data.polygons:
        if poly.normal.y>0:
            poly.flip()
    skin(obj,"Head")
    return obj

def eye_outline(neutral):
    if neutral:
        return [(.104+.059*cos(i*pi/16),1.436+.038*sin(i*pi/16)) for i in range(32)]
    inner=Vector((.034,1.426))
    outer=Vector((.194,1.511))
    points=[]
    for a,b,c in [(inner,Vector((.13,1.47)),outer),
                  (outer,Vector((.191,1.322)),inner)]:
        for i in range(16):
            t=i/16
            p=(1-t)**2*a+2*t*(1-t)*b+t*t*c
            points.append(tuple(p))
    return points

def face(neutral):
    result=[]
    outline=eye_outline(neutral)
    for sign,side in [(1,"L"),(-1,"R")]:
        result.append(patch("Outline_"+side,[(sign*x,z) for x,z in outline],ink,.010))
        cx=sum(x for x,z in outline)/len(outline)
        cz=sum(z for x,z in outline)/len(outline)
        result.append(patch("Eye_"+side,[(sign*(cx+(x-cx)*.78),cz+(z-cz)*.71) for x,z in outline],eye,.013))
    line=[]
    for i in range(17):
        x=(i-8)*.0046
        line.append((x,1.346-(0 if neutral else 7*x*x)))
    result.append(patch("Mouth",line+[(x,z-.005) for x,z in reversed(line)],ink,.011))
    # Keep separate skin and facial surfaces, but batch all dark and all pale art.
    batches=[]
    for asset,indices in (("Eye whites",(1,3)),("Face contours",(0,2,4))):
        activate(result[indices[0]])
        for i in indices[1:]:
            result[i].select_set(True)
        bpy.ops.object.join()
        obj=bpy.context.object
        obj.name=asset
        batches.append(obj)
    return batches

hero_face=face(False)

def claw():
    # Coordinates of the exported glTF blade are +Y along the edge, with a swept +Z tip.
    vs,fs=[],[]
    for i in range(13):
        t=i/12
        w=.019*(1-.95*t**1.8)
        d=.010*(1-.93*t)
        p=Vector((0,-.031*t*t,.244*t))
        for x,y in [(-w,0),(-w*.54,-d),(w*.42,-d*.69),(w,0),(w*.25,d*.70),(-w*.55,d)]:
            vs.append(tuple(p+Vector((x,y,0))))
    for j in range(12):
        for i in range(6):
            a,b=j*6+i,j*6+(i+1)%6
            fs.append((a,b,b+6,a+6))
    fs.extend([tuple(reversed(range(6))),tuple(range(72,78))])
    return mesh("Claw blade",vs,fs,steel)

blade=claw()
activate(blade)
bpy.ops.export_scene.gltf(filepath=str(OUT/"claw.glb"),use_selection=True)
bpy.data.objects.remove(blade,do_unlink=True)

def edit_blades():
    blades=[]
    for name in specs:
        if not name.startswith("Claw"):
            continue
        obj=claw()
        obj.name=name+"_preview"
        obj.parent=rig
        obj.parent_type="BONE"
        obj.parent_bone=name
        # A bone parent starts at the tail. Convert the authored blade axis to local +Y.
        obj.location.y=-(specs[name][1]-specs[name][0]).length
        obj.rotation_euler.x=-pi/2
        blades.append(obj)
    return blades

if __name__ == "__main__":
    from motions import author
    author(rig,specs)
    activate(rig)
    for obj in [body,*hero_face]:
        obj.select_set(True)
    options=dict(use_selection=True,export_animations=True,export_animation_mode="NLA_TRACKS",
                 export_force_sampling=True,export_frame_range=False,export_all_influences=False)
    bpy.ops.export_scene.gltf(filepath=str(OUT/"player.glb"),**options)
    blades=edit_blades()
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES/"player.blend"))
    for obj in [*hero_face,*blades]:
        bpy.data.objects.remove(obj,do_unlink=True)
    for vertex, position in zip(body.data.vertices,body_rest):
        vertex.co=position
    body.data.update()
    body.data.materials[0]=rust
    activate(body)
    decimate=body.modifiers.new("Enemy triangle budget","DECIMATE")
    decimate.ratio=.51
    bpy.ops.object.modifier_move_up(modifier=decimate.name)
    bpy.ops.object.modifier_apply(modifier=decimate.name)
    skin(body)
    enemy_face=face(True)
    for track in list(rig.animation_data.nla_tracks):
        if not track.name.startswith(("idle","hit","stumble","fall","ragdoll","get_up")):
            rig.animation_data.nla_tracks.remove(track)
    activate(rig)
    for obj in [body,*enemy_face]:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/"enemy.glb"),**options)
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES/"enemy.blend"))
    from edit_controls import install
    for source in ("enemy","player"):
        bpy.ops.wm.open_mainfile(filepath=str(SOURCES/(source+".blend")))
        install(bpy.data.objects["Rig"])
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES/(source+".blend")))
