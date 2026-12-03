"""Build the Alpha Sandbox fleet in metres, Blender forward along -Y."""

from pathlib import Path
from math import cos, exp, sin, sqrt, pi
import json
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
EXPORT = ROOT / 'assets/vehicles'
PAINT = HERE / 'sources/vehicles/paint'
sys.path.insert(0,str(HERE/'vehicle_pipeline'))
from paintable import panel, material_for, IDS
from colors import PAINT as BODY_COLORS

# Width, length, roof height, tire radius, tire width, front and rear axle
# offsets, profile samples, glasshouse stations, and physical trim family.
DESIGNS = [
 (1.84,3.98,1.88,.343,.215,-.287,.292,[.93,.99,1.055,1.09,1.01,1.045,1.015,.965],[-.237,-.161,.051,.103],'pickup'),
 (1.79,3.32,1.87,.393,.235,-.294,.282,[.97,1.012,1.056,1.098,1.07,1.085,1.064,1.038],[-.218,-.148,.395,.469],'trail'),
 (1.77,4.34,1.58,.304,.19,-.295,.277,[.741,.786,.846,.915,.92,.905,.885,.857],[-.26,-.102,.354,.466],'wagon'),
 (1.92,3.91,1.99,.357,.22,-.281,.276,[1.015,1.068,1.104,1.155,1.165,1.15,1.133,1.084],[-.245,-.151,.334,.458],'suv'),
 (1.99,4.35,2.15,.345,.225,-.318,.275,[.907,1.049,1.099,1.124,1.126,1.128,1.12,1.09],[-.407,-.300,.444,.487],'workvan'),
 (1.61,3.21,1.49,.284,.173,-.287,.278,[.666,.739,.804,.861,.859,.847,.831,.789],[-.27,-.095,.250,.432],'hatch'),
 (1.61,2.80,1.65,.278,.175,-.3186,.3048,[.623,.760,.852,.891,.891,.884,.876,.842],[-.359,-.192,.229,.469],'city'),
 (1.79,3.86,1.60,.304,.191,-.2896,.2968,[.757,.805,.863,.921,.919,.900,.859,.810],[-.256,-.086,.16,.30],'sedan'),
 (1.96,4.66,1.36,.317,.194,-.301,.308,[.687,.721,.759,.771,.791,.821,.823,.788],[-.217,-.086,.163,.281],'low'),
 (1.94,4.10,1.52,.334,.221,-.293,.289,[.775,.847,.914,.978,.979,.963,.923,.861],[-.147,-.008,.141,.327],'muscle'),
 (1.93,3.86,1.33,.306,.23,-.293,.284,[.540,.635,.773,.855,.893,.888,.826,.763],[-.214,-.010,.149,.365],'sport'),
 (1.83,3.94,1.71,.313,.193,-.2927,.2836,[.770,.829,.887,.944,.943,.925,.885,.834],[-.248,-.079,.160,.310],'taxi'),
 (1.78,3.39,1.99,.309,.205,-.315,.275,[.861,.968,1.014,1.061,1.06,1.06,1.048,.989],[-.416,-.310,.444,.478],'delivery'),
 (1.90,4.01,1.82,.326,.208,-.325,.287,[.765,.873,.970,1.033,1.051,1.032,1.015,.952],[-.414,-.274,.383,.471],'minivan'),
]
CROSS = (-.5,-.414,-.297,-.111,.071,.29,.425,.5)


def linear(value):
    value /= 255
    return value/12.92 if value<=.04045 else ((value+.055)/1.055)**2.4


def mat(name, rgb, rough=.74, metallic=0.0, path=None):
    m = bpy.data.materials.new(name)
    rgba = tuple(linear(x) for x in rgb)+(1,)
    m.diffuse_color = rgba
    m.use_nodes = True
    nodes = m.node_tree.nodes
    shader = nodes['Principled BSDF']
    shader.inputs['Base Color'].default_value = rgba
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Metallic'].default_value = metallic
    if path:
        texture = nodes.new('ShaderNodeTexImage')
        texture.image = bpy.data.images.load(str(path),check_existing=True)
        texture.image.pack()
        m.node_tree.links.new(texture.outputs['Color'],shader.inputs['Base Color'])
    return m


DARK = mat('Rubber charcoal',(42,47,51),.94)
TREAD = mat('Tread',(53,55,60),.90)
FRAME = mat('Chassis iron',(56,63,69),.77)
RIM = mat('Satin alloy',(165,163,151),.50,.24)
CHROME = mat('Polished trim',(188,186,172),.40,.33)
WHITEWALL = mat('Warm sidewalls and plates',(227,217,186),.75)
GLASS = mat('Blue gray glass',(56,72,83),.47,.0)
SKY = mat('Glass sky tone',(79,98,111),.46)
WINDOW_SEAL = mat('Window seals',(48,55,61),.86)
MOLD = mat('Pressed dark seam',(71,72,72),.83)
REFLECTOR = mat('Reflector core',(255,242,207),.28)
REVERSE = mat('Reverse lens',(205,212,206),.44)
BLACK = mat('Deep recess',(25,29,32),.93)
STEEL = mat('Warm brushed exhaust alloy',(163,148,132),.43,.30)
LAMP = mat('Warm lamp lenses',(255,231,173),.47)
AMBER = mat('Amber indicators',(241,150,55),.55)
TAIL = mat('Tail brake lens',(174,43,38),.38)
SEAT = mat('Brown saddle',(107,67,48),.82)
RIDER = mat('Rider coveralls',(237,225,199),.88)
HELMET = mat('Warm helmet',(248,233,196),.57)
TRIM = mat('Cream enamel',(219,201,164),.64)
UPHOLSTERY = mat('Warm tan upholstery',(143,117,87),.86)
FABRIC = mat('Graphite seat fabric',(72,76,80),.91)
BIKE_RIM = mat('Dark anodized wheel alloy',(75,77,79),.65,.18)
WINDSCREEN = mat('Tinted laminated windscreen',(121,154,174),.40)
windscreen_shader = WINDSCREEN.node_tree.nodes['Principled BSDF']
windscreen_shader.inputs['Alpha'].default_value = .37
if hasattr(WINDSCREEN,'surface_render_method'):
    WINDSCREEN.surface_render_method = 'BLENDED'
else:
    WINDSCREEN.blend_method = 'BLEND'


def viewport_mat(obj, material):
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True


def mesh(name, verts, faces, material, *, rounded=0.0, smooth=True, uv=None, closed=False):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    if closed:
        bm = bmesh.new()
        bm.from_mesh(data)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(data)
        bm.free()
    data.update()
    ob = bpy.data.objects.new(name,data)
    collection.objects.link(ob)
    data.materials.append(material)
    layer = data.uv_layers.new(name='UVMap')
    for face in data.polygons:
        face.use_smooth = smooth
        n = face.normal
        for i in face.loop_indices:
            index = data.loops[i].vertex_index
            x,y,z = data.vertices[index].co
            layer.data[i].uv = uv[index] if uv else ((y*.7,z*.9) if abs(n.x)>.59 else (x*.7,(y if abs(n.z)>.53 else z)*.83))
    if rounded:
        mod = ob.modifiers.new('Soft molding','BEVEL')
        mod.width = rounded
        mod.segments = 2
        mod.harden_normals = True
        normal = ob.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
        normal.keep_sharp = True
    return ob


def cube(name, p, size, material, bevel=.04):
    x,y,z = (component/2 for component in size)
    ob = mesh(name,[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x,-y,z),(x,-y,z),(x,y,z),(-x,y,z)],
              [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],material,rounded=bevel)
    ob.location = p
    return ob


def cylinder(name, start, end, lower, upper, material, sides=18):
    a,b = Vector(start),Vector(end)
    axis = b-a
    half = axis.length/2
    verts = [(cos(i*2*pi/sides)*r,sin(i*2*pi/sides)*r,z)
             for z,r in [(-half,lower),(half,upper)] for i in range(sides)]
    faces = [tuple(reversed(range(sides))),tuple(range(sides,sides*2))]
    faces += [(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)]
    ob = mesh(name,verts,faces,material,rounded=.006)
    ob.location = (a+b)/2
    ob.rotation_euler = axis.to_track_quat('Z','Y').to_euler()
    return ob


def line(name, points, width, material):
    for a,b in zip(points,points[1:]):
        cylinder(name,a,b,width,width,material,8)


def sphere(name,p,scale,material):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=p)
    ob = bpy.context.object
    ob.name = name
    ob.scale = scale
    for group in tuple(ob.users_collection):
        group.objects.unlink(ob)
    collection.objects.link(ob)
    viewport_mat(ob,material)
    return ob


def point_on(samples,t):
    for i,(a,b) in enumerate(zip(CROSS,CROSS[1:])):
        if t<=b:
            f = max(0,(t-a)/(b-a))
            left,right = samples[i:i+2]
            prev_index = max(0,i-1)
            next_index = min(len(CROSS)-1,i+2)
            tangent_a = (right-samples[prev_index])*(b-a)/(b-CROSS[prev_index])
            tangent_b = (samples[next_index]-left)*(b-a)/(CROSS[next_index]-a)
            return left*(2*f**3-3*f*f+1)+right*(3*f*f-2*f**3)+tangent_a*(f**3-2*f*f+f)+tangent_b*(f**3-f*f)
    return samples[-1]


FENDER_SWELL = {
    'pickup':.107,'trail':.128,'wagon':.053,'suv':.112,'workvan':.044,'hatch':.058,
    'city':.086,'sedan':.048,'low':.050,'muscle':.106,'sport':.133,'taxi':.047,
    'delivery':.047,'minivan':.065,
}


def shell_width(t,axles,length,radius,style):
    c = {'city':.215,'sport':.18,'hatch':.11,'low':.045,'pickup':.068,'suv':.071}.get(style,.085)
    corners = 1.0-c*max(0,(abs(t)-.36)/.14)**1.55
    arches = max(exp(-((t*length-a)/(radius*.96))**2) for a in axles)
    return corners+FENDER_SWELL[style]*arches


def build_hull(w,l,samples,axles,r,paint,style):
    ys = [-.5*l+i*l/36 for i in range(37)]
    verts,uv = [],[]
    sill = .226 if style not in ('low','sport') else .123
    for y in ys:
        t = y/l
        taper = shell_width(t,axles,l,r,style)
        top = point_on(samples,t)
        end_rise = (.231 if style in ('pickup','suv','trail','workvan','delivery') else .145) if t<0 else .138
        floor = sill+end_rise*max(0,(abs(t)-.375)/.125)**1.25
        clearance = r+(.038 if style not in ('trail','pickup','suv') else .062)
        arch = max(floor, max((r+sqrt(max(0,clearance**2-(a-y)**2)) if abs(a-y)<clearance else floor for a in axles)))
        arch = min(arch,top-.105)
        profile = [(0,floor),(.73,floor),(.94,arch),(1,max(arch+.031,top-.215)),(.99,max(arch+.058,top-.11)),
                   (.89,top-.020),(.66,top+.020),(0,top+.031)]
        profile += [(-x,z) for x,z in profile[-2:0:-1]]
        for i,(x,z) in enumerate(profile):
            verts.append((x*w*.5*taper,y,z))
            uv.append(((y/l+.5)*3,i/len(profile)*2))
    n = len(profile)
    faces = [tuple(reversed(range(n))),tuple(range((len(ys)-1)*n,len(ys)*n))]
    faces += [(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i)
              for j in range(len(ys)-1) for i in range(n)]
    return mesh('Shaped body with open wheel arches',verts,faces,paint,uv=uv,closed=True)


def curved_patch(name,sample,material,away,cols=12,rows=5):
    verts = [sample(i/cols,j/rows) for j in range(rows+1) for i in range(cols+1)]
    faces = [(j*(cols+1)+i,j*(cols+1)+i+1,(j+1)*(cols+1)+i+1,(j+1)*(cols+1)+i)
             for j in range(rows) for i in range(cols)]
    f = faces[len(faces)//2]
    if (Vector(verts[f[1]])-Vector(verts[f[0]])).cross(Vector(verts[f[-1]])-Vector(verts[f[0]])).dot(Vector(away))<0:
        faces = [tuple(reversed(face)) for face in faces]
    return mesh(name,verts,faces,material)


def cabin(w,l,h,steps,samples,render_paint,style):
    ys = [v*l for v in steps]
    cargo = style in ('workvan','delivery')
    upright = style in ('trail','workvan','delivery','pickup','suv')
    curve = {'city':3.2,'sport':3.65,'low':4.35,'muscle':4.35,'minivan':5.2,'trail':8.3,'wagon':7.2,'workvan':7.8,'delivery':7.4}.get(style,5.9 if upright else 4.65)
    belts = [w*.445,w*.448,w*.44,w*(.421 if upright or style in ('wagon','minivan') else .402)]
    crowns = [point_on(samples,steps[0])+.058,h,h-.033,point_on(samples,steps[3])+.049]
    if style=='city':
        crowns[2] -= .16
        belts[2] *= .93
        belts[3] *= .86

    def skin(segment,t,u):
        y = ys[segment]*(1-t)+ys[segment+1]*t
        if segment in (0,2):
            direction = -1 if segment==0 else 1
            y += direction*w*(.050 if style in ('city','sport','muscle') else .032)*(1-u*u)*sin(t*pi)
        base = point_on(samples,y/l)-.012
        crown = crowns[segment]*(1-t)+crowns[segment+1]*t
        crown += (.07 if segment!=1 else (.059 if style=='city' else .029))*sin(t*pi)
        belt = belts[segment]*(1-t)+belts[segment+1]*t
        arch = max(0,1-abs(u)**curve)**.58
        return Vector((u*belt,y,base+(crown-base)*arch))

    cross = [-1,-.999,-.994,-.983,-.96,-.925,-.88,-.82,-.73,-.60,-.43,-.22,0,
              .22,.43,.60,.73,.82,.88,.925,.96,.983,.994,.999,1]
    spine = [(part,q/10) for part in range(3) for q in range(10)]+[(2,1)]
    n = len(cross)
    verts = [skin(part,t,u) for part,t in spine for u in cross]
    faces = [(j*n+i,j*n+i+1,(j+1)*n+i+1,(j+1)*n+i) for j in range(10,len(spine)-1) for i in range(n-1)]
    mesh('Rounded continuous glasshouse',verts,faces,render_paint)

    bottom,top = .085,.91
    def windscreen_edge(t):
        v = (t-bottom)/(top-bottom)
        return (.915 if style in ('city','minivan','suv') else .877)*(1-.14*v)

    for side in (-1,1):
        def pillar(u,t):
            t = bottom+t*(top-bottom)
            edge = windscreen_edge(t)
            return skin(0,t,side*(edge+u*(1-edge)))
        curved_patch('Body-colour windshield pillar',pillar,render_paint,(side,-1,1))
        curved_patch('Rubber side gasket',lambda u,t:pillar(.17*u,t)+Vector((0,-.013,.007)),WINDOW_SEAL,(side,-1,1))
    for label,from_t,to_t in [('Cowl',0,bottom),('Roof header',top,1)]:
        curved_patch(label,lambda u,t:skin(0,from_t+t*(to_t-from_t),u*2-1),render_paint,(0,-1,1),24,3)

    def windshield(u,v):
        t = bottom+v*(top-bottom)
        return skin(0,t,(u*2-1)*windscreen_edge(t))+Vector((0,-.009,.008))
    curved_patch('Glazing, tinted transparent laminate',windshield,WINDSCREEN,(0,-1,1),22,14)
    for v in (.016,.982):
        line('Upper or lower glazing seal',[windshield(q/24,v) for q in range(25)],.012,WINDOW_SEAL)
    for side in (-1,1):
        line('Windscreen wiper',[windshield(.5+side*.015,.105),windshield(.5+side*.30,.139)],.012,FRAME)
    seat_mat = UPHOLSTERY if style in ('minivan','suv','sedan','wagon') else FABRIC
    for side in (-1,1):
        x,y = side*w*.197,ys[1]+l*.081
        belt_height = point_on(samples,y/l)
        cushion = cube('Front seat back',(x,y,(h+belt_height)*.5-.07),(w*.23,.17,(h-belt_height)*.67),seat_mat,.061)
        cushion.rotation_euler.x = -.12
        cube('Padded headrest',(x,y-.025,h-.188),(w*.132,.129,.143),seat_mat,.047)
    dash_y = (ys[0]+ys[1])*.5+.074
    dash_top = point_on(samples,dash_y/l)+.137
    cube('Molded dashboard',(0,dash_y,dash_top),(w*.76,.244,.118),FRAME,.041)
    steering_center = Vector((w*.197,dash_y+.173,dash_top+.110))
    steering_wheel = [steering_center+Vector((.124*cos(a/24*2*pi),sin(a/24*2*pi)*.085,sin(a/24*2*pi)*.090))
                      for a in range(25)]
    line('Steering wheel visible through glazing',steering_wheel,.015,FRAME)
    if not cargo:
        def rear_glass(u,v):
            across = (2*u-1)*.86*(1-.14*v)
            t = .91-.78*v
            return skin(2,t,across)+Vector((0,.018,.022))
        curved_patch('Rear window seal',rear_glass,WINDOW_SEAL,(0,1,1))
        curved_patch('Curved rear glass',lambda u,v:rear_glass(.019+u*.962,.025+v*.95)+Vector((0,.013,.009)),GLASS,(0,1,1))
        curved_patch('Rear glass reflection',lambda u,v:rear_glass(.041+u*.92,.662+v*.145+.09*sin(u*pi))+Vector((0,.016,.014)),SKY,(0,1,1))

    for side in (-1,1):
        if cargo:
            segments = [(0,.25,.93),(1,.025,.27 if style=='workvan' else .34)]
        elif style=='trail':
            segments = [(0,.33,.94),(1,.028,.44),(1,.48,.96),(2,.036,.71)]
        elif style in ('wagon','suv','minivan'):
            segments = [(0,.30,.96),(1,.018,.42),(1,.46,.74),(1,.78,.97),(2,.026,.64)]
        elif style=='pickup':
            segments = [(0,.32,.94),(1,.034,.93)]
        elif style=='city':
            segments = [(0,.36,.95),(1,.028,.64),(1,.70,.95)]
        elif style in ('sport','muscle','low'):
            segments = [(0,.42,.94),(1,.035,.68),(1,.725,.96),(2,.035,.49)]
        elif style=='sedan' or style=='taxi':
            segments = [(0,.33,.95),(1,.024,.50),(1,.54,.97),(2,.031,.61)]
        else:
            segments = [(0,.33,.94),(1,.025,.65),(1,.70,.96),(2,.042,.62)]
        for part,start,end in segments:
            def window(u,v):
                across = .992-v*(.17+.045*sin(u*pi))
                t = start+(end-start)*u
                return skin(part,t,across*side)+Vector((.021*side,0,.003))
            curved_patch('Rounded window seal',window,WINDOW_SEAL,(side,0,0),8,5)
            curved_patch('Side glass',lambda u,v:window(.026+u*.948,.077+v*.865)+Vector((.011*side,0,.006)),GLASS,(side,0,0),8,5)
            curved_patch('Side glass reflection',lambda u,v:window(.06+u*.88,.72+v*.11+.11*sin(u*pi))+Vector((.014*side,0,.01)),SKY,(side,0,0),8,3)
        if cargo:
            def cargo_edge(t,height):
                return skin(1,t,side*(.998-height*.21))+Vector((side*.016,0,0))
            line('Pressed cargo panel', [cargo_edge(t,k) for t,k in
                 ((.33,.16),(.38,.09),(.93,.09),(.97,.16),(.97,.72),(.93,.81),(.38,.81),(.33,.73),(.33,.16))],
                 .012,MOLD)
    return ys


def arch_trim(w,l,axles,axle,r,track,style):
    material = FRAME if style in ('pickup','trail','suv','delivery','workvan') else CHROME if style=='low' else track
    for side in (-1,1):
        points = []
        for i in range(19):
            theta = (.14+(pi-.28)*i/18)
            y = axle+cos(theta)*(r+.070)
            z = r+sin(theta)*(r+.059)
            x = side*w*.492*shell_width(y/l,axles,l,r,style)
            points.append((x,y,z))
        bulk = .061 if style=='trail' else .043 if style in ('suv','pickup') else .021
        line('Sculpted wheel arch lip',points,bulk,material)


def wheel_parts(r,width,side,style):
    side = side or 1
    profile = [(-width*.45,r*.835),(-width*.50,r*.915),(-width*.32,r*.99),
               (width*.32,r*.99),(width*.50,r*.915),(width*.45,r*.82)]
    bike = style == 'bike'
    if bike:
        profile += [(width*.26,r*.735),(-width*.26,r*.735)]
    n = 20
    verts = [(x,cos(i*2*pi/n)*rr,sin(i*2*pi/n)*rr) for x,rr in profile for i in range(n)]
    faces = []
    if not bike:
        faces = [tuple(reversed(range(n))),tuple(range((len(profile)-1)*n,len(profile)*n))]
    for j in range(len(profile) if bike else len(profile)-1):
        next_ring = (j+1)%len(profile)
        faces += [(j*n+i,j*n+(i+1)%n,next_ring*n+(i+1)%n,next_ring*n+i) for i in range(n)]
    mesh('Shaped radial tire',verts,faces,DARK,closed=True)
    center = width*.47*side
    if style=='low':
        cylinder('Ivory whitewall',(center,0,0),(center+side*.014,0,0),r*.813,r*.813,WHITEWALL)
    if style=='bike':
        for s in (-1,1):
            x = s*width*.42
            for i in range(14):
                theta = i*2*pi/14+s*.04
                cylinder('Laced spoke',(x*.67,cos(theta+.63)*r*.18,sin(theta+.63)*r*.18),
                         (x,cos(theta)*r*.764,sin(theta)*r*.764),.009,.009,BIKE_RIM,8)
        cylinder('Front brake drum',(-width*.51,0,0),(width*.51,0,0),r*.32,r*.32,FRAME)
    else:
        steelie = style in ('pickup','workvan','delivery','taxi','sedan','city')
        cylinder('Recessed rim',(center,0,0),(center+side*.021,0,0),r*.683,r*.658,RIM)
        cylinder('Inset rim bowl',(center+side*.021,0,0),(center+side*.029,0,0),r*.514,r*.514,FRAME)
        spokes = 5 if style in ('sport','suv','muscle','trail','wagon') else 7
        for index in range(spokes):
            a = index*2*pi/spokes
            y,z = cos(a),sin(a)
            if steelie:
                cylinder('Stamped steel vent',(center+side*.029,y*r*.416,z*r*.416),
                         (center+side*.032,y*r*.416,z*r*.416),r*.067,r*.067,BLACK,10)
            else:
                spoke = cube('Machined alloy spoke',(center+side*.029,y*r*.390,z*r*.390),(.021,r*.435,r*.122),CHROME,.011)
                spoke.rotation_euler.x = a
        if steelie:
            cylinder('Center hubcap',(center+side*.03,0,0),(center+side*.042,0,0),r*.34,r*.34,RIM)
    cylinder('Rounded center cap',(center+side*.038,0,0),(center+side*.053,0,0),r*.229,r*.23,CHROME if style!='bike' else FRAME)
    if style in ('trail','bike'):
        for index in range(22 if style=='bike' else 17):
            a = index*2*pi/(22 if style=='bike' else 17)
            for tread_side in (-1,0,1):
                stagger = a+tread_side*.061
                rib = cube('Block tread',(tread_side*width*.294,cos(stagger)*r*.977,sin(stagger)*r*.977),
                           (width*.274,r*.169,.036),TREAD,.012)
                rib.rotation_euler.x = stagger-pi/2



def create_empty(name,p=(0,0,0),parent=None):
    ob = bpy.data.objects.new(name,None)
    collection.objects.link(ob)
    ob.empty_display_size = .25
    ob.parent = parent
    ob.location = p
    return ob


def mesh_objects():
    return {ob for ob in collection.objects if ob.type=='MESH'}


def merge_node(objects,name,parent):
    bpy.ops.object.select_all(action='DESELECT')
    graph = bpy.context.evaluated_depsgraph_get()
    transform = parent.matrix_world.inverted_safe()
    baked = []
    for source in sorted(objects,key=lambda ob: ob.name):
        data = bpy.data.meshes.new_from_object(source.evaluated_get(graph),depsgraph=graph)
        data.transform(transform @ source.matrix_world)
        ob = bpy.data.objects.new(source.name+' export',data)
        collection.objects.link(ob)
        ob.select_set(True)
        baked.append(ob)
    bpy.context.view_layer.objects.active = baked[0]
    bpy.ops.object.join()
    result = baked[0]
    result.name = name
    result.parent = parent
    result.location = (0,0,0)
    return result


def bake_wheel(key,label,p,r,width,side,style,mount=None):
    before = mesh_objects()
    wheel_parts(r,width,side,style)
    pieces = mesh_objects()-before
    parent = mount or export_root
    local_p = Vector(p)-parent.location if mount else Vector(p)
    wheel = create_empty(key+'_Wheel'+label,local_p,parent)
    spin = create_empty(key+'_Spin'+label,parent=wheel)
    # Parts were built at the origin around their actual axle. Set their world
    # location before folding them into the local spin transform.
    for ob in pieces:
        ob.location += Vector(p)
    bpy.context.view_layer.update()
    runtime.append(merge_node(pieces,key+'_Tire'+label,spin))
    for ob in pieces:
        ob.parent = spin
        ob.location -= Vector(p)
    runtime.extend([wheel,spin])


def badge(key,p,rotation=0,scale=1.0):
    ob = panel(key,material_for(key),collection)
    ob.location = p
    ob.rotation_euler.z = rotation
    ob.scale = (scale,scale,scale)


def molded_bar(name,width,depth,height,y,z,sign,material):
    # Shell follows the sweep around the front or rear corners in plan view.
    rings = 23
    section = ((-.48,-.17),(-.39,-.40),(-.16,-.50),(.23,-.47),(.47,-.25),
               (.54,.09),(.38,.37),(.14,.50),(-.22,.47),(-.46,.27))
    n = len(section)
    verts = []
    for index in range(rings):
        t = 2*index/(rings-1)-1
        corner = abs(t)**4
        for d,h in section:
            verts.append((t*width*.5,y+sign*(d*depth-corner*.16),z+h*height*(1-.29*corner)))
    faces = [tuple(reversed(range(n))),tuple(range((rings-1)*n,rings*n))]
    faces += [(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i)
              for j in range(rings-1) for i in range(n)]
    mesh(name,verts,faces,material,closed=True)


def intake(wide,y,z,height,style):
    cube('Molded grille surround',(0,y,z),(wide,.103,height),CHROME if style in ('low','wagon','muscle','suv') else FRAME,min(.05,height*.26))
    cube('Grille shadow',(0,y-.058,z),(wide*.88,.028,height*.76),BLACK,min(.031,height*.22))
    if style in ('city','sport'):
        for index in (-1,0,1):
            cube('Fine grille slat',(0,y-.077,z+index*height*.147),(wide*.79,.016,.010),FRAME,.004)
    elif style=='trail':
        for index in range(-3,4):
            cube('Seven vertical grille slots',(index*wide*.109,y-.081,z),(.041,.032,height*.64),DARK,.016)
    else:
        for index in (-1,0,1):
            cube('Horizontal grille slat',(0,y-.075,z+index*height*.215),(wide*.80,.022,.015),RIM if style in ('low','wagon','suv') else FRAME,.006)
        if style in ('low','wagon','muscle'):
            for index in (-1,0,1):
                cube('Grille upright',(index*wide*.23,y-.077,z),(.022,.024,height*.70),FRAME,.006)


def round_lamp(x,y,z,r,style):
    cylinder('Rounded beam shell',(x,y+.035,z),(x,y-.027,z),r*1.14,r*1.11,CHROME if style in ('low','muscle') else FRAME)
    lens = sphere('Crowned round lens',(x,y-.026,z),(r,.034,r),LAMP)
    lens.rotation_euler.x = -.19
    sphere('Reflector insert',(x,y-.053,z+.016),(r*.51,.013,r*.53),REFLECTOR)


def tailpipe(key,index,end,tip,radius):
    direction = (Vector(end)-Vector(tip)).normalized()
    x = direction.cross(Vector((0,0,1))).normalized()
    z = x.cross(direction).normalized()
    n = 16
    verts = [Vector(point)+radius*scale*(x*cos(i*2*pi/n)+z*sin(i*2*pi/n))
             for point,scale in ((tip,.88),(end,1.0),(end,.71),(Vector(end)-direction*.07,.69)) for i in range(n)]
    faces = [(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(3) for i in range(n)]
    parts = mesh('Rolled hollow exhaust tip',verts,[tuple(reversed(face)) for face in faces],STEEL,smooth=True)
    parts.data.materials.append(BLACK)
    for face in list(parts.data.polygons)[2*n:]:
        face.material_index = 1
    cylinder('Exhaust interior',Vector(end)-direction*.089,Vector(end)-direction*.071,radius*.70,radius*.70,BLACK)
    marker = create_empty(key+'_Exhaust'+str(index),Vector(end)+direction*.015,export_root)
    marker.rotation_euler = direction.to_track_quat('Y','Z').to_euler()
    runtime.append(marker)


def build_car(key,design,paint):
    w,l,h,r,t,front,rear,samples,steps,style = design
    axles = (front*l,rear*l)
    hull = build_hull(w,l,samples,axles,r,paint,style)
    if style=='minivan':
        hull.data.materials.append(TRIM)
        cut = bmesh.new()
        cut.from_mesh(hull.data)
        elements = list(cut.verts)+list(cut.edges)+list(cut.faces)
        bmesh.ops.bisect_plane(cut,geom=elements,dist=.0001,plane_co=(0,0,.68),plane_no=(0,0,1))
        for face in cut.faces:
            if face.calc_center_median().z<.68:
                face.material_index = 1
        cut.to_mesh(hull.data)
        cut.free()
    ys = cabin(w,l,h,steps,samples,paint,style)
    if style!='city':
        for axle in axles:
            arch_trim(w,l,axles,axle,r,paint,style)
    nose,tail = -.5*l,.5*l
    z_front,z_tail = samples[0],samples[-1]
    bar_mat = CHROME if style in ('low','muscle','wagon') else FRAME
    bumper = {'sport':paint,'city':paint,'hatch':paint,'suv':paint,'minivan':TRIM}.get(style,bar_mat)
    bumper_height = .212 if style in ('trail','pickup','suv','workvan','delivery','city') else .156
    bumper_drop = .317 if style in ('pickup','trail','workvan','delivery','suv') else .252
    molded_bar('Rounded wraparound front bumper',w*(.83 if style=='city' else .96),.262,bumper_height,
               nose-.026,z_front-bumper_drop,-1,bumper)
    rear_drop = .304 if style in ('pickup','trail','suv','workvan','delivery') else .246
    molded_bar('Rounded wraparound rear bumper',w*.93,.213,.174,tail+.031,z_tail-rear_drop,1,bumper)
    grill_width,grill_height,drop = {
        'pickup':(.48,.266,.085),'trail':(.52,.245,.068),'wagon':(.47,.160,.073),
        'suv':(.52,.226,.083),'workvan':(.48,.255,.111),'hatch':(.36,.09,.080),
        'city':(.51,.130,.234),'sedan':(.47,.154,.073),'low':(.54,.172,.074),
        'muscle':(.58,.184,.078),'sport':(.47,.164,.251),'taxi':(.45,.178,.065),
        'delivery':(.37,.131,.083),'minivan':(.38,.112,.053),
    }[style]
    grille_projection = .126 if style in ('city','sport') else .039
    if style=='city':
        sphere('Flush oval lower intake',(0,nose-.150,z_front-drop),(w*.225,.019,.058),BLACK)
    else:
        intake(w*grill_width,nose-grille_projection,z_front-drop,grill_height,style)
    if style in ('pickup','hatch','suv','sedan','sport','minivan'):
        lower_width = .49 if style!='sport' else .61
        cube('Lower bumper opening',(0,nose-.154,z_front-bumper_drop-.025),(w*lower_width,.041,.087 if style!='sport' else .118),BLACK,.034)
    if style=='sedan':
        patina = mat('Used sedan painted sill',BODY_COLORS[7],.86,path=PAINT/'sedan_patina.png')
        cube('Faded front lip',(0,nose-.082,z_front-.285),(w*.75,.162,.062),patina,.026)
        cube('Faded rear lip',(0,tail+.052,z_tail-.247),(w*.76,.171,.070),patina,.027)
    for sign in (-1,1):
        cx = sign*w*.349
        if style in ('low','muscle','trail'):
            if style=='muscle':
                cube('Full-width black fascia',(sign*w*.266,nose-.026,z_front-.060),(w*.405,.075,.227),BLACK,.041)
            if style=='trail':
                round_lamp(cx,nose-.025,z_front-.026,.113,style)
                sphere('Utility bumper pad',(cx,nose-.131,z_front-.205),(.105,.062,.105),FRAME)
            else:
                for x in (.287,.393):
                    round_lamp(sign*w*x,nose-.047,z_front-.062,.081,style)
        elif style=='city':
            lens = sphere('Egg-shaped raised lens',(sign*w*.31,nose+.134,z_front+.015),(.121,.108,.146),LAMP)
            lens.rotation_euler.x = -.51
            sphere('Circular city fog lamp',(sign*w*.284,nose-.094,z_front-.212),(.041,.032,.048),REFLECTOR)
        elif style=='sport':
            curved_patch('Swept coupe lens',lambda u,v:(sign*(w*.249+w*.179*u),nose+.40*u+.034*v,z_front+.073+.151*u+.130*v),LAMP,(0,-1,1),12,2)
            cube('Corner air duct',(cx,nose-.085,z_front-.213),(w*.22,.099,.169),BLACK,.045)
        else:
            width = w*(.22 if style in ('suv','workvan','minivan') else .179)
            height = .223 if style in ('pickup','suv','workvan') else .182 if style in ('delivery','minivan') else .142
            cube('Headlamp outer lens',(sign*w*.317,nose-.021,z_front-.037),(width,.124,height),WINDOW_SEAL,.047)
            cube('Split reflector headlamp',(sign*w*.309,nose-.082,z_front-.025),(width*.94,.048,height*.80),LAMP,.039)
            if style in ('wagon','pickup'):
                cube('Divided reflector',(sign*w*.319,nose-.107,z_front-.027),(.012,.017,height*.68),CHROME,.005)
        if style!='city':
            side_height = z_front-.150 if style not in ('hatch','sedan','taxi') else z_front-.045
            cube('Corner indicator',(sign*w*.427,nose+.016,side_height),(.143,.132,.066),AMBER,.028)
        if style in ('suv','minivan'):
            sphere('Bumper fog lamp',(cx,nose-.119,z_front-.214),(.055,.029,.056),LAMP)
        if style=='city':
            rear_lens = sphere('Flush high oval brake lens',(sign*w*.366,tail-.047,z_tail-.048),
                               (.078,.049,.112),TAIL)
            rear_lens.rotation_euler.x = -.35
            sphere('Flush reversing lens',(sign*w*.367,tail-.005,z_tail-.087),(.039,.015,.021),REVERSE)
        else:
            tail_h = .280 if style in ('delivery','workvan','minivan') else .115
            tail_x = w*(.391 if style in ('delivery','workvan','minivan','suv') else .334)
            cube('Rear lamp bezel',(sign*tail_x,tail+.007,z_tail-.069),(w*.165,.092,tail_h+.027),FRAME,.046)
            cube('Brake lens',(sign*tail_x,tail+.055,z_tail-.069),(w*.142,.048,tail_h),TAIL,.037)
            cube('Reverse lens',(sign*tail_x,tail+.077,z_tail-.103),(w*.081,.022,.033),REVERSE,.009)
        mirror_y = ys[0]+l*.127
        mirror_z = point_on(samples,mirror_y/l)+.16
        cube('Mirror arm',(sign*w*.485,mirror_y,mirror_z),(.17,.115,.049),FRAME,.02)
        cube('Color mirror',(sign*w*.534,mirror_y,mirror_z+.034),(.20,.17,.134),paint,.059)
        cube('Mirror insert',(sign*w*.548,mirror_y+.085,mirror_z+.035),(.149,.020,.071),GLASS,.024)
        for y in ([ys[1]+.27] if style in ('low','sport','muscle','city','hatch','pickup') else [ys[1]+.25,(ys[1]+ys[2])*.5+.29]):
            pos = point_on(samples,y/l)-.129
            cube('Door pull',(sign*w*.501,y,pos),(.034,.144,.045),CHROME,.016)
        cube('Rocker molding',(sign*w*.469,0,max(.30,r*.82)),(.075,l*.43,.117),bar_mat,.029)
        if style=='workvan' or style=='delivery':
            cube('Cargo rail',(sign*w*.487,l*.161,samples[4]-.14),(.065,l*.47,.065),paint,.024)
        if style=='taxi':
            for j in range(17):
                for row in (0,1):
                    if (row+j)%2==0:
                        cube('Taxi checker belt',(sign*w*.503,-l*.19+j*.095,.690+row*.069),(.024,.094,.068),DARK,.004)
        if style=='sedan':
            cube('Used sedan lower-door patina',(sign*w*.479,0,.418),(.078,l*.49,.170),patina,.034)
        if style in ('wagon','low','hatch','sedan','pickup','minivan'):
            strip_material = CHROME if style in ('wagon','low') else TRIM if style=='minivan' else FRAME
            line('Continuous side molding',[(sign*w*.484,-l*.35,point_on(samples,-.35)-.127),
                 (sign*w*.501,-l*.15,point_on(samples,-.15)-.172),(sign*w*.502,l*.14,point_on(samples,.14)-.171),
                 (sign*w*.484,l*.36,point_on(samples,.36)-.136)],.025,strip_material)
        if style in ('taxi','sedan','minivan','wagon','suv'):
            door_seams = (-l*.143,l*.115,l*.229)
        elif style in ('workvan','delivery'):
            door_seams = (-l*.17,-l*.084,l*.346)
        else:
            door_seams = (-l*.171,l*.118)
        for y in door_seams:
            z = point_on(samples,y/l)
            line('Soft side panel joint',[(sign*w*.471,y-.028,z-.047),(sign*w*.497,y,z-.154),
                 (sign*w*.474,y+.023,max(.363,z-.43))],.0065,MOLD)
        if style=='low':
            fin = cube('Rear fin',(sign*w*.439,tail-l*.086,z_tail+.094),(.12,l*.162,.235),paint,.053)
            fin.rotation_euler.x = .18
        if style=='sport':
            cube('Side air intake',(sign*w*.490,l*.145,.702),(.076,.48,.235),FRAME,.053)
            cube('Rear wing supports',(sign*w*.24,tail-.29,z_tail+.146),(.119,.141,.155),paint,.041)
    if style not in ('sport','city','muscle','low'):
        cube('Front plate',(0,nose-.141,z_front-bumper_drop-.023),(.257,.021,.081),WHITEWALL,.013)
    cube('Rear plate',(0,tail+.106,z_tail-rear_drop+.114),(.322,.031,.090),WHITEWALL,.017)
    if style in ('wagon','suv','minivan'):
        for side in (-1,1):
            for y in (ys[1]+.15,ys[2]-.16):
                cube('Rack stand',(side*w*.273,y,h+.046),(.10,.19,.12),FRAME,.028)
            cube('Roof rail',(side*w*.273,(ys[1]+ys[2])*.5,h+.118),(.101,ys[2]-ys[1]-.12,.078),FRAME,.032)
    if style=='pickup':
        # The bed has real raised sides, a tailgate and a dark load floor.
        bottom,back = ys[3]+.025,tail-.078
        cube('Open load floor',(0,(bottom+back)*.5,1.044),(w*.81,back-bottom,.043),FRAME,.015)
        for side in (-1,1):
            cube('Pickup bed rails',(side*w*.421,(bottom+back)*.5,1.136),(.17,back-bottom,.361),paint,.067)
        cube('Tailgate',(0,back,1.131),(w*.91,.119,.367),paint,.061)
    if style=='muscle':
        cube('Ram air hood scoop',(0,-l*.315,.902),(.67,.68,.197),paint,.065)
        cube('Dark hood scoop intake',(0,-l*.315-.344,.939),(.48,.025,.077),DARK,.018)
    if style=='sport':
        cube('Rear wing',(0,tail-.28,z_tail+.244),(w*.75,.25,.063),paint,.043)
    if style=='taxi':
        cube('Taxi roof lamp shell',(0,ys[1]+.2,h+.132),(.54,.30,.191),AMBER,.08)
        badge(key,(0,ys[1]+.039,h+.135),0,.78)
    else:
        # Retain the painted accents at badge scale, below the window belt.
        badge(key,(w*.493,l*.027,point_on(samples,.027)-.215),pi/2,.40)
    locations = (-.29,.29) if style in ('muscle','sport','low') else (.36,)
    for index,fraction in enumerate(locations):
        outlet_y = tail+(.082 if style in ('muscle','sport') else .042)
        outlet_z = max(.170,z_tail-rear_drop-.126)
        x = w*fraction
        tailpipe(key,index,(x,outlet_y,outlet_z),(x,tail-.187,outlet_z+.022),
                 .055 if style in ('workvan','pickup','muscle','sport') else .042)
    pieces = mesh_objects()
    bpy.context.view_layer.update()
    runtime.append(merge_node(pieces,key+'_Body',export_root))
    for ob in pieces:
        ob.parent = export_root
    for label,y in [('F',axles[0]),('R',axles[1])]:
        for side,letter in [(-1,'L'),(1,'R')]:
            bake_wheel(key,label+letter,(side*(w*.5-t*.26),y,r),r,t,side,style)
    return dict(size=[round(w,3),round(h,3),round(l,3)],wheelbase=round(axles[1]-axles[0],3),radius=r)


def biker_fender(center,r,width,material):
    # Closed ribbon with a rounded crown and smoothly tapered ends.
    count = 22
    def surface(u,v):
        angle = .255+u*2.56
        cross = 2*v-1
        across = width*(.36+.133*sin(u*pi))*cross
        arch = r+.093-.034*cross*cross
        return across,center+cos(angle)*arch,.422+sin(angle)*arch
    fender = curved_patch('Sculpted wraparound mudguard',surface,material,(0,0,1),count,8)
    solid = fender.modifiers.new('Painted metal thickness','SOLIDIFY')
    solid.thickness = .024


def parent_meshes(pieces,name,pivot):
    bpy.context.view_layer.update()
    runtime.append(merge_node(pieces,name,pivot))
    for obj in pieces:
        location = obj.matrix_world.copy()
        obj.parent = pivot
        obj.matrix_world = location


def build_bike(key,paint):
    r=.351
    front,rear=-.717,.686
    for side in (-1,1):
        line('Tubular diamond frame',[(side*.126,-.34,1.095),(side*.151,-.29,.50),(side*.186,.05,.308),
              (side*.145,.25,.865),(side*.126,-.34,1.095)],.039,FRAME)
        line('Rear upper chassis',[(side*.14,.16,.891),(side*.153,.71,.86)],.039,FRAME)
        line('Swingarm',[(side*.16,-.02,.405),(side*.109,rear,r)],.038,FRAME)
        a,b = Vector((side*.163,.37,.866)),Vector((side*.132,.61,.435))
        cylinder('Rear shock cartridge',a,b,.046,.039,FRAME)
        cylinder('Bright shock rod',a.lerp(b,.35),b,.023,.023,RIM)
        along = (b-a).normalized()
        normal = along.cross(Vector((1,0,0))).normalized()
        tangent = along.cross(normal)
        spring = []
        for j in range(79):
            t = j/78
            turn = t*2*pi*5
            spring.append(a.lerp(b,.15+t*.67)+(cos(turn)*normal+sin(turn)*tangent)*.049)
        line('Exposed coil spring',spring,.012,STEEL)
        mesh('Rounded triangular side cover',
            [(side*.204,.089,.852),(side*.204,.482,.832),(side*.193,.388,.63),(side*.202,.250,.622),
             (side*.139,.089,.852),(side*.139,.482,.832),(side*.128,.388,.63),(side*.137,.250,.622)],
            [(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],paint,rounded=.047,closed=True)
    for j in range(7):
        z=.496+j*.041
        fin = cube('Machined cylinder cooling fin',(0,-.157-(j*.010),z),(.38+j*.006,.329,.024),FRAME,.012)
        fin.rotation_euler.x = -.216
    cube('Dark engine block',(0,-.103,.478),(.347,.457,.311),FRAME,.062)
    cube('Rounded cylinder head',(0,-.218,.778),(.385,.283,.145),DARK,.057)
    for side in (-1,1):
        cylinder('Rounded alloy crankcase',(side*.16,.027,.419),(side*.224,.027,.419),.126,.123,FRAME)
        for corner in (-1,1):
            cylinder('Crankcase bolt',(side*.186,-.154,.371+corner*.071),(side*.201,-.154,.371+corner*.071),.020,.020,RIM,10)
        cylinder('Ribbed foot peg',(side*.20,.09,.398),(side*.315,.09,.398),.035,.035,DARK)
    tank = sphere('Deep olive teardrop tank',(0,-.237,.975),(.288,.447,.225),paint)
    tank.rotation_euler.x = -.124
    for side in (-1,1):
        for width,height,depth,material in ((.302,.145,.016,FRAME),(.284,.132,.029,AMBER)):
            def tank_inset(radial,around):
                angle = around*2*pi
                y = -.022+radial*cos(angle)*width
                z = -.013+radial*sin(angle)*height
                x = side*(.288*sqrt(max(.02,1-(y/.447)**2-(z/.225)**2))+depth)
                rot = -.124
                return x,-.237+y*cos(rot)-z*sin(rot),.975+y*sin(rot)+z*cos(rot)
            curved_patch('Inset painted tank panel',tank_inset,material,(side,0,0),8,32)
    cylinder('Fuel cap',(0,-.26,1.157),(0,-.26,1.208),.061,.060,DARK)
    badge(key,(.209,-.177,.912),pi/2,.27)
    saddle = sphere('Two-up brown saddle',(0,.393,.937),(.211,.401,.117),SEAT)
    saddle.rotation_euler.x = .18
    seam = mat('Inset saddle stitching',(75,44,32),.92)
    for i in range(9):
        y = .095+i*.077
        extent = 1-((y-.397)/.4)**2
        fixed_width = .201*sqrt(max(.06,extent))
        points = [(fixed_width*u,y,.938+(y-.393)*.177+.117*sqrt(max(.01,extent))*(1-.38*u*u))
                  for u in (-.96,-.76,-.48,0,.48,.76,.96)]
        line('Saddle stitched rib',points,.008,seam)
    biker_fender(rear,r,.274,paint)
    line('Curved warm exhaust',[(.204,-.247,.624),(.235,-.389,.507),(.241,-.342,.359),(.246,-.217,.264),
         (.251,.108,.290),(.251,.310,.400),(.255,.583,.533)],.048,STEEL)
    muffler_a,muffler_b = Vector((.252,.267,.391)),Vector((.255,.713,.594))
    cylinder('Raised silencer',muffler_a,muffler_b,.079,.070,STEEL)
    for row in (-1,1):
        for i in range(4):
            spot = muffler_a.lerp(muffler_b,.17+i*.192)+Vector((.069,0,row*.039))
            vent = cube('Dark heat shield slot',spot,(.026,.061,.024),BLACK,.011)
            vent.rotation_euler.x = .42
    tailpipe(key,0,(.255,.749,.609),(.253,.675,.578),.058)
    cube('Rounded back lamp shell',(0,.873,.768),(.162,.091,.115),FRAME,.042)
    sphere('Red stop lens',(0,.919,.770),(.067,.029,.052),TAIL)
    parent_meshes(mesh_objects(),key+'_Body',export_root)
    before = mesh_objects()
    fork = create_empty(key+'_Fork',(0,-.353,1.102),export_root)
    runtime.append(fork)
    biker_fender(front,r,.271,paint)
    for side in (-1,1):
        a,b = Vector((side*.109,front,r)),Vector((side*.147,-.361,1.118))
        cylinder('Angled telescopic fork',a,b,.045,.036,STEEL)
        for t in (.30,.70,.90):
            cylinder('Dark fork bridge collar',a.lerp(b,t),a.lerp(b,t+.068),.054,.054,FRAME)
        line('Curved wide handlebar',[(0,-.355,1.122),(side*.137,-.400,1.132),(side*.215,-.387,1.274),
              (side*.269,-.353,1.306),(side*.396,-.335,1.286)],.028,STEEL)
        cylinder('Tapered brown handle grip',(side*.287,-.345,1.299),(side*.421,-.327,1.289),.039,.035,SEAT)
        line('Curved brake lever',[(side*.262,-.364,1.277),(side*.309,-.413,1.262),(side*.414,-.424,1.253)],.014,STEEL)
        sphere('Brake lever end',(side*.415,-.425,1.253),(.021,.017,.017),STEEL)
    lamp_parts = mesh_objects()
    cylinder('Speedometer cup',(0,-.393,1.155),(0,-.435,1.272),.069,.075,FRAME)
    cylinder('Round headlamp housing',(0,-.407,1.027),(0,-.601,1.053),.117,.143,FRAME)
    sphere('Convex cream headlight',(0,-.603,1.052),(.118,.041,.117),REFLECTOR)
    for x in (-.060,.060):
        line('Curved stone guard',[(x,-.613,1.147),(x,-.648,1.100),(x,-.655,1.052),(x,-.649,1.000),(x,-.613,.957)],.010,FRAME)
    for z in (1.016,1.093):
        line('Curved stone guard',[(-.112,-.615,z),(-.066,-.649,z),(0,-.655,z),(.066,-.649,z),(.112,-.615,z)],.011,FRAME)
    for part in mesh_objects()-lamp_parts:
        part.location.y -= .120
    parent_meshes(mesh_objects()-before,key+'_ForkModel',fork)
    bake_wheel(key,'FL',(0,front,r),r,.177,0,'bike',fork)
    bake_wheel(key,'RL',(0,rear,r),r,.192,0,'bike')
    before = mesh_objects()
    rider = create_empty(key+'_Rider',parent=export_root)
    sphere('Riding hips',(0,.262,1.034),(.184,.19,.14),RIDER)
    sphere('Leaning riding torso',(0,.114,1.258),(.184,.14,.29),RIDER).rotation_euler.x = -.37
    sphere('Helmet',(0,-.006,1.585),(.181,.166,.188),HELMET)
    sphere('Visor',(0,-.120,1.587),(.151,.073,.100),GLASS)
    for side in (-1,1):
        line('Rider arm',[(side*.13,.045,1.378),(side*.235,-.048,1.299),(side*.339,-.333,1.278)],.058,RIDER)
        sphere('Glove',(side*.349,-.338,1.286),(.061,.053,.064),DARK)
        line('Rider leg',[(side*.098,.299,1.038),(side*.262,.006,.780),(side*.257,.057,.414)],.074,RIDER)
        sphere('Boot',(side*.257,.05,.413),(.075,.131,.065),DARK)
    pieces = mesh_objects()-before
    bpy.context.view_layer.update()
    runtime.extend([rider,merge_node(pieces,key+'_RidingFigure',rider)])
    for ob in pieces:
        ob.parent = rider
    return dict(size=[.85,1.342,2.143],wheelbase=1.403,radius=r)


# Keep the raw model parts and pivot hierarchy in the .blend. Each export is
# baked by material and part, with separate runtime wheel transforms.
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
bpy.context.preferences.filepaths.save_version = 0
metadata = {}
EXPORT.mkdir(exist_ok=True,parents=True)
for i,key in enumerate(IDS):
    collection = bpy.data.collections.new(key)
    scene.collection.children.link(collection)
    paint = mat(key+' matched enamel',BODY_COLORS[i],.67,path=PAINT/(key+'_body.png'))
    export_root = create_empty(key)
    runtime = [export_root]
    metadata[key] = build_car(key,DESIGNS[i],paint) if i<len(DESIGNS) else build_bike(key,paint)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in runtime:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = export_root
    bpy.ops.export_scene.gltf(filepath=str(EXPORT/(key+'.glb')),export_format='GLB',use_selection=True,
                              export_animations=False,export_yup=True)
    for ob in runtime:
        if ob.type=='MESH':
            bpy.data.objects.remove(ob,do_unlink=True)
    export_root.location = ((i%5)*6.0,(i//5)*-7.5,0)
    print('FLEET',key,metadata[key])

for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            space = area.spaces.active
            space.shading.color_type = 'MATERIAL'
            space.region_3d.view_location = (12,-7.5,.4)
            space.region_3d.view_distance = 36
            space.region_3d.view_rotation = Vector((.59,-.76,.75)).to_track_quat('Z','Y')
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'sources/vehicles/fleet.blend'),compress=True)
(EXPORT/'geometry.gd').write_text('# Generated by tools/blender/build_vehicles.py. Metres.\nextends RefCounted\n\nconst SIZES := '+json.dumps(metadata,indent=2)+'\n')
