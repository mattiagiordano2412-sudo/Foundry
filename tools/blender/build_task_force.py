"""Export Task Force armor modules in the shared enemy rig's rest space."""
from pathlib import Path
from math import radians
import bpy

ROOT = Path(__file__).resolve().parents[2] / "assets" / "characters"


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def material(name, color, roughness, metallic=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return mat


def place(xyz):
    x, y, z = xyz
    return x, -z, y


def finish(mat):
    obj = bpy.context.object
    obj.data.materials.append(mat)
    return obj


def box(at, size, corner, mat, roll=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=place(at), rotation=(0, radians(roll), 0))
    x, y, z = size
    bpy.context.object.scale = (x, z, y)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj = finish(mat)
    bevel = obj.modifiers.new("Rounded molded edges", "BEVEL")
    bevel.width = corner
    bevel.segments = 3
    normal = obj.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    normal.keep_sharp = True
    for modifier in [bevel, normal]:
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    return obj


def sphere(at, radius, mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=place(at))
    x, y, z = radius
    bpy.context.object.scale = (x, z, y)
    obj = finish(mat)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


def group(name, pieces):
    bpy.ops.object.select_all(action="DESELECT")
    for piece in pieces:
        piece.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    bpy.ops.object.join()
    pieces[0].name = name


def export(name):
    bpy.ops.export_scene.gltf(filepath=str(ROOT / name), export_apply=True)


def crest(x, y, z, scale, facing=1):
    return [
        box((x, y, z), (.16*scale, .095*scale, .026), .012, ink),
        box((x-.023*scale, y, z+.018*facing), (.035*scale, .062*scale, .012), .005, red, -12),
        box((x+.015*scale, y, z+.018*facing), (.018*scale, .046*scale, .012), .004, amber, -12),
        box((x+.040*scale, y, z+.018*facing), (.012*scale, .034*scale, .012), .004, amber, -12),
    ]


clear()
ink = material("Anthracite polymer", (.035, .043, .055), .61)
helmet = material("Graphite shell", (.079, .095, .125), .46)
glass = material("Smoked visor", (.105, .159, .218), .26, .37)
glass.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value = .66
glass.surface_render_method = "BLENDED"
olive = material("Olive armor", (.224, .253, .118), .70)
webbing = material("Olive webbing", (.139, .154, .078), .78)
steel = material("Brushed grey alloy", (.24, .26, .28), .38, .52)
red = material("Task Force vermilion", (.68, .104, .054), .52)
amber = material("Signal ivory", (.93, .73, .40), .54)
glove = material("Grey gloves", (.36, .37, .39), .82)

group("Head", [
    sphere((0, 1.632, -.032), (.278, .176, .251), helmet),
    sphere((0, 1.661, .104), (.269, .116, .190), glass),
    sphere((0, 1.332, .082), (.230, .090, .182), ink),
    sphere((-.251, 1.548, .022), (.047, .064, .071), ink),
    sphere((.251, 1.548, .022), (.047, .064, .071), ink),
    sphere((-.277, 1.548, .029), (.028, .037, .044), steel),
    sphere((.277, 1.548, .029), (.028, .037, .044), steel),
    box((.079, 1.690, .282), (.040, .074, .018), .006, red, 12),
    box((-.220, 1.353, .195), (.051, .028, .091), .012, helmet, -12),
])
group("Chest", [
    box((0, .978, .166), (.374, .279, .115), .053, olive),
    box((0, .981, -.165), (.345, .256, .110), .047, webbing),
    box((-.168, 1.085, .119), (.072, .243, .095), .02, webbing, 23),
    box((.168, 1.085, .119), (.072, .243, .095), .02, webbing, -23),
    box((0, .899, .218), (.323, .066, .068), .014, ink),
    box((-.104, .899, .258), (.084, .052, .023), .008, webbing),
    box((.104, .899, .258), (.084, .052, .023), .008, webbing),
    box((-.153, 1.126, .141), (.064, .039, .100), .009, ink, 19),
    box((.153, 1.126, .141), (.064, .039, .100), .009, ink, -19),
    *crest(0, 1.006, .229, 1),
    *crest(0, 1.014, -.226, 1.22, -1),
])
group("Pelvis", [
    box((0, .706, -.013), (.445, .083, .333), .036, ink),
    box((0, .706, .165), (.112, .070, .035), .014, steel),
    box((-.158, .680, .163), (.100, .111, .078), .022, webbing),
    box((.157, .680, .163), (.097, .112, .078), .022, webbing),
    box((-.228, .639, -.009), (.105, .198, .113), .025, ink),
])
for side, sign in [("L", 1), ("R", -1)]:
    group("Shoulder_" + side, [
        sphere((.244*sign, 1.057, -.004), (.130, .135, .134), olive),
    ])
    group("Mobile_" + side, [
        sphere((.234*sign, 1.067, -.008), (.112, .108, .117), webbing),
        box((.239*sign, 1.090, .108), (.053, .025, .017), .006, amber, -14*sign),
    ])
    group("Heavy_" + side, [
        sphere((.277*sign, 1.067, -.003), (.170, .149, .156), olive),
        box((.304*sign, 1.079, .100), (.146, .109, .084), .026, helmet, -14*sign),
        box((.332*sign, 1.094, .145), (.047, .029, .015), .006, red, -14*sign),
    ])
    group("Glove_" + side, [
        sphere((.408*sign, .615, .026), (.088, .102, .086), glove),
    ])
    group("Knee_" + side, [
        box((.169*sign, .338, .108), (.143, .126, .068), .029, webbing),
    ])
export("task_force_gear.glb")

clear()
group("Task Force Pulse Pistol", [
    box((0, .055, .100), (.119, .108, .237), .022, helmet),
    box((0, -.030, .018), (.086, .147, .111), .026, ink),
    box((0, -.109, .019), (.099, .032, .113), .012, olive),
    box((0, .053, .225), (.113, .100, .054), .016, olive),
    box((0, .053, .254), (.054, .045, .011), .005, amber),
    box((0, .113, .128), (.062, .021, .130), .009, ink),
    box((-.063, .056, .114), (.014, .029, .073), .006, red),
    box((.063, .056, .114), (.014, .029, .073), .006, red),
])
export("task_force_pistol.glb")
