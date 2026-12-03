"""Build the Alpha Sandbox fleet in metres, Blender forward along -Y."""

from pathlib import Path
from math import atan2, cos, sin, sqrt, pi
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
 (1.84,4.52,1.67,.343,.215,-.285,.290,[.72,.84,.945,.99,.97,.99,.94,.87],[-.245,-.105,.050,.105],'pickup'),
 (1.79,3.54,1.81,.393,.235,-.294,.282,[.87,.94,.98,1.06,1.06,1.06,1.04,.97],[-.21,-.105,.36,.465],'trail'),
 (1.77,4.49,1.49,.304,.19,-.293,.275,[.641,.74,.825,.905,.91,.89,.87,.82],[-.26,-.102,.354,.466],'wagon'),
 (1.92,4.44,1.79,.357,.22,-.278,.273,[.79,.915,1.01,1.06,1.075,1.07,1.028,.93],[-.272,-.09,.332,.466],'suv'),
 (1.99,4.86,2.13,.345,.225,-.318,.275,[.775,.92,1.04,1.10,1.08,1.08,1.08,1.0],[-.370,-.186,.415,.477],'workvan'),
 (1.61,3.48,1.43,.284,.173,-.287,.278,[.61,.704,.789,.846,.837,.835,.806,.742],[-.27,-.095,.250,.432],'hatch'),
 (1.61,3.25,1.51,.278,.175,-.30,.287,[.598,.710,.811,.873,.883,.864,.819,.738],[-.298,-.105,.225,.448],'city'),
 (1.79,4.38,1.46,.304,.191,-.283,.290,[.683,.75,.832,.878,.889,.862,.805,.727],[-.256,-.086,.16,.30],'sedan'),
 (1.96,4.96,1.325,.317,.194,-.301,.308,[.603,.664,.732,.755,.774,.786,.81,.768],[-.217,-.086,.163,.281],'low'),
 (1.94,4.64,1.43,.334,.221,-.286,.282,[.665,.764,.86,.906,.908,.904,.869,.792],[-.147,-.008,.141,.327],'muscle'),
 (1.93,4.23,1.29,.306,.23,-.293,.284,[.485,.601,.754,.861,.884,.867,.811,.714],[-.214,-.010,.149,.365],'sport'),
 (1.83,4.39,1.61,.313,.193,-.290,.281,[.691,.784,.86,.928,.929,.905,.865,.783],[-.248,-.079,.160,.310],'taxi'),
 (1.78,3.72,1.97,.309,.205,-.315,.275,[.686,.814,.945,1.00,1.007,1.02,1.026,.941],[-.379,-.168,.376,.468],'delivery'),
 (1.90,4.45,1.77,.326,.208,-.325,.287,[.676,.794,.925,1.012,1.035,1.027,1.003,.928],[-.375,-.156,.305,.467],'minivan'),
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
GLASS = mat('Blue gray glass',(73,105,127),.36,.06)
SKY = mat('Glass sky tone',(112,142,155),.45)
LAMP = mat('Warm lamp lenses',(255,231,173),.47)
AMBER = mat('Amber indicators',(241,150,55),.55)
TAIL = mat('Red lenses',(192,61,57),.48)
SEAT = mat('Brown saddle',(107,67,48),.82)
RIDER = mat('Rider coveralls',(237,225,199),.88)
HELMET = mat('Warm helmet',(248,233,196),.57)
TRIM = mat('Cream enamel',(219,201,164),.64)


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
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,location=p)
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
            return samples[i]*(1-f)+samples[i+1]*f
    return samples[-1]


def build_hull(w,l,samples,axles,r,paint,style):
    ys = [-.5*l+i*l/36 for i in range(37)]
    verts,uv = [],[]
    floor = .226 if style not in ('low','sport') else .123
    for y in ys:
        t = y/l
        taper = 1.0-((.10 if style not in ('sport','city','hatch') else .21)*max(0,(abs(t)-.38)/.12)**1.8)
        top = point_on(samples,t)
        clearance = r+(.038 if style not in ('trail','pickup','suv') else .062)
        arch = max(floor, max((r+sqrt(max(0,clearance**2-(a-y)**2)) if abs(a-y)<clearance else floor for a in axles)))
        arch = min(arch,top-.105)
        profile = [(0,floor),(.73,floor),(.94,arch),(1,max(arch+.031,top-.215)),(.99,max(arch+.058,top-.11)),
                   (.87,top-.023),(.59,top+.018),(0,top+.036)]
        profile += [(-x,z) for x,z in profile[-2:0:-1]]
        for i,(x,z) in enumerate(profile):
            verts.append((x*w*.5*taper,y,z))
            uv.append(((y/l+.5)*3,i/len(profile)*2))
    n = len(profile)
    faces = [tuple(reversed(range(n))),tuple(range((len(ys)-1)*n,len(ys)*n))]
    faces += [(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i)
              for j in range(len(ys)-1) for i in range(n)]
    return mesh('Shaped body with open wheel arches',verts,faces,paint,uv=uv,closed=True)


def patch(name,corners,material,away):
    verts = [Vector(v) for v in corners]
    if (verts[1]-verts[0]).cross(verts[2]-verts[0]).dot(Vector(away))<0:
        verts.reverse()
    return mesh(name,verts,[tuple(range(len(verts)))],material,smooth=False)


def cabin(w,l,h,steps,samples,render_paint,style):
    y0,y1,y2,y3 = [v*l for v in steps]
    rear = .81 if style in ('wagon','suv','trail','workvan','delivery','minivan') else .70
    top_width = w*(.395 if style in ('trail','workvan','delivery') else .355)
    if style in ('city','sport','muscle'):
        top_width *= .91
    ys = (y0,y1,y2,y3)
    # Rings run from the sill to the roof crown. Changing station spacing and
    # rear rakes gives the different bodies their characteristic silhouettes.
    rings = []
    for idx,y in enumerate(ys):
        base = point_on(samples,y/l)-.003
        crown = (base+.084 if idx in (0,3) else h-(.018 if idx==2 else .0))
        belt = w*(.432 if idx!=3 else rear*.52)
        top = top_width*(.975 if idx>=2 else 1.0)
        if idx in (0,3):
            top = belt*.93
        rings.append([(-belt,y,base),(-top,y,crown-.042),(0,y,crown),
                      (top,y,crown-.042),(belt,y,base),(0,y,base-.027)])
    verts = [v for ring in rings for v in ring]
    faces = [tuple(reversed(range(6))),tuple(range(18,24))]
    faces += [(j*6+i,j*6+(i+1)%6,(j+1)*6+(i+1)%6,(j+1)*6+i) for j in range(3) for i in range(6)]
    mesh('Shaped glasshouse',verts,faces,render_paint,rounded=.021,closed=True)

    def surf(a,b,c,d,u,v):
        return Vector(a).lerp(Vector(b),u).lerp(Vector(d).lerp(Vector(c),u),v)

    for j in (0,2):
        near,far = rings[j],rings[j+1]
        if j==2 and style in ('workvan','delivery'):
            continue
        for side in (-1,1):
            top_i = 1 if side<0 else 3
            a,b,c,d = near[2],near[top_i],far[top_i],far[2]
            offset = Vector((0,-.013 if j==0 else .015,.013))
            params = ((.018,.12),(.91,.14),(.91,.89),(.018,.91))
            patch('Wraparound windshield' if j==0 else 'Rear glass',
                  [surf(a,b,c,d,u,v)+offset for u,v in params],GLASS,(0,-1 if j==0 else 1,1))
            if j==0:
                patch('Windshield soft band',[surf(a,b,c,d,u,v)+offset*1.10
                      for u,v in ((.05,.72),(.88,.70),(.88,.80),(.05,.81))],SKY,(0,-1,1))
    for side in (-1,1):
        bot,top = (0,1) if side<0 else (4,3)
        if style in ('workvan','delivery'):
            segments = [(0,.24,.89),(1,.035,.29 if style=='workvan' else .34)]
        elif style in ('wagon','suv','minivan','trail'):
            segments = [(0,.25,.96),(1,.023,.47),(1,.50,.96),(2,.04,.68)]
        else:
            segments = [(0,.20,.95),(1,.025,.59),(1,.64,.95),(2,.05,.62)]
        for j,start,end in segments:
            a,b = rings[j][bot],rings[j+1][bot]
            c,d = rings[j+1][top],rings[j][top]
            corners = [surf(a,b,c,d,u,v)+Vector((.017*side,0,0)) for u,v in
                       ((start,.14),(end,.14),(end,.84),(start,.84))]
            patch('Window glass',corners,GLASS,(side,0,0))
            sheen = [surf(a,b,c,d,u,v)+Vector((.019*side,0,0)) for u,v in
                     ((start+.01,.69),(end-.012,.69),(end-.01,.79),(start+.01,.79))]
            patch('Small glass tone',sheen,SKY,(side,0,0))
    return ys


def arch_trim(w,axle,r,track,style):
    border = FRAME if style in ('pickup','trail','suv','delivery','workvan') else CHROME if style=='low' else track
    for side in (-1,1):
        points = [(side*w*.472,axle+cos(theta)*(r+.050),r+sin(theta)*(r+.045))
                  for theta in [i*pi/12 for i in range(13)]]
        line('Wheel arch piping',points,.035 if style in ('trail','suv') else .018,border)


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
        cylinder('White wall',(center,0,0),(center+side*.014,0,0),r*.784,r*.784,WHITEWALL)
    if style=='bike':
        for s in (-1,1):
            x = s*width*.45
            for i in range(9):
                theta = i*2*pi/9
                cylinder('Spoke',(x,0,0),(x,cos(theta)*r*.77,sin(theta)*r*.77),.011,.011,RIM,8)
    else:
        cylinder('Wheel face',(center,0,0),(center+side*.022,0,0),r*.63,r*.63,RIM)
    cylinder('Cast hub',(center+side*.022,0,0),(center+side*.037,0,0),r*.285,r*.29,CHROME)
    if style in ('trail','bike'):
        for index in range(14):
            a = index*2*pi/14
            rib = cube('Block tread',(0,cos(a)*r*.977,sin(a)*r*.977),(width*.81,r*.21,.028),TREAD,.01)
            rib.rotation_euler.x = a-pi/2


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


def bake_wheel(key,label,p,r,width,side,style):
    before = mesh_objects()
    wheel_parts(r,width,side,style)
    pieces = mesh_objects()-before
    wheel = create_empty(key+'_Wheel'+label,p,export_root)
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


def build_car(key,design,paint):
    w,l,h,r,t,front,rear,samples,steps,style = design
    axles = (front*l,rear*l)
    build_hull(w,l,samples,axles,r,paint,style)
    ys = cabin(w,l,h,steps,samples,paint,style)
    for axle in axles:
        arch_trim(w,axle,r,paint,style)
    nose,tail = -.5*l,.5*l
    z_front,z_tail = samples[0],samples[-1]
    bar_mat = CHROME if style in ('low','muscle','wagon') else FRAME
    cube('Front bumper',(0,nose-.006,z_front-.235),(w*.86,.22,.175),bar_mat,.075)
    cube('Rear bumper',(0,tail+.012,z_tail-.220),(w*.87,.18,.165),bar_mat,.064)
    cube('Intake surround',(0,nose-.020,z_front-.087),(w*(.46 if style!='trail' else .53),.063,.178),FRAME,.039)
    if style=='trail':
        for g in range(-3,4):
            cube('Vertical grille slot',(g*w*.047,nose-.054,z_front-.084),(.035,.024,.13),DARK,.012)
    else:
        for g in (-1,0,1):
            cube('Horizontal grille slot',(0,nose-.057,z_front-.081+g*.037),(w*.37,.016,.018),DARK,.005)
    for sign in (-1,1):
        if style in ('low','muscle','trail','city'):
            lights = (w*.35,w*.26) if style in ('low','muscle') else (w*.35,)
            for x in lights:
                rad = .081 if len(lights)>1 else .113
                cylinder('Round headlamp bezels',(sign*x,nose+.019,z_front-.067),(sign*x,nose-.064,z_front-.067),rad+.024,rad+.015,CHROME)
                cylinder('Rounded beam lenses',(sign*x,nose-.064,z_front-.067),(sign*x,nose-.079,z_front-.067),rad,rad*.96,LAMP)
        else:
            lamp = cube('Headlamp',(sign*w*.329,nose-.022,z_front-.059),(w*.195,.073,.154 if style!='sport' else .106),LAMP,.049)
            lamp.rotation_euler.y = sign*(.24 if style=='sport' else .046)
        cube('Corner indicator',(sign*w*.383,nose-.025,z_front-.172),(.148,.06,.073),AMBER,.021)
        tail_h = .257 if style in ('delivery','workvan','minivan') else .111
        cube('Tail lamp',(sign*w*.334,tail+.012,z_tail-.069),(w*.158,.056,tail_h),TAIL,.048)
        mirror_y = ys[0]+l*.127
        mirror_z = point_on(samples,mirror_y/l)+.16
        cube('Mirror arm',(sign*w*.485,mirror_y,mirror_z),(.17,.115,.049),FRAME,.02)
        cube('Color mirror',(sign*w*.534,mirror_y,mirror_z+.034),(.20,.17,.134),paint,.059)
        cube('Mirror insert',(sign*w*.548,mirror_y+.085,mirror_z+.035),(.149,.020,.071),GLASS,.024)
        for y in ([ys[1]+.27] if style in ('low','sport','muscle','city','hatch','pickup') else [ys[1]+.25,(ys[1]+ys[2])*.5+.29]):
            pos = point_on(samples,y/l)-.129
            cube('Door pull',(sign*w*.501,y,pos),(.034,.144,.045),CHROME,.016)
        rocker = cube('Rocker molding',(sign*w*.469,0,max(.30,r*.82)),(.075,l*.43,.117),bar_mat,.029)
        if style=='workvan' or style=='delivery':
            cube('Cargo rail',(sign*w*.487,l*.161,samples[4]-.14),(.065,l*.47,.065),paint,.024)
        if style=='taxi':
            for j in range(9):
                cube('Taxi belt check',(sign*w*.501,(-4+j)*.145,.619+(j%2)*.066),(.031,.143,.065),DARK,.008)
        if style=='minivan':
            cube('Ivory lower trim',(sign*w*.479,.0,.593),(.084,l*.48,.176),TRIM,.038)
        if style=='low':
            fin = cube('Rear fin',(sign*w*.439,tail-l*.086,z_tail+.094),(.12,l*.162,.235),paint,.053)
            fin.rotation_euler.x = .18
        if style=='sport':
            cube('Side air intake',(sign*w*.490,l*.145,.702),(.076,.48,.235),FRAME,.053)
            cube('Rear wing supports',(sign*w*.24,tail-.29,z_tail+.221),(.119,.141,.27),paint,.041)
    cube('Front plate',(0,nose-.123,z_front-.215),(.28,.019,.092),WHITEWALL,.013)
    cube('Rear plate',(0,tail+.076,z_tail-.116),(.35,.030,.105),WHITEWALL,.017)
    if style in ('wagon','suv','minivan'):
        for side in (-1,1):
            for y in (ys[1]+.15,ys[2]-.16):
                cube('Rack stand',(side*w*.273,y,h+.046),(.10,.19,.12),FRAME,.028)
            cube('Roof rail',(side*w*.273,(ys[1]+ys[2])*.5,h+.118),(.101,ys[2]-ys[1]-.12,.078),FRAME,.032)
    if style=='pickup':
        # The bed has real raised sides, a tailgate and a dark load floor.
        bottom,back = ys[3]+.025,tail-.078
        cube('Open load floor',(0,(bottom+back)*.5,1.009),(w*.81,back-bottom,.043),FRAME,.015)
        for side in (-1,1):
            cube('Pickup bed rails',(side*w*.421,(bottom+back)*.5,1.146),(.17,back-bottom,.25),paint,.067)
        cube('Tailgate',(0,back,1.143),(w*.91,.119,.265),paint,.061)
    if style=='muscle':
        cube('Ram air hood scoop',(0,-l*.315,.902),(.67,.68,.197),paint,.065)
        cube('Dark hood scoop intake',(0,-l*.315-.344,.939),(.48,.025,.077),DARK,.018)
    if style=='sport':
        cube('Rear wing',(0,tail-.28,z_tail+.36),(w*.87,.22,.089),paint,.043)
    if style=='taxi':
        cube('Taxi roof lamp shell',(0,ys[1]+.2,h+.132),(.54,.30,.191),AMBER,.08)
        badge(key,(0,ys[1]+.039,h+.135),0,.78)
    else:
        # The ImageGen-painted enamel insert is readable on a side-facing badge.
        badge(key,(w*.495,l*.032,point_on(samples,.032)-.148),pi/2,.67 if style in ('city','hatch') else .87)
    pieces = mesh_objects()
    bpy.context.view_layer.update()
    runtime.append(merge_node(pieces,key+'_Body',export_root))
    for ob in pieces:
        ob.parent = export_root
    for label,y in [('F',axles[0]),('R',axles[1])]:
        for side,letter in [(-1,'L'),(1,'R')]:
            bake_wheel(key,label+letter,(side*(w*.5-t*.34),y,r),r,t,side,style)
    return dict(size=[round(w,3),round(h,3),round(l,3)],wheelbase=round(axles[1]-axles[0],3),radius=r)


def build_bike(key,paint):
    r=.351
    front,rear=-.717,.686
    for side in (-1,1):
        line('Tubular diamond frame',[(side*.126,-.34,1.095),(side*.151,-.29,.50),(side*.186,.05,.308),
              (side*.145,.25,.865),(side*.126,-.34,1.095)],.039,FRAME)
        line('Swingarm',[(side*.16,-.02,.405),(side*.109,rear,r)],.038,FRAME)
        cylinder('Rear suspension',(side*.148,.39,.825),(side*.11,.57,.415),.043,.038,CHROME)
        for j in range(4):
            z=.51+j*.047
            cube('Cooling fins',(0,-.176,z),(.409,.337,.019),RIM,.008)
    cube('Engine block',(0,-.103,.484),(.350,.453,.310),FRAME,.065)
    for side in (-1,1):
        cylinder('Rounded crankcase',(side*.16,.027,.419),(side*.218,.027,.419),.126,.123,DARK)
        cylinder('Rider foot peg',(side*.20,.09,.398),(side*.315,.09,.398),.035,.035,DARK)
    tank = sphere('Round two-tone tank',(0,-.23,.984),(.287,.444,.222),paint)
    tank.rotation_euler.x = -.105
    for side in (-1,1):
        sphere('Ochre tank inset',(side*.236,-.253,.983),(.064,.285,.143),AMBER)
        badge(key,(side*.279,-.253,.984),pi/2 if side>0 else -pi/2,.66)
    cylinder('Fuel cap',(0,-.24,1.160),(0,-.24,1.207),.061,.060,DARK)
    saddle = cube('Rounded saddle',(0,.393,.936),(.407,.718,.146),SEAT,.062)
    saddle.rotation_euler.x = .085
    for i in range(5):
        cube('Saddle rib',(0,.148+i*.111,1.009+i*.007),(.34,.026,.027),SEAT,.009)
    for cy,z0 in [(front,.48),(rear,.45)]:
        points = [(0,cy+cos(t)*(r+.083),z0+sin(t)*(r+.04)) for t in (0.32,.56,.81,1.08,1.34,1.63,1.9,2.18,2.45,2.67)]
        for a,b in zip(points,points[1:]):
            diff = Vector(b)-Vector(a)
            ring = cube('Raised mudguard',(Vector(a)+Vector(b))*.5,(.247,diff.length+.031,.038),paint,.015)
            ring.rotation_euler.x = atan2(diff.z,diff.y)
    for side in (-1,1):
        line('Angled telescopic fork',[(side*.109,front,r),(side*.148,-.536,.801),(side*.153,-.365,1.132)],.041,CHROME)
        line('Wide tubular handlebar',[(0,-.357,1.124),(side*.218,-.393,1.205),(side*.386,-.335,1.229)],.027,CHROME)
        cylinder('Handle grip',(side*.287,-.345,1.221),(side*.420,-.327,1.230),.034,.034,SEAT)
    cylinder('Headlamp housing',(0,-.415,1.039),(0,-.593,1.065),.132,.141,FRAME)
    cylinder('Round cream lens',(0,-.587,1.064),(0,-.616,1.075),.108,.109,LAMP)
    for x in (-.053,.053):
        cylinder('Protective grille',(x,-.625,.977),(x,-.637,1.155),.010,.010,FRAME,8)
    for z in (1.027,1.099):
        cylinder('Protective grille',(-.092,-.633,z),(.092,-.633,z),.010,.010,FRAME,8)
    line('Curved exhaust',[(.22,-.269,.542),(.244,-.414,.384),(.253,-.276,.256),(.256,.201,.314),(.245,.610,.507)],.046,RIM)
    cylinder('Raised silencer',(.259,.205,.320),(.261,.730,.559),.077,.069,CHROME)
    cube('Back lamp',(0,.885,.766),(.207,.099,.098),TAIL,.039)
    pieces = mesh_objects()
    bpy.context.view_layer.update()
    runtime.append(merge_node(pieces,key+'_Body',export_root))
    for ob in pieces:
        ob.parent = export_root
    bake_wheel(key,'FL',(0,front,r),r,.177,0,'bike')
    bake_wheel(key,'RL',(0,rear,r),r,.192,0,'bike')
    before = mesh_objects()
    rider = create_empty(key+'_Rider',parent=export_root)
    sphere('Riding hips',(0,.262,1.034),(.184,.19,.14),RIDER)
    sphere('Leaning riding torso',(0,.114,1.258),(.184,.14,.29),RIDER).rotation_euler.x = -.37
    sphere('Helmet',(0,-.006,1.585),(.181,.166,.188),HELMET)
    sphere('Visor',(0,-.120,1.587),(.151,.073,.100),GLASS)
    for side in (-1,1):
        line('Rider arm',[(side*.13,.045,1.378),(side*.235,-.048,1.299),(side*.339,-.333,1.232)],.058,RIDER)
        sphere('Glove',(side*.349,-.338,1.237),(.061,.053,.064),DARK)
        line('Rider leg',[(side*.098,.299,1.038),(side*.262,.006,.780),(side*.257,.057,.414)],.074,RIDER)
        sphere('Boot',(side*.257,.05,.413),(.075,.131,.065),DARK)
    pieces = mesh_objects()-before
    bpy.context.view_layer.update()
    runtime.extend([rider,merge_node(pieces,key+'_RidingFigure',rider)])
    for ob in pieces:
        ob.parent = rider
    return dict(size=[.85,1.284,2.143],wheelbase=1.403,radius=r)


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
