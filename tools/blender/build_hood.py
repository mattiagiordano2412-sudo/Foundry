"""Build the two Hood blocks (metres, +Y from Pine Creek). Run with Blender -b."""

from pathlib import Path
import math
import random

import bpy
from mathutils import Quaternion, Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'tools/blender/sources'
EXPORT = ROOT / 'assets/environment/hood'
EXPORT.mkdir(parents=True, exist_ok=True)

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
for collection in list(bpy.data.collections):
    bpy.data.collections.remove(collection)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
rng = random.Random(64593)


def linear(byte):
    v = byte / 255
    return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4


def material(name, color, roughness=.79, emission=0):
    rgb = tuple(linear(int(color[i:i + 2], 16)) for i in (0, 2, 4))
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = mat.diffuse_color
    shader.inputs['Roughness'].default_value = roughness
    shader.inputs['Emission Color'].default_value = mat.diffuse_color
    shader.inputs['Emission Strength'].default_value = emission
    return mat


def texture(mat, tile, repeat):
    atlas = bpy.data.images.load(str(SOURCES / 'hood_texture_atlas.png'), check_existing=True)
    w, h = atlas.size
    n = min(w, h) // 2
    pixels = list(atlas.pixels)
    col, row = tile
    img = bpy.data.images.new(mat.name, n - 8, n - 8)
    data = []
    for y in range(row * n + 4, (row + 1) * n - 4):
        start = (y * w + col * n + 4) * 4
        data.extend(pixels[start:start + (n - 8) * 4])
    img.pixels.foreach_set(data)
    img.pack()
    node = mat.node_tree.nodes.new('ShaderNodeTexImage')
    node.image = img
    node.extension = 'REPEAT' if repeat else 'CLIP'
    mat.node_tree.links.new(node.outputs['Color'], mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
    return mat


brick = [texture(material(name, color), tile, True) for name, color, tile in [
    ('Terracotta brick', 'af5a42', (0, 1)), ('Garden brick', '687f56', (1, 1)),
    ('Rose brick', 'bc877c', (0, 0))]]
mural = texture(material('Pigeon mural / ImageGen', '347d90'), (1, 0), False)
stone = material('Chamfered sandstone', 'c9b5a1')
light_stone = material('Limestone coping', 'ebd3bb')
aggregate = material('Pavement joints', 'a29485')
concrete = [material(f'Paving {i}', col) for i, col in enumerate(['c3b9ab', 'c9bdb0', 'bfb1a5'])]
road = material('Urban asphalt', '4b4d57')
patch = material('Repaired asphalt', '53545c')
rear = material('Alley asphalt', '777b75')
roof = material('Roof bitumen', '444a4a')
shadow = material('Deep window recess', '303538')
metal = material('Ironwork', '323c48', .55)
fence = material('Zinc wire', 'a5a9a4', .59)
glass = [material(f'Window {i}', c, .29) for i, c in enumerate(['586d88','758ca5','8b969a','b79e75'])]
shop_glass = material('Lit shop interior', '4b4c55')
white = material('Warm road paint', 'efe3ca')
line_yellow = material('Amber road paint', 'f2be63')
teal = material('Painted jade', '2b8780')
orange = material('Tangerine enamel', 'ed7c44')
red = material('Painted red', 'c74455')
sea = material('Painted turquoise', '5dccc1')
plum = material('Painted indigo', '605a9c')
marigold = material('Painted gold', 'f6c950')
wood = material('Varnished wood', 'a96546')
bark = material('Utility pole cedar', '98603e')
leaf = [material(f'Canopy {i}', col) for i, col in enumerate(['69834e','819b57','a6b765','517a60'])]
lawn = material('Verges and planting beds', '778c58')
rubber = material('Tire rubber', '222530')
chrome = material('Hubcap', 'b8bbb5', .37)
light = material('Warm lit panels', 'ffe0a2', .43, .56)
backlight = material('Tail light', 'e55e51', .46)
court = material('Court blue', '3b8797')
key = material('Court terracotta', 'd67b60')
court_skirt = material('Court jade', '638879')


def group(name):
    collection = bpy.data.collections.new(name)
    scene.collection.children.link(collection)
    return collection


def mesh(name, verts, faces, mat, *, uv=None, bevel=0, smooth=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    ob = bpy.data.objects.new(name, data)
    active.objects.link(ob)
    data.materials.append(mat)
    if uv is not None:
        layer = data.uv_layers.new()
        for poly in data.polygons:
            for i, loop in enumerate(poly.loop_indices):
                layer.data[loop].uv = uv(poly, data.vertices[data.loops[loop].vertex_index].co, i)
    if smooth:
        for poly in data.polygons:
            poly.use_smooth = True
    if bevel:
        edges = ob.modifiers.new('Soft edges', 'BEVEL')
        edges.width = bevel
        edges.segments = 2
        edges.harden_normals = True
    return ob


BOX = ((0,3,2,1), (4,5,6,7), (0,1,5,4), (1,2,6,5), (2,3,7,6), (3,0,4,7))


def box(name, p, size, mat, soft=0, brick_uv=False):
    x, y, z = (v * .5 for v in size)
    verts = [(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),
             (-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)]
    def uv(poly, v, _i):
        if abs(poly.normal.x) > .5:
            return ((v.y + p[1]) / 3.2, (v.z + p[2]) / 3.2)
        return ((v.x + p[0]) / 3.2, (v.z + p[2]) / 3.2)
    ob = mesh(name, verts, BOX, mat, uv=uv if brick_uv else None, bevel=soft)
    ob.location = p
    return ob


def plane(name, verts, mat, uv=None):
    return mesh(name, verts, [tuple(range(len(verts)))], mat, uv=uv)


def bar(name, a, b, width, mat, soft=0):
    start, end = Vector(a), Vector(b)
    axis = end - start
    ob = box(name, (start + end) / 2, (width, width, axis.length), mat, soft)
    ob.rotation_euler = axis.to_track_quat('Z', 'Y').to_euler()
    return ob


def tube(name, points, width, mat):
    data = bpy.data.curves.new(name, 'CURVE')
    data.dimensions = '3D'
    data.bevel_depth = width
    data.bevel_resolution = 0
    data.resolution_u = 1
    spline = data.splines.new('POLY')
    spline.points.add(len(points)-1)
    for pt, xyz in zip(spline.points, points):
        pt.co = (*xyz, 1)
    ob = bpy.data.objects.new(name, data)
    active.objects.link(ob)
    data.materials.append(mat)
    return ob


def oval(name, p, radius, depth, mat, axis='Z', steps=12):
    verts = []
    for altitude in (-depth/2, depth/2):
        for i in range(steps):
            a = i * math.tau / steps
            x, y = math.cos(a) * radius, math.sin(a) * radius
            verts.append((altitude, x, y) if axis == 'X' else (x, y, altitude))
    faces = [tuple(reversed(range(steps))), tuple(range(steps, steps*2))]
    faces += [(i,(i+1)%steps,(i+1)%steps+steps,i+steps) for i in range(steps)]
    ob = mesh(name, verts, faces, mat, bevel=.015)
    ob.location = p
    return ob


def text(name, copy, p, height, mat, facing):
    data = bpy.data.curves.new(name, 'FONT')
    data.body = copy
    data.align_x = 'CENTER'
    data.align_y = 'CENTER'
    data.size = height
    data.extrude = .003
    data.resolution_u = 3
    data.materials.append(mat)
    ob = bpy.data.objects.new(name, data)
    active.objects.link(ob)
    ob.location = p
    q = Quaternion((0,0,1), facing)
    ob.rotation_euler = (q @ Quaternion((1,0,0), math.pi/2)).to_euler()
    return ob


# Collision geometry stays editable with the art and imports as static Godot shapes.
colliders = []


def solid(name, p, size):
    colliders.append(box(name, p, size, shadow))


def curb(side, y0, y1):
    # The visible concrete rises 12 cm. Its broad sloped toe also supports the capsule.
    profile = [(4.78,.008),(5.09,.125),(7.05,.125),(7.32,.008)]
    left = [(side*x,y0,z) for x,z in profile]
    right = [(side*x,y1,z) for x,z in profile]
    verts = left + right
    quads = [(i,i+1,i+5,i+4) for i in range(3)]
    if side < 0:
        quads = [tuple(reversed(q)) for q in quads]
    colliders.append(mesh('Walkable curb profile', verts, quads, aggregate))
    mesh('Curb continuous edge', verts, quads, aggregate)
    for i in range(math.ceil((y1-y0)/1.52)):
        low = y0+i*1.52+.014
        high = min(y1,y0+(i+1)*1.52)-.014
        for x in (5.55,6.53):
            box('Sidewalk slab', (side*x,(low+high)*.5,.117),(.95,high-low,.027),rng.choice(concrete),.011)


def crossing(y):
    for i in range(-4, 5):
        box('Crosswalk stripe',(-.02+i*.94,y,.022),(.51,1.66,.012),white,.004)


def street():
    box('District ground', (0,34.9,-.22),(57,70,.435),lawn)
    plane('Continuous asphalt', [(-3.64,-.10,.012),(3.64,-.10,.012),(4.78,7,.012),
        (4.78,69,.012),(-4.78,69,.012),(-4.78,7,.012)],road)
    for y0,y1 in [(8.2,34.3),(39.2,58.4),(62.2,68.6)]:
        for side in (-1,1):
            curb(side,y0,y1)
    for y0,y1 in [(5.4,8.2),(34.3,39.2),(58.4,62.2)]:
        box('Paved side street', (12.6,(y0+y1)/2,.002),(16.0,y1-y0,.023),road)
    box('Calm alley running behind both blocks', (18.35,34.8,.002),(5.25,56.5,.023),rear)
    for y in [10,14,18,22,26,30,42,46,50,54,65]:
        box('Broken lane divider', (0,y,.020),(.11,1.56,.012),white,.003)
    for y in [7.05,36.85,60.25]:
        crossing(y)
    for side in (-1,1):
        for y in [13,26,46,56]:
            x = side*4.65
            box('Storm drain', (x,y,.026),(.25,.68,.03),metal,.019)
            for d in range(-3,4):
                box('Drain slot', (x,y+d*.085,.042),(.18,.037,.008),shadow)
    for x,y,w,d in [(-2.9,14.4,1.52,2.4),(2.2,32.1,1.49,2.1),(-1.8,43.2,2.65,1.89)]:
        box('Subtle pavement repair',(x,y,.013),(w,d,.01),patch,.034)
    for y in [15,32.4,45,56.5]:
        oval('Utility access', (1.1,y,.023),.32,.025,metal,steps=16)
    for y in [11,27,42,53]:
        for offset in (-2.0,2.0):
            box('Parking bay corner',(3.53,y+offset,.018),(2.0,.07,.009),white)
    for side in (-1,1):
        solid('Closed district boundary',(side*25.8,35.6,2.3),(.6,69,4.6))
        solid('Closed verge',(side*16.1,.52,2.3),(19.8,.6,4.6))
    solid('Closed continuation', (0,65.19,2.4),(52.2,.26,4.8))
    for ob in active.objects:
        if ob not in colliders:
            ob['ground_art'] = True


# Window, door and storefront positions use the facade's outward direction.
def facade_piece(name, x, y, z, depth, width, h, mat, side, inset=0, soft=0):
    return box(name,(x+side*(depth/2+inset),y,z),(depth,width,h),mat,soft)


def window(x,y,z,width,height,side,shade):
    facade_piece('Brick opening',x,y,z,.045,width+.19,height+.17,shadow,side,soft=.028)
    facade_piece('Window surround',x,y,z+.035,.07,width,height,metal,side,.035,.026)
    for lift in (-.235,.235):
        facade_piece('Sash glazing',x,y,z+lift*height,.035,width-.124,height*.427,shade,side,.105,.009)
    facade_piece('Stone lintel',x,y,z+height*.56,.19,width+.25,.13,stone,side,soft=.04)
    facade_piece('Sill',x,y,z-height*.54,.24,width+.14,.105,light_stone,side,soft=.024)


def portal(x,y,side):
    facade_piece('Door surround',x,y,1.21,.17,1.37,2.21,stone,side,soft=.062)
    facade_piece('Door leaf 2.1 m',x,y,1.17,.085,1.04,2.1,teal,side,.16,.024)
    facade_piece('Transom glazing',x,y,1.77,.035,.74,.54,glass[0],side,.245,.023)
    facade_piece('Handle',x,y-.35,1.12,.09,.11,.08,chrome,side,.24,.02)


def storefront(x,y,side,title,awning):
    facade_piece('Storefront frame',x,y,1.32,.16,7.15,2.42,metal,side,soft=.04)
    for i in (-2.53,-1.02,1.07,2.54):
        facade_piece('Shop display',x,y+i,1.42,.022,1.30,1.78,shop_glass,side,.166,.03)
        for row in (.92,1.38,1.85):
            facade_piece('Display shelf',x,y+i,row-.12,.039,1.20,.048,wood,side,.187)
            for item in range(5):
                colors = [sea, orange, marigold, red, light_stone, plum]
                facade_piece('Market stock',x,y+i+(item-2)*.228,row,.038,rng.uniform(.11,.18),
                             rng.uniform(.14,.28),rng.choice(colors),side,.197,.025)
    facade_piece('Shop double door',x,y,1.25,.04,1.04,2.24,teal,side,.17,.025)
    for i in (-.24,.24):
        facade_piece('Shop door glass',x,y+i,1.52,.035,.42,1.29,glass[2],side,.212,.013)
        facade_piece('Door pull',x,y+i*.44,1.18,.06,.055,.23,chrome,side,.23,.015)
    facade_piece('Shop plinth',x,y,.29,.12,7.28,.25,stone,side,.14,.026)
    for i in range(18):
        low = y+(i-9)*.425
        high = low+.427
        inner = x+side*.13
        outer = x+side*1.14
        material = awning[i%len(awning)]
        verts = [(inner,low,3.01),(outer,low,2.63),(outer,high,2.63),(inner,high,3.01)]
        if side < 0:
            verts.reverse()
        plane('Sloped canvas stripe',verts,material)
        facade_piece('Colored valance',x,(low+high)/2,2.55,.085,.425,.24,material,side,1.101,.035)
    fascia = awning[0]
    facade_piece('Shop sign fascia',x,y,3.41,.23,7.84,.69,fascia,side,.07,.075)
    facade_piece('Fascia border',x,y,3.68,.22,7.67,.065,light_stone,side,.11,.018)
    angle = -math.pi/2 if side < 0 else math.pi/2
    text('Shop lettering',title,(x+side*.313,y,3.41),.52,white,angle)
    for i in (-2.45,2.45):
        facade_piece('Shop warm light',x,y+i,2.35,.14,.75,.10,light,side,.18,.04)


def fire_escape(x,y,base,side):
    for h in (base,base+2.55):
        facade_piece('Fire escape platform',x,y,h,1.0,2.61,.12,metal,side,.08,.033)
        for ix in range(8):
            facade_piece('Balustrade spindle',x,y+(ix-3.5)*.34,h+.48,.05,.047,.92,metal,side,1.03)
        facade_piece('Balustrade top rail',x,y,h+.94,.07,2.72,.075,metal,side,1.03,.018)
        for dy in (-1.28,1.28):
            facade_piece('End rail',x,y+dy,h+.93,1.0,.057,.063,metal,side,.09)
            bar('Platform support',(x+side*.06,y+dy,h-.59),(x+side*1.04,y+dy,h-.06),.06,metal)
    for rung in range(13):
        h = base+rung*2.55/12
        facade_piece('Stair tread',x,y+1.10+rung*.139,h,.59,.22,.07,metal,side,.46)
    for offset in (.46,1.08):
        for height in (.21,.89):
            bar('Sloping stair rail',(x+side*offset,y+1.10,base+height),
                (x+side*offset,y+2.77,base+2.55+height),.063,metal)


def building(name, x, y, depth, width, height, wall, *, shop=None, awning=(), side=-1, stairs=False, mural_bay=False):
    fx = x+side*depth/2
    back = x-side*depth/2
    box(name,(x,y,height/2),(depth,width,height),wall,.064,True)
    solid(name+' body',(x,y,height/2),(depth,width,height))
    box('Foundation showing at street', (x,y,.30),(depth+.035,width+.035,.60),stone,.043)
    box('Roof coping', (x,y,height+.026),(depth+.35,width+.36,.26),light_stone,.077)
    box('Membrane roof', (x,y,height+.19),(depth-.24,width-.22,.13),roof,.055)
    box('Roof vent', (x+.8,y+width*.24,height+.38),(.73,1.28,.44),metal,.057)
    box('Roof chimney', (x-.7,y-width*.34,height+.48),(.78,.68,.68),wall,.042,True)
    facade_piece('Upper brick band',fx,y,height-.42,.11,width+.065,.1,stone,side)
    count = max(3,int(width/2.42))
    bays = [y+(i-(count-1)/2)*width/count for i in range(count)]
    for floor in range(1,int((height-.56)/2.55)+1):
        z = floor*2.55 + 1.65
        if z+1.08 > height:
            continue
        for i, bay in enumerate(bays):
            if not mural_bay or abs(bay-y)>4.4:
                window(fx,bay,z,1.04,1.32,side,glass[(i+floor)%len(glass)])
            window(back,bay,z,.91,1.13,-side,glass[(i+2)%len(glass)])
            if i%3==0 and (not mural_bay or abs(bay-y)>4.4):
                facade_piece('Air conditioner',fx,bay+.48,z-.55,.42,.55,.31,stone,side,.04,.055)
                for line in range(4):
                    facade_piece('Cooling louver',fx,bay+.48,z-.64+line*.063,.03,.43,.018,metal,side,.45)
        for dy in (-1,1):
            for distance in (-depth*.25,depth*.23):
                for label,width_w,h,thickness,color,offset in [
                    ('Side window surround',1.23,1.39,.14,stone,0),('Side glazing',.98,1.16,.045,glass[1],.07)]:
                    box(label,(x+distance,y+dy*(width/2+offset),z),(width_w,thickness,h),color,.04)
    if shop:
        storefront(fx,y,side,shop,awning)
    else:
        portal(fx,y+width*.395 if mural_bay else y,side)
        for i in ((-.37,) if mural_bay else (-.29,.29)):
            window(fx,y+width*i,1.55,1.02,1.22,side,glass[1])
    portal(back,y,-side)
    if stairs and height>7.5:
        fire_escape(fx,y-width*.31,3.53,side)
    if side==-1:
        for offset in (-width*.40,width*.41):
            facade_piece('Alley downpipe',back,y+offset,height*.47,.15,.13,height*.94,metal,1,.046,.026)


def car(x,y,paint,turned=False):
    angle = math.pi if turned else 0
    def part(name,p,size,mat,radius=.035):
        point = Quaternion((0,0,1),angle) @ Vector(p) + Vector((x,y,0))
        ob = box(name,point,size,mat,radius)
        ob.rotation_euler.z = angle
        return ob
    part('Hatchback chassis',(0,0,.53),(1.72,3.91,.73),paint,.16)
    part('Soft side trim',(0,0,.49),(1.747,3.68,.09),rubber,.041)
    part('Cabin wraparound glass',(0,-.17,1.03),(1.53,2.12,.56),glass[0],.17)
    part('Painted car roof',(0,-.20,1.30),(1.48,1.87,.15),paint,.073)
    part('Hood',(0,1.19,.84),(1.59,1.12,.16),paint,.073)
    part('Tailgate',(0,-1.39,.85),(1.61,.65,.16),paint,.073)
    for side in (-1,1):
        part('Window pillar',(side*.74,-.20,1.09),(.09,.13,.43),paint,.03)
        part('Mirror',(side*.90,.54,1.01),(.17,.22,.12),paint,.045)
        for end in (-1,1):
            wheel_x=x+side*.79
            wheel_y=y+end*1.16
            oval('Tire',(wheel_x,wheel_y,.315),.331,.245,rubber,'X')
            oval('Wheel hub',(x+side*.916,wheel_y,.315),.193,.035,chrome,'X')
            oval('Hub center',(x+side*.939,wheel_y,.315),.079,.024,metal,'X')
        part('Headlamp',(side*.55,1.945,.66),(.39,.098,.19),light,.05)
        part('Taillamp',(side*.57,-1.945,.67),(.34,.098,.19),backlight,.046)
    for end in (-1,1):
        part('Car bumper',(0,end*1.94,.39),(1.68,.15,.17),metal,.064)
        part('License plate',(0,end*2.02,.52),(.36,.044,.14),white,.022)
    solid('Vehicle capsule obstacle',(x,y,.70),(1.85,4.04,1.42))


def post(x,y,height=6.3):
    oval('Cedar utility pole',(x,y,height/2),.135,height,bark,steps=10)
    box('Utility pole footing',(x,y,.19),(.43,.43,.38),teal,.052)
    box('Crossarm',(x,y,height-.20),(1.74,.19,.16),bark,.036)
    for shift in (-.65,0,.65):
        oval('Ceramic insulator',(x+shift,y,height-.025),.081,.19,metal,steps=8)
    solid('Utility pole collision',(x,y,1.45),(.32,.33,2.9))


def lamps(x,y,direction):
    points=[(x,y,.18),(x,y,4.45),(x+direction*.10,y,4.86),
            (x+direction*.35,y,5.17),(x+direction*.70,y,5.36),(x+direction*1.12,y,5.42)]
    tube('Curved street lamp',points,.073,metal)
    box('Lamp foot',(x,y,.29),(.34,.35,.58),teal,.069)
    box('Lamp bonnet',(x+direction*1.09,y,5.39),(.63,.39,.19),metal,.08)
    box('Lamp lens',(x+direction*1.09,y,5.30),(.49,.29,.072),light,.034)
    solid('Lamp collision',(x,y,1.2),(.26,.26,2.4))


def bench(x,y):
    for dy in (-.68,.68):
        box('Bench feet',(x+.05,y+dy,.25),(.59,.15,.37),metal,.032)
        bar('Bench riser',(x+.23,y+dy,.30),(x+.35,y+dy,.99),.06,metal)
    for i in range(3):
        box('Seat plank',(x+i*.14-.14,y,.48),(.13,1.71,.077),wood,.035)
    for i in range(3):
        box('Backrest plank',(x+.29+i*.028,y,.64+i*.14),(.067,1.72,.119),wood,.025)
    solid('Bench collision',(x+.09,y,.43),(.63,1.78,.75))


def plant(x,y,size=1):
    box('Raised street planter',(x,y,.23*size),(1.10*size,1.10*size,.44*size),stone,.10*size)
    box('Planter soil',(x,y,.46*size),(.88*size,.88*size,.06),roof,.02)
    for _ in range(5):
        dx,dy=(rng.uniform(-.35,.35)*size for _ in range(2))
        box('Planter foliage',(x+dx,y+dy,.61*size),(.39*size,.41*size,.32*size),rng.choice(leaf),.16*size)
    solid('Street planter collision',(x,y,size*.24),(1.1*size,1.1*size,.48*size))


def tree(x,y,size=1):
    oval('Street tree trunk',(x,y,1.18*size),.19*size,2.36*size,bark,steps=9)
    for dx,dy,dz,r in [(0,0,3.04,1.04),(-.58,.15,2.77,.77),(.51,.28,2.83,.77),(.12,-.49,2.70,.69),(.18,.05,3.58,.69)]:
        box('Soft street tree crown',(x+dx*size,y+dy*size,dz*size),
            (r*2*size,r*1.86*size,r*2*size),rng.choice(leaf),r*.78*size)


def bin_prop(x,y,mat=teal):
    oval('Metal street bin',(x,y,.47),.30,.72,mat)
    oval('Bin lid',(x,y,.84),.32,.105,metal)
    oval('Bin base',(x,y,.16),.32,.115,metal)
    solid('Bin collision',(x,y,.50),(.58,.58,.80))


def cable_run(x, ys):
    for y in ys:
        post(x,y)
    for a,b in zip(ys,ys[1:]):
        for shift in (-.65,0,.65):
            points=[]
            for n in range(13):
                f=n/12
                points.append((x+shift,a+(b-a)*f,6.33-.58*4*f*(1-f)))
            tube('Sagging overhead line',points,.025,shadow)


def notice(copy,x,y,color,angle=0):
    box('Wayfinding sign pole',(x,y,1.31),(.10,.10,2.62),metal,.03)
    ob=box('Wayfinding sign',(x,y,2.43),(2.64,.15,.47),color,.07)
    ob.rotation_euler.z = angle
    outward=Quaternion((0,0,1),angle) @ Vector((0,-.099,0))
    text('Wayfinding lettering',copy,Vector((x,y,2.43))+outward,.239,white,angle)
    solid('Sign post collision',(x,y,1.24),(.13,.13,2.48))


def fence_run(start, end):
    ax, ay = start
    bx, by = end
    forward = Vector((bx-ax,by-ay,0)).normalized()
    length = math.hypot(bx-ax,by-ay)
    center = ((ax+bx)/2,(ay+by)/2)
    angle = math.atan2(by-ay,bx-ax)
    wall = box('Rounded court wall',(*center,.24),(length,.23,.48),stone,.069)
    wall.rotation_euler.z = angle
    for z in (.54,2.77):
        tube('Galvanized fence rail',[(ax,ay,z),(bx,by,z)],.057,fence)
    for i in range(math.ceil(length/2.1)+1):
        p = Vector((ax,ay,0))+forward*length*i/math.ceil(length/2.1)
        oval('Fence post',(p.x,p.y,1.66),.082,2.28,fence,steps=8)
    data = bpy.data.curves.new('Woven diamonds','CURVE')
    data.dimensions = '3D'
    data.bevel_depth = .010
    data.bevel_resolution = 0
    data.materials.append(fence)
    for slope in (-1,1):
        for i in range(-10,math.ceil(length/.24)+11):
            a = i*.24
            start_z = max(0,-a*slope if slope>0 else (a-length))
            end_z = min(2.22,length-a if slope>0 else a)
            if end_z-start_z < .015:
                continue
            spline = data.splines.new('POLY')
            spline.points.add(1)
            for point,z in zip(spline.points,(start_z,end_z)):
                pos = Vector((ax,ay,0))+forward*(a+slope*z)
                point.co=(pos.x,pos.y,z+.54,1)
    ob = bpy.data.objects.new('Chain-link lattice',data)
    active.objects.link(ob)
    collision = box('Fence collision',(*center,1.41),(length,.24,2.82),shadow)
    collision.rotation_euler.z = angle
    colliders.append(collision)


def circle_points(cx,cy,z,r,steps=36,start=0,end=math.tau):
    return [(cx+r*math.cos(start+(end-start)*i/steps),cy+r*math.sin(start+(end-start)*i/steps),z)
            for i in range(steps+1)]


def hoop(x,y,facing):
    oval('Hoop padded stand',(x,y,.61),.155,1.16,teal)
    oval('Hoop upright',(x,y,1.77),.082,2.44,metal)
    bar('Cantilever',(x,y,2.57),(x,y+facing*.67,3.21),.09,metal,.027)
    board = y+facing*.66
    box('Backboard',(x,board,3.21),(1.72,.126,1.06),light_stone,.094)
    for z in (3.02,3.50):
        box('Painted backboard target',(x,board+facing*.071,z),(.64,.021,.052),red,.017)
    for dx in (-.32,.32):
        box('Painted backboard target',(x+dx,board+facing*.071,3.26),(.052,.021,.51),red,.016)
    net_y=board+facing*.30
    tube('Orange steel rim',circle_points(x,net_y,3.04,.231,24),.029,orange)
    for i in range(12):
        angle=i*math.tau/12
        for twist in (-.32,.32):
            tube('Cord net',[(x+math.cos(angle)*.217,net_y+math.sin(angle)*.217,3.025),
                            (x+math.cos(angle+twist)*.138,net_y+math.sin(angle+twist)*.138,2.69)],.010,white)
    solid('Hoop pedestal collision',(x,y,.59),(.34,.34,1.18))


def ball(x,y):
    radius = .122
    verts = [(0,0,radius)]
    for j in range(1,8):
        theta = j*math.pi/8
        for i in range(16):
            phi = i*math.tau/16
            verts.append((radius*math.sin(theta)*math.cos(phi),
                          radius*math.sin(theta)*math.sin(phi),radius*math.cos(theta)))
    verts.append((0,0,-radius))
    faces = [(0,1+i,1+(i+1)%16) for i in range(16)]
    for ring in range(6):
        for i in range(16):
            a = ring*16+1+i
            b = ring*16+1+(i+1)%16
            faces.append((a,a+16,b+16,b))
    for i in range(16):
        faces.append((len(verts)-1,97+(i+1)%16,97+i))
    ob = mesh('Basketball',verts,faces,orange,smooth=True)
    center = Vector((x,y,.177))
    ob.location = center
    for angle in (.26,1.85):
        q = Quaternion((1,1,0),angle)
        points = [center + q @ Vector((math.cos(i*math.tau/32)*radius,
                                      math.sin(i*math.tau/32)*radius,0)) for i in range(33)]
        tube('Basketball seam',points,.008,metal)


def playground():
    box('Colored court border',(-15.45,22.58,.015),(16.10,23.30,.031),court_skirt)
    box('Blue play surface',(-15.43,22.68,.041),(13.1,20.78,.022),court)
    for x in (-21.73,-9.13):
        box('Court sideline',(x,22.68,.059),(.068,20.24,.018),white)
    for y in (12.57,22.68,32.79):
        box('Court cross line',(-15.43,y,.059),(12.64,.071,.018),white)
    tube('Tip-off ring',circle_points(-15.43,22.68,.057,1.46),.036,white)
    for y,direction in [(12.62,1),(32.74,-1)]:
        key_y=y+direction*2.00
        box('Orange key',(-15.43,key_y,.057),(3.43,3.92,.018),key,.024)
        for side in (-1,1):
            box('Key boundary',(-15.43+side*1.72,key_y,.071),(.066,3.94,.014),white)
        box('Free throw line',(-15.43,y+direction*3.97,.071),(3.48,.06,.012),white)
        a=-.06 if direction>0 else math.pi-.06
        tube('Court arc',circle_points(-15.43,y+direction*1.12,.059,5.08,36,a,a+math.pi+.12),.03,white)
    for ob in active.objects:
        ob['ground_art'] = True
    hoop(-15.43,12.72,1)
    hoop(-15.43,32.64,-1)
    pairs=[((-23.45,11.50),(-6.48,11.50)),((-23.45,34.10),(-6.48,34.10)),
           ((-23.45,11.50),(-23.45,34.10)),((-6.48,11.50),(-6.48,15.78)),
           ((-6.48,18.36),(-6.48,34.10))]
    for start,end in pairs:
        fence_run(start,end)
    for y in (15.83,18.31):
        oval('Painted gate pillar',(-6.47,y,1.37),.125,2.76,teal)
    box('Open gate header',(-6.47,17.07,2.71),(.18,2.55,.11),teal,.032)
    # The access ramp follows the same curb profile as the rest of the block.
    box('Gate threshold',(-6.95,17.07,.04),(.89,2.31,.068),stone,.03)
    box('Painted entry line',(-7.14,17.07,.079),(.105,1.93,.014),marigold,.01)
    notice('CAMPO BASKET',-5.51,13.07,teal,-.24)
    text('Court name','VIA DEL CAMPO',(-7.18,13.37,.46),.25,white,math.pi/2)
    building('Court clubhouse',-25.64,23.06,4.14,16.3,6.35,brick[2],side=1,mural_bay=True)
    x=-23.54
    plane('Painted neighborhood mural',[(x,19.36,.74),(x,26.37,.74),(x,26.37,5.83),(x,19.36,5.83)],mural,
          lambda _poly,_v,i: ((0,0),(1,0),(1,1),(0,1))[i])
    for y in (17.43,29.52):
        bench(-22.45,y)
    for x,y in [(-18.9,14.4),(-12.2,29.9)]:
        for i in range(3):
            box('Faded painted speck',(x+i*.105,y+i*.11,.056),(.086,.045,.009),court_skirt,.007)
    ball(-12.4,17.9)


def alley_details():
    for y in (11,23,44,55):
        bin_prop(20.37,y,teal if y<40 else plum)
    for y in (13.5,31,42.4,54.2):
        for side in (-1,1):
            x=18.3+side*2.25
            box('Alley bollard',(x,y,.45),(.16,.18,.89),marigold,.068)
            box('Bollard reflective band',(x,y,.68),(.176,.196,.12),white,.037)
            solid('Alley bollard collision',(x,y,.45),(.17,.18,.89))
    for y in (12.8,29.8,44.9,54.7):
        box('Alley brick boundary',(23.70,y,1.32),(.62,9.0,2.64),brick[1],.049,True)
        box('Boundary coping',(23.7,y,2.65),(.84,9.1,.19),stone,.044)
    notice('VICOLO  /  CAMPO',17.40,61.76,plum,math.pi/2)
    notice('PINE CREEK',-5.46,7.77,teal,math.pi)
    notice('MINIMARKET',6.19,9.0,orange)
    for x,y in [(12.8,4.2),(6.37,32.65),(6.47,54.42),(-5.62,38.94),(-5.55,55.01),
                (21.44,32.45),(21.72,38.95),(-21.75,58.4)]:
        plant(x,y,.76 if abs(x)<7 else 1.35)
        if abs(x)>7:
            tree(x,y,.83)


def perimeter():
    # Visible, closed urban edges. Keep the boulevard exit blocked by a solid row.
    for y in (7.4,17.0,28.6,42.3,53.8,63.4):
        for side in (-1,1):
            xx=side*26.55
            if side<0 and 11<y<34:
                continue
            box('Perimeter retaining wall',(xx,y,1.43),(1.45,10.8,2.85),brick[1 if side>0 else 0],.07,True)
            box('Wall stone cap',(xx,y,2.94),(1.64,10.87,.26),stone,.062)
            tree(side*rng.uniform(27.5,30.5),y,rng.uniform(1.0,1.6))
    for x,h in [(-18,10.2),(-5,8.0),(7,8.4),(19,9.8)]:
        building('End of accessible district',x,70.8,9.5,11.6,h,brick[(int(x)+24)%3],side=1 if x<0 else -1)
        for j in (-3.1,0,3.1):
            for z in (1.55,4.42,6.96):
                box('Street-end window surround',(x+j,64.98,z),(1.26,.24,1.53),stone,.055)
                box('Street-end glass',(x+j,64.84,z),(1.03,.095,1.25),glass[1],.047)
        box('End facade', (x,65.16,4.4),(11.94,.25,8.8),brick[(int(x)+24)%3],.057,True)
        box('End facade stone course',(x,65.0,3.05),(11.9,.13,.19),stone,.037)
        box('End facade coping',(x,65.07,8.83),(12.1,.49,.28),light_stone,.055)
    for x in (-3.28,-2.16,-1.08,0,1.08,2.16,3.28):
        box('Street-end bollard',(x,62.76,.47),(.19,.21,.94),marigold,.079)
        box('Bollard reflective stripe',(x,62.76,.70),(.201,.222,.12),white,.02)
        solid('Street-end bollard collision',(x,62.76,.47),(.20,.22,.94))
    # Low masonry and trees close the two unbuilt side streets at arrival.
    for side in (-1,1):
        box('Entrance retaining wall',(side*17.67,1.28,.87),(22.8,1.55,1.74),brick[1],.065,True)
        box('Retaining coping',(side*17.67,1.28,1.80),(23.1,1.73,.24),stone,.06)
        for x in (9.5,14.8,20.4,25):
            tree(side*x,3.3,rng.uniform(.9,1.32))
    for i in range(12):
        x=rng.uniform(-33,33)
        y=rng.uniform(72,90)
        tree(x,y,rng.uniform(1.45,2.25))


active = group('01_street')
street()
cable_run(-5.37,[9.8,22.5,40.9,57.4])
for x,y,side in [(5.40,12.6,-1),(-5.35,23.2,1),(5.32,34.0,-1),(-5.46,41.6,1),(5.36,52.8,-1)]:
    lamps(x,y,side)
car(3.43,19.82,material('Parked moss hatchback','a3aa65'))
car(3.52,28.50,material('Parked coral hatchback','c85955'))
car(-3.48,48.66,material('Parked blue compact','5e8baf'),True)
car(3.52,52.15,material('Parked yellow compact','d9ab50'))

active = group('02_market_block')
building('Corner minimarket',11.35,16.74,8.4,13.55,9.19,brick[0],shop='MINIMARKET',awning=(teal,white,orange,white),stairs=True)
building('Bakery and flats',11.47,28.31,8.64,9.34,8.72,brick[2],shop='FORNO  24',awning=(plum,white,red,white),stairs=True)
bench(6.43,22.99)
bin_prop(6.76,10.12)

active = group('03_second_block')
building('Laundry and flats',11.72,43.72,9.1,8.65,7.16,brick[1],shop='LAVANDERIA',awning=(sea,teal,white))
building('Coral apartments',11.89,53.43,9.42,10.60,9.66,brick[0],stairs=True)
building('Social club',-11.84,46.94,9.15,13.32,7.03,brick[2],side=1)
building('Green apartments',-11.52,56.93,8.63,6.25,9.03,brick[1],side=1,stairs=True)
bench(-6.57,42.0)

active = group('04_basket_court')
playground()
bin_prop(-5.38,20.58,plum)

active = group('05_alley_and_edges')
alley_details()
perimeter()

for workspace in bpy.data.workspaces:
    for screen in workspace.screens:
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                view = area.spaces.active
                view.shading.color_type = 'MATERIAL'
                view.region_3d.view_location = (0, 33, 1)
                view.region_3d.view_distance = 63
                view.region_3d.view_rotation = Vector((.64,-.80,.93)).to_track_quat('Z','Y')
bpy.context.view_layer.update()

# Preserve named parts and bevels in the Blender source. Game exports use joined
# material surfaces for each section, plus one static collision mesh per section.
for ob in colliders:
    ob.name = 'Collider | '+ob.name
    ob.hide_set(True)
    ob.hide_render = True
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCES / 'hood.blend'),compress=True)

def make_batch(objects, name, baked, for_collision=False):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for source in objects:
        evaluated = source if for_collision else source.evaluated_get(depsgraph)
        data = bpy.data.meshes.new_from_object(evaluated)
        ob = bpy.data.objects.new(source.name+' export',data)
        ob.matrix_world = source.matrix_world
        baked.objects.link(ob)
        ob.select_set(True)
    bpy.context.view_layer.objects.active = next(iter(baked.objects))
    # Select only objects intended for this batch, independent of the other batch.
    part = [o for o in baked.objects if o.name.endswith(' export') or ' export.' in o.name]
    if part:
        bpy.context.view_layer.objects.active = part[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.select_set(False)
    return ob

for collection in list(scene.collection.children):
    bpy.ops.object.select_all(action='DESELECT')
    baked = group('Temporary export')
    art = make_batch([ob for ob in collection.objects if ob not in colliders and not ob.get('ground_art')],
                     collection.name,baked)
    ground = [ob for ob in collection.objects if ob.get('ground_art')]
    flat = make_batch(ground,collection.name+'NoShadow',baked) if ground else None
    solids = [ob for ob in collection.objects if ob in colliders]
    collision = make_batch(solids,collection.name+'-colonly',baked,True) if solids else None
    art.select_set(True)
    if flat:
        flat.select_set(True)
    if collision:
        collision.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(EXPORT / (collection.name+'.glb')),
                              export_format='GLB', use_selection=True, export_animations=False)
    for ob in list(baked.objects):
        bpy.data.objects.remove(ob,do_unlink=True)
    bpy.data.collections.remove(baked)
