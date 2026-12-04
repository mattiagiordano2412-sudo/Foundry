"""Build the Alpha Sandbox fleet in metres, Blender forward along -Y."""

from pathlib import Path
from math import cos, sin, sqrt, pi
import json
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
EXPORT = ROOT / 'assets/vehicles'
PAINT = HERE / 'sources/vehicles/paint'
sys.path.insert(0,str(HERE/'vehicle_pipeline'))
from paintable import panel, material_for, IDS
from car_sections import BODY, CAB, WINDSHIELDS
from front_surface import add_nose, border, mapping, soften_ring
from nose_profiles import NOSES
from coachwork_profiles import BONNET_BLEND, SIDE_WINDOWS, TAILS
from colors import PAINT as BODY_COLORS

# Width, length, roof height, tire radius, tire width, front and rear axle
# offsets, profile samples, glasshouse stations, and physical trim family.
DESIGNS = [
 (1.86,3.97,1.98,.386,.244,-.289,.292,[1.145,1.146,1.150,1.150,1.075,1.074,1.056,1.033],[-.254,-.194,.036,.076],'pickup'),
 (1.82,3.30,1.97,.453,.288,-.301,.292,[1.305,1.298,1.275,1.219,1.147,1.145,1.13,1.108],[-.200,-.158,.421,.476],'trail'),
 (1.75,4.35,1.665,.320,.181,-.294,.277,[.901,.901,.903,.915,.913,.895,.876,.853],[-.255,-.137,.385,.466],'wagon'),
 (1.95,3.81,2.13,.410,.254,-.278,.277,[1.284,1.282,1.264,1.238,1.224,1.206,1.181,1.116],[-.268,-.145,.368,.450],'suv'),
 (2.02,4.35,2.36,.367,.229,-.327,.269,[1.000,1.119,1.186,1.193,1.196,1.189,1.176,1.14],[-.411,-.276,.433,.490],'workvan'),
 (1.62,3.17,1.55,.305,.178,-.302,.287,[.810,.825,.858,.878,.873,.854,.832,.800],[-.313,-.133,.304,.441],'hatch'),
 (1.54,2.61,1.71,.283,.178,-.329,.30,[.658,.772,.898,.932,.922,.864,.803,.701],[-.428,-.139,.180,.480],'city'),
 (1.78,3.78,1.67,.323,.187,-.295,.286,[.902,.921,.953,.964,.959,.949,.930,.887],[-.292,-.111,.152,.348],'sedan'),
 (2.00,4.72,1.40,.339,.203,-.309,.309,[.810,.812,.818,.822,.821,.838,.845,.821],[-.206,-.064,.153,.273],'low'),
 (1.96,4.18,1.60,.379,.271,-.298,.287,[.982,.990,1.012,1.068,1.059,1.052,1.010,.950],[-.161,-.031,.171,.318],'muscle'),
 (1.94,3.52,1.455,.347,.252,-.298,.290,[.748,.804,.861,.887,.889,.933,.919,.813],[-.266,-.007,.132,.368],'sport'),
 (1.86,3.85,1.88,.337,.211,-.288,.286,[.935,.956,.984,1.002,.999,.994,.973,.925],[-.228,-.066,.172,.315],'taxi'),
 (1.73,3.20,2.06,.321,.204,-.327,.279,[.927,1.027,1.102,1.103,1.089,1.079,1.064,1.021],[-.407,-.263,.421,.478],'delivery'),
 (1.88,3.87,1.98,.339,.206,-.324,.282,[.788,.935,1.056,1.086,1.079,1.062,1.036,.972],[-.447,-.187,.362,.492],'minivan'),
]
# Cowl and header stations follow the hood length in the concept. Roof height
# offsets change the visible silhouette without moving axle or collision anchors.
FRONT_CABINS = {
    'pickup': (-.228,-.159,-.103), 'trail': (-.196,-.124,-.043),
    'wagon': (-.231,-.101,-.095), 'suv': (-.234,-.094,-.161),
    'workvan': (-.360,-.193,-.095), 'hatch': (-.284,-.092,-.088),
    'city': (-.380,-.136,-.048), 'sedan': (-.249,-.063,-.098),
    'low': (-.190,-.031,.003), 'muscle': (-.154,-.008,-.038),
    'sport': (-.246,.004,-.100), 'taxi': (-.180,-.020,-.188),
    'delivery': (-.357,-.205,-.122), 'minivan': (-.387,-.140,-.135),
}

# Track-width correction, leading-edge setback in metres and the fraction
# of that setback carried into the cowl. Axle positions along the car stay fixed.
FRONT_STANCE = {
    'pickup': (.846,.292,.83), 'trail': (.983,-.015,.15),
    'wagon': (.899,.278,.90), 'suv': (.859,.292,.94),
    'workvan': (.859,.265,.77), 'hatch': (.857,.181,.71),
    'city': (.906,.149,.92), 'sedan': (.889,.197,1.05),
    'low': (.959,.108,.98), 'muscle': (.947,.036,.80),
    'sport': (.872,.083,.50), 'taxi': (.858,.255,.88),
    'delivery': (.830,.191,.76), 'minivan': (.811,.190,.71),
}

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
ARCH_GREY = mat('Textured grey off-road flares',(75,79,76),.89)
WINDOW_SEAL = mat('Window seals',(48,55,61),.86)
DASHBOARD = mat('Molded anthracite dashboard',(38,45,51),.89)
MOLD = mat('Pressed dark seam',(71,72,72),.83)
REFLECTOR = mat('Reflector core',(255,242,207),.28)
REVERSE = mat('Reverse lens',(205,212,206),.44)
BLACK = mat('Deep recess',(25,29,32),.93)
GRILLE_WALL = mat('Matte cavity walls',(45,47,45),.87)
UNDERBODY = mat('Dusty dark underbody',(56,53,49),.93)
STEEL = mat('Warm brushed exhaust alloy',(163,148,132),.43,.30)
LAMP = mat('Warm lamp lenses',(255,231,173),.47)
LENS_CORE = mat('Pale fluted reflector',(195,176,139),.49)
BUMPER_PLASTIC = mat('Textured dark bumper',(57,60,58),.88)
BUMPER_GREY = mat('Satin grey bumper',(139,141,136),.73)
AMBER = mat('Amber indicators',(241,150,55),.55)
TAIL = mat('Tail brake lens',(174,43,38),.38)
REAR_REFLECTOR = mat('Lower passive red reflector',(142,47,37),.50)
SEAT = mat('Brown saddle',(107,67,48),.82)
RIDER = mat('Rider coveralls',(237,225,199),.88)
HELMET = mat('Warm helmet',(248,233,196),.57)
TRIM = mat('Cream enamel',(219,201,164),.64)
UPHOLSTERY = mat('Warm tan upholstery',(143,117,87),.86)
FABRIC = mat('Graphite seat fabric',(72,76,80),.91)
BIKE_RIM = mat('Dark anodized wheel alloy',(75,77,79),.65,.18)
WINDSCREEN = mat('Tinted laminated windscreen',(121,154,174),.40)
SIDE_TINT = mat('Smoked glass on cargo and sport',(105,130,144),.40)
for material,alpha in ((WINDSCREEN,.37),(SIDE_TINT,.57)):
    material.node_tree.nodes['Principled BSDF'].inputs['Alpha'].default_value = alpha
    if hasattr(material,'surface_render_method'):
        material.surface_render_method = 'BLENDED'
    else:
        material.blend_method = 'BLEND'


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
        if collection.name!='scrambler':
            thickness = min(max(p[i] for p in verts)-min(p[i] for p in verts) for i in range(3))
            rounded = min(rounded,thickness*.34)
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


def line(name,points,width,material):
    if collection.name=='scrambler':
        for a,b in zip(points,points[1:]):
            cylinder(name,a,b,width,width,material,8)
        return
    path = [Vector(point) for point in points]
    size = 8
    verts = []
    radial = None
    for i,point in enumerate(path):
        tangent = (path[min(len(path)-1,i+1)]-path[max(0,i-1)]).normalized()
        if radial is None:
            seed = Vector((0,0,1)) if abs(tangent.z)<.87 else Vector((0,1,0))
            radial = tangent.cross(seed).normalized()
        radial = (radial-tangent*radial.dot(tangent)).normalized()
        normal = tangent.cross(radial)
        for k in range(size):
            angle = 2*pi*k/size
            verts.append(point+width*(cos(angle)*radial+sin(angle)*normal))
    last = (len(path)-1)*size
    faces = [tuple(reversed(range(size))),tuple(range(last,last+size))]
    faces += [(j*size+i,j*size+(i+1)%size,(j+1)*size+(i+1)%size,(j+1)*size+i)
             for j in range(len(path)-1) for i in range(size)]
    return mesh(name,verts,faces,material,closed=True)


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


def section_interpolate(points, at):
    for (a,start),(b,end) in zip(points,points[1:]):
        if at<=b:
            return Vector(start).lerp(Vector(end),(at-a)/(b-a))
    return Vector(points[-1][1])


def shell_width(t,axles,length,style):
    widths = BODY[style][0]
    stations = (-.5,axles[0]/length,-.145,.135,axles[1]/length,.5)
    points = list(zip(stations,[(width,0) for width in widths]))
    return section_interpolate(points,t).x


def build_hull(w,l,samples,axles,r,paint,style):
    # Build the exposed face as the first cross-section of the body.
    # Loft the turn into the fenders and hood over the front overhang.
    _,setback,_ = FRONT_STANCE[style]
    nose = -.5*l+setback
    points = border(w,style)
    place = mapping(w,nose,style)
    leading = [place(*point) for point in points]
    verts = list(leading)
    uv = [(x/w+.5,z*.8) for x,_,z in leading]
    sill = {'trail':.415,'pickup':.332,'suv':.340,'workvan':.275,'delivery':.265,
            'low':.122,'sport':.121,'city':.185}.get(style,.231)
    section = BODY[style][1:]
    ys = [nose + i*(l-setback)/44 for i in range(1,45)]
    transition,shoulder_rise,_ = NOSES[style].loft
    join = l*transition
    tail = TAILS[style]
    upper_profile = max(point.z for point in leading)

    def back(x,z):
        corner = min(1,abs(x)/(w*.5))
        top = max(0,min(1,(z-samples[-1]+.23)/.25))
        return tail.sweep*corner**2.7 + tail.rake*top**2

    for y in ys:
        t = y/l
        taper = shell_width(t,axles,l,style)
        top = point_on(samples,t)
        travel = min(1,(y-nose)/join)
        hood_weight = sin(pi*travel)**1.17
        top += max(0,upper_profile-top)*BONNET_BLEND[style]*hood_weight
        end_rise = .144 if style in ('pickup','suv','trail','workvan','delivery') else .103
        floor = sill+end_rise*max(0,(abs(t)-.368)/.132)**1.35
        # The lower nose rolls back into the subframe instead of continuing
        # towards the ground as a second vertical wall under the bumper.
        reach = axles[0]+l*.055
        front_lift = min(1,max(0,(reach-y)/(reach-nose)))
        floor = max(floor,sill+(NOSES[style].bottom-sill-.026)*front_lift**.61)
        clearance = r+(.085 if style in ('trail','pickup','suv') else .055)
        arch = max(floor,max((r+sqrt(clearance**2-(a-y)**2) if abs(a-y)<clearance else floor for a in axles)))
        arch = min(arch,top-.084)
        profile = [(0,floor),(section[0][0],floor+.025),(section[1][0],arch)]
        for x,z in section[2:]:
            profile.append((x,arch+(top-arch)*z))
        profile.append((0,top+.018))
        profile += [(-x,z) for x,z in profile[-2:0:-1]]
        ring = soften_ring([Vector((x*w*.5*taper,y,z)) for x,z in profile],curvature=.43)
        progress = min(1,(y-nose)/join)
        fade = (1-progress)**1.58
        for i,p in enumerate(ring):
            start = leading[i]
            p.x = p.x*(1-fade)+start.x*fade
            p.y += (start.y-nose)*(1-progress)
            rear_weight = min(1,max(0,(t-.5+tail.reach)/tail.reach))
            p.y -= back(p.x,p.z)*rear_weight**1.45
            if p.z>arch:
                lip = min(1,(p.z-arch)/max(.1,top-arch))
                p.z += shoulder_rise*sin(pi*progress)*abs(p.x/(w*.5))**2*lip
            p.z = p.z*(1-fade)+start.z*fade
            verts.append(p)
            side_uv = Vector(((y/l+.5)*3,i/len(ring)*2))
            uv.append(Vector(uv[i]).lerp(side_uv,min(1,progress*1.7)))
    n = len(points)
    faces = [(j*n+(i+1)%n,j*n+i,(j+1)*n+i,(j+1)*n+(i+1)%n)
              for j in range(len(ys)) for i in range(n)]
    materials = {'paint':paint,'cream':TRIM,'chrome':CHROME,'offroad':ARCH_GREY,
                 'plastic':BUMPER_PLASTIC,'grey':BUMPER_GREY,'trim':FRAME,'wall':GRILLE_WALL,
                 'dark':BLACK,'lens':LENS_CORE,'lens_dark':WINDOW_SEAL,'amber':AMBER,
                 'underbody':UNDERBODY}
    slots = [0]*len(faces)
    for j in range(len(ys)):
        for edge in (*range(4),*range(n-4,n)):
            slots[j*n+edge] = list(materials).index('underbody')
    rim = list(range(len(ys)*n,(len(ys)+1)*n))
    center = sum((verts[i] for i in rim),Vector())/n
    previous_scale = 1.0
    for scale in (.78,.50,.23):
        inner = []
        for i in rim:
            point = center.lerp(verts[i],scale/previous_scale)
            point.y = l*.5-back(point.x,point.z)
            inner.append(len(verts))
            verts.append(point)
        for i in range(n):
            j = (i+1)%n
            faces.append((rim[j],rim[i],inner[i],inner[j]))
            slots.append(0)
        rim,previous_scale = inner,scale
    center.y = l*.5-back(center.x,center.z)
    tip = len(verts)
    verts.append(center)
    for i in range(n):
        faces.append((rim[(i+1)%n],rim[i],tip))
        slots.append(0)
    add_nose(verts,faces,slots,points,w,nose,style,materials)
    uv.extend((x/w+.5,z*.8) for x,_,z in verts[len(uv):])
    body = mesh('Sculpted body with shaped front, inset optics and air ducts',verts,faces,paint,uv=uv)
    for material in list(materials.values())[1:]:
        body.data.materials.append(material)
    for polygon,slot in zip(body.data.polygons,slots):
        polygon.material_index = slot
    split_bumper(body,style,nose,l,materials)
    return body


def split_bumper(body,style,nose,length,materials):
    profile = NOSES[style]
    upper,finish = profile.bumper
    if finish=='body':
        return
    top = profile.bottom+upper*(profile.top-profile.bottom)
    extent = nose+min(.452,length*.137)
    low = profile.bottom+(.028 if style=='low' else .026)
    if style=='muscle':
        low = top-.065
    order = list(materials)
    paint_index = order.index('paint')
    bumper_index = order.index(finish)
    dark_index = order.index('underbody')
    cut = bmesh.new()
    cut.from_mesh(body.data)

    def cut_at(position,normal):
        parts = list(cut.verts)+list(cut.edges)+list(cut.faces)
        bmesh.ops.bisect_plane(cut,geom=parts,dist=.000002,plane_co=position,plane_no=normal)

    if style!='minivan':
        cut_at((0,extent,0),(0,1,0))
        cut_at((0,0,low),(0,0,1))
    cut_at((0,0,top),(0,0,1))
    for face in cut.faces:
        if face.material_index!=paint_index:
            continue
        center = face.calc_center_median()
        if style=='minivan':
            if center.z<top:
                face.material_index = bumper_index
        elif center.y<extent and center.z<top:
            if center.z>=low:
                face.material_index = bumper_index
            elif style not in ('muscle','low'):
                face.material_index = dark_index
    cut.to_mesh(body.data)
    cut.free()
    body.data.update()


def curved_patch(name,sample,material,away,cols=12,rows=5):
    verts = [Vector(sample(i/cols,j/rows)) for j in range(rows+1) for i in range(cols+1)]
    faces = []
    for j in range(rows):
        for i in range(cols):
            corners = (j*(cols+1)+i,j*(cols+1)+i+1,(j+1)*(cols+1)+i+1,(j+1)*(cols+1)+i)
            # Projection onto a sharp body edge can collapse two points.
            loop = []
            for corner in corners:
                if all((verts[corner]-verts[old]).length_squared>1e-12 for old in loop):
                    loop.append(corner)
            if len(loop)>=3:
                faces.append(tuple(loop))
    f = faces[len(faces)//2]
    if (verts[f[1]]-verts[f[0]]).cross(verts[f[-1]]-verts[f[0]]).dot(Vector(away))<0:
        faces = [tuple(reversed(face)) for face in faces]
    return mesh(name,verts,faces,material)


def cabin(w,l,h,steps,samples,render_paint,style):
    ys = [v*l for v in steps]
    cargo = style in ('workvan','delivery')
    belts,shoulder,roof,bow,camber,openings = CAB[style]
    roof_height = h - {'city':.034,'sport':.064,'taxi':.052,'muscle':.029}.get(style,0)
    crowns = [point_on(samples,steps[0])-.031,roof_height,
              roof_height-{'city':.119,'sport':.068,'minivan':.032}.get(style,.009),
              point_on(samples,steps[3])-.018]
    profile = ((0,(0,1.0)),(.52,(roof[0]*.78,1.0)),(.71,roof),
               (.844,shoulder),(.975,(.993,.133)),(1,(1,0)))

    def skin(segment,t,u):
        y = ys[segment]*(1-t)+ys[segment+1]*t
        if segment in (0,2):
            direction = -1 if segment==0 else 1
            y += direction*w*bow*(1-u*u)*sin(t*pi)
        if segment==2:
            tail = TAILS[style]
            closure = max(0,(steps[3]-.405)/.095)
            y -= closure*(tail.sweep*.86*abs(u)**1.8+tail.rake*.65)*t**3
        overlap = .070*((1-t)**3 if segment==0 else t**3 if segment==2 else 0)
        base = point_on(samples,y/l)-.028-overlap
        crown = crowns[segment]*(1-t)+crowns[segment+1]*t
        crown += (camber if segment==1 else bow*.5)*sin(t*pi)
        belt = (belts[segment]*(1-t)+belts[segment+1]*t)*w*.5
        roundness = {'city':3.3,'sport':3.9,'minivan':5.7}.get(style)
        if roundness:
            x,z = abs(u),max(0,1-abs(u)**roundness)**.62
        else:
            x,z = section_interpolate(profile,abs(u))
        return Vector((x*belt*(-1 if u<0 else 1),y,base+(crown-base)*z))

    # Fit the glass and the gasket to the same curved shell as the pillars.
    def glazing(label,shell,aperture,away,material,seal,radius):
        def edge(index,u):
            return ((u,0),(1,u),(1-u,1),(0,1-u))[index]

        normal = Vector(away).normalized()*.002
        scale = 1-radius*7
        for index in range(4):
            sections = 12 if index%2==0 else 8

            def surround(u,v):
                q,k = edge(index,u)
                x,y = aperture(q,k)
                return shell(q+(x-q)*v,k+(y-k)*v)

            def gasket(u,v):
                q,k = edge(index,u)
                x,y = aperture(q,k)
                inner_x,inner_y = aperture(.5+(q-.5)*scale,.5+(k-.5)*scale)
                return shell(x+(inner_x-x)*v,y+(inner_y-y)*v)+normal

            curved_patch(label+' painted surround',surround,render_paint,away,sections,3)
            curved_patch(label+' fitted gasket',gasket,seal,away,sections,2)
        curved_patch(label,lambda u,v:shell(*aperture(u,v)),material,away,12,8)

    high_edge,low_edge,front_taper,rear_taper,rounding = SIDE_WINDOWS[style]
    curved_patch('Continuous roof crown',lambda u,v:skin(1,u,(v*2-1)*high_edge),
                 render_paint,(0,0,1),20,22)
    for side in (-1,1):
        seal = CHROME if style=='low' else WINDOW_SEAL

        def side_patch(label,first,last,inner,outer):
            if last-first>=.001:
                curved_patch(label,lambda u,v:skin(1,first+(last-first)*u,side*(inner+(outer-inner)*v)),
                             render_paint,(side,0,0),12,8)

        side_patch('Painted window sill',0,1,low_edge,1)
        previous = 0
        for first,last in openings:
            side_patch('Structural window pillar',previous,first,high_edge,low_edge)

            def shell(u,v):
                return skin(1,first+(last-first)*u,side*(high_edge+(low_edge-high_edge)*v))

            def aperture(u,v):
                corner = max(0,(abs(2*u-1)-.69)/.31)**2
                lead = .038+front_taper*(1-v)*(.95 if first<.12 else .48)
                trail = .042+rear_taper*(1-v)*(.94 if last>.90 else .42)
                return lead+(1-lead-trail)*u,.054+rounding*corner+(.885-1.6*rounding*corner)*v

            glazing('Side glass',shell,aperture,(side,0,0),SIDE_TINT if cargo or style=='sport' else WINDSCREEN,
                    seal,.0085 if style=='low' else .0065)
            previous = last
        side_patch('Rear roof pillar and cargo panel',previous,1,high_edge,low_edge)

    def back_shell(u,v):
        return skin(2,v,2*u-1)

    if cargo:
        curved_patch('Closed rear cargo door skin',back_shell,render_paint,(0,1,0),28,16)
        split = .49 if style=='workvan' else .44
        top_edge = .14 if style=='workvan' else .19
        gate = [(.13,.88),(.103,.75),(.105,.32),(.151,top_edge),(.829,top_edge),
                (.892,.31),(.897,.77),(.861,.88),(.13,.88)]
        offset = Vector((0,.004,.001))
        line('Continuous rear cargo door shutline',[back_shell(u,v)+offset for u,v in gate],.005,MOLD)
        line('Cargo split between the two rear doors',
             [back_shell(split,top_edge+(.88-top_edge)*i/16)+offset for i in range(17)],.0052,MOLD)
        handle = back_shell(split+.095,.71)+Vector((0,.019,0))
        cube('Rear cargo release handle',handle,(.139,.037,.036),FRAME,.012)
        for side in (-1,1):
            for height in (.31,.71):
                hinge = back_shell(.5+side*.396,height)+Vector((0,.016,0))
                cube('Set-in cargo door hinge',hinge,(.051,.032,.069),render_paint,.011)
    else:
        window_width,window_height,corner,wrap = TAILS[style].glass

        def rear_aperture(u,v):
            round_corner = max(0,(abs(2*u-1)-.75)/.25)**2
            top = (1-window_height)*.49+corner*.43*round_corner
            bottom = top+window_height-corner*.81*round_corner
            span = window_width*(1-wrap+wrap*v)
            return .5+span*(u-.5),top+(bottom-top)*v

        glazing('Rear window',back_shell,rear_aperture,(0,1,1),SIDE_TINT,
                CHROME if style=='low' else WINDOW_SEAL,.0078 if style=='low' else .009)
        if style in ('wagon','hatch','city','suv','minivan','trail'):
            def rear_glass_point(u,v):
                return back_shell(*rear_aperture(u,v))+Vector((0,.005,.002))
            blade = [rear_glass_point(.28+i*.033,.755-.11*i/12) for i in range(13)]
            line('Rear window wiper',blade,.006,FRAME)

    widths,limits,corners,gasket_radius,tint,alpha = WINDSHIELDS[style]
    front_glass = mat("Windscreen "+style,tint,.29 if style in ('city','sport','minivan') else .35)
    front_glass.node_tree.nodes['Principled BSDF'].inputs['Alpha'].default_value = alpha
    front_glass.surface_render_method = 'BLENDED'

    def width_at(t):
        return widths[0]*(1-t)+widths[1]*t

    def aperture(q):
        corner = max(0,(abs(q)-.77)/.23)
        ease = 1-sqrt(max(0,1-corner*corner))
        return limits[0]+ease*corners[0],limits[1]-ease*corners[1]

    def windscreen(u,v,offset=0):
        q = u*2-1
        lower,upper = aperture(q)
        t = lower+(upper-lower)*v
        return skin(0,t,q*width_at(t))+Vector((0,-offset,offset*.38))

    for side in (-1,1):
        def pillar(u,t):
            at = width_at(t)
            return skin(0,t,side*(at+u*(1-at)))
        curved_patch('Formed body-colour A pillar',pillar,render_paint,(side,-1,1),10,16)
    for lower in (True,False):
        def surrounding_panel(u,v):
            q = u*2-1
            base,top = aperture(q)
            t = v*base if lower else top+(1-top)*v
            return skin(0,t,q*width_at(t))
        curved_patch('Scuttle around glazing' if lower else 'Rounded roof header',
                     surrounding_panel,render_paint,(0,-1,1),28,9)
    curved_patch('Windshield shaped in both axes',lambda u,v:windscreen(u,v,.003),
                 front_glass,(0,-1,1),32,18)
    frit_height = {'city':.139,'minivan':.133,'sport':.107,'delivery':.089}.get(style,.077)
    curved_patch('Black ceramic border over the scuttle',
                 lambda u,v:windscreen(u,v*(frit_height+.022*sin(pi*u)),.007),
                 DASHBOARD,(0,-1,1),32,5)
    edge = [windscreen(i/32,0,.009) for i in range(33)]
    edge += [windscreen(1,i/18,.009) for i in range(1,19)]
    edge += [windscreen(1-i/32,1,.009) for i in range(1,33)]
    edge += [windscreen(0,1-i/18,.009) for i in range(1,19)]
    line('Continuous windshield perimeter',edge,gasket_radius,CHROME if style=='low' else WINDOW_SEAL)
    for side in (-1,1):
        pivot = .5+side*.046
        reach = .5+side*(.35 if style in ('workvan','minivan','delivery') else .32)
        resting = frit_height+.014
        line('Resting windshield wiper',[windscreen(pivot+(reach-pivot)*i/12,
                 resting+.036*i/12,.014) for i in range(13)],.007,FRAME)
    seat_mat = UPHOLSTERY if style in ('minivan','suv','sedan','wagon') else FABRIC
    for side in (-1,1):
        x,y = side*w*.197,ys[1]+l*.081
        belt_height = point_on(samples,y/l)
        cushion = cube('Front seat back',(x,y,(h+belt_height)*.5-.07),(w*.23,.17,(h-belt_height)*.67),seat_mat,.061)
        cushion.rotation_euler.x = -.12
        cube('Padded headrest',(x,y-.025,roof_height-.193),(w*.132,.129,.143),seat_mat,.047)
    dash_y = (ys[0]+ys[1])*.5+.112
    dash_top = min(point_on(samples,dash_y/l)+.137,windscreen(.5,.27).z-.071)
    cube('Shaped dark dashboard',(0,dash_y+.018,dash_top-.028),(w*.70,.242,.098),DASHBOARD,.038)
    cube('Lower instrument fascia',(0,dash_y+.132,dash_top-.090),(w*.657,.098,.117),DASHBOARD,.035)
    steering_center = Vector((w*.197,dash_y+.173,dash_top+.110))
    steering_wheel = [steering_center+Vector((.124*cos(a/24*2*pi),sin(a/24*2*pi)*.085,sin(a/24*2*pi)*.090))
                      for a in range(25)]
    line('Steering wheel visible through glazing',steering_wheel,.015,FRAME)
    if cargo:
        for side in (-1,1):
            def cargo_edge(t,height):
                return skin(1,t,side*(.942-height*.181))+Vector((side*.008,0,0))
            line('Shallow same-colour cargo door seam',[cargo_edge(t,k) for t,k in
                 ((.36,.05),(.39,.02),(.92,.02),(.955,.06),(.955,.79),(.92,.84),(.39,.84),(.36,.79),(.36,.05))],
                 .009,render_paint)
    if style in ('trail','wagon','hatch','city','suv','minivan'):
        rear_y = ys[2]+(ys[3]-ys[2])*.34
        rear_level = point_on(samples,rear_y/l)-.009
        shelf_len = max(.13,min(.39,(ys[3]-ys[2])*.61))
        cube('Low interior luggage cover',(0,rear_y,rear_level),(w*.66,shelf_len,.063),DASHBOARD,.020)
    if style in ('suv','wagon','minivan','taxi','sedan'):
        for side in (-1,1):
            y = ys[1]+(ys[2]-ys[1])*.64
            cube('Rear passenger backrest',(side*w*.206,y,roof_height-.352),(w*.249,.17,.48),seat_mat,.062)
            cube('Rear padded head restraint',(side*w*.206,y,roof_height-.162),(w*.122,.12,.128),seat_mat,.041)
    return ys,skin(0,.39,.97),skin


def arch_trim(w,l,axles,axle,r,track,style,attachment):
    material = ARCH_GREY if style=='trail' else FRAME if style in ('pickup','suv','delivery','workvan') else CHROME if style=='low' else track
    height = .064 if style=='trail' else .043 if style in ('suv','pickup') else .023
    clearance = r+(.098 if style in ('trail','pickup','suv') else .069)
    for side in (-1,1):
        def rim(u,v):
            angle = .16+(pi-.32)*u
            extent = clearance+v*height
            y,z = axle+cos(angle)*extent,r+sin(angle)*extent
            x = side*w*.492*shell_width(y/l,axles,l,style)
            return attachment((x,y,z),side,.004+.008*sin(pi*v))
        curved_patch('Fender lip fitted to the arch',rim,material,(side,0,0),20,3)
        # Shadowed inner wall follows the wheel crown without using a face
        # across the tire opening.
        def liner(u,v):
            angle = .21+(pi-.42)*u
            y = axle+cos(angle)*clearance
            z = r+sin(angle)*clearance+.009
            x = side*w*.5
            edge = attachment((x,y,z),side,-.013)
            return edge+Vector((-side*v*.108,0,v*.019))
        curved_patch('Recessed wheel well liner',liner,UNDERBODY,(side,0,-1),20,2)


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
        steelie = style in ('pickup','workvan','delivery','taxi','sedan','city','hatch','wagon','trail','low','minivan')
        rim_ratio = {'sport':.817,'trail':.488,'pickup':.555,'low':.550,'workvan':.592,
                     'delivery':.582,'hatch':.596,'city':.620,'muscle':.68}.get(style,.656)
        alloy = FRAME if style=='trail' else RIM
        cylinder('Recessed rim',(center,0,0),(center+side*.021,0,0),r*rim_ratio,r*(rim_ratio-.022),alloy)
        cylinder('Inset rim bowl',(center+side*.021,0,0),(center+side*.029,0,0),r*(rim_ratio*.786),r*(rim_ratio*.786),FRAME)
        spokes = 5 if style in ('sport','suv','muscle','trail','wagon') else 7
        for index in range(spokes):
            a = index*2*pi/spokes
            y,z = cos(a),sin(a)
            if steelie:
                cylinder('Stamped steel vent',(center+side*.029,y*r*rim_ratio*.65,z*r*rim_ratio*.65),
                         (center+side*.032,y*r*rim_ratio*.65,z*r*rim_ratio*.65),r*.067,r*.067,BLACK,10)
            else:
                spoke = cube('Machined alloy spoke',(center+side*.029,y*r*rim_ratio*.66,z*r*rim_ratio*.66),(.021,r*rim_ratio*.69,r*.114),CHROME,.011)
                spoke.rotation_euler.x = a
        if steelie:
            cylinder('Center hubcap',(center+side*.03,0,0),(center+side*.042,0,0),r*.34,r*.34,RIM)
    cylinder('Rounded center cap',(center+side*.038,0,0),(center+side*.053,0,0),r*.229,r*.23,CHROME if style!='bike' else FRAME)
    if style in ('trail','bike','pickup','workvan'):
        for index in range(22 if style=='bike' else 17):
            a = index*2*pi/(22 if style=='bike' else 17)
            for tread_side in (-1,0,1):
                stagger = a+tread_side*.061
                rib = cube('Block tread',(tread_side*width*.294,cos(stagger)*r*.977,sin(stagger)*r*.977),
                           (width*.274,r*.169,.036),TREAD,.012)
                rib.rotation_euler.x = stagger-pi/2
                if style!='bike':
                    rib.modifiers['Soft molding'].segments = 1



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


def pickup_bed(w,l,samples,axles,first,tail,paint):
    begin,end = first+.052,tail-.092
    base = 1.089
    cube('Pickup dark cargo bed',(0,(begin+end)*.5,base),(w*.771,end-begin,.050),FRAME,.016)
    for x in (-.297,-.198,-.099,0,.099,.198,.297):
        cube('Pickup bed floor rib',(w*x,(begin+end)*.5,base+.029),(.022,end-begin-.14,.014),DARK,.004)
    for side in (-1,1):
        vertices = []
        ring_count = 22
        for i in range(ring_count):
            t = i/(ring_count-1)
            y = begin+(end-begin)*t
            outer = w*.5*shell_width(y/l,axles,l,'pickup')*(.910+.016*sin(pi*t))
            lower = point_on(samples,y/l)-.065
            upper = 1.282-.026*t+.024*sin(pi*t)
            for x,z in ((outer-.075,lower),(outer-.005,lower+.027),(outer+.010,upper-.106),
                        (outer-.002,upper-.020),(outer-.029,upper),(outer-.102,upper-.006),
                        (outer-.131,upper-.041),(outer-.132,base+.038),(outer-.085,base-.009)):
                vertices.append((side*x,y,z))
        n = len(vertices)//ring_count
        faces = [(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i)
                 for j in range(ring_count-1) for i in range(n)]
        faces += [tuple(reversed(range(n))),tuple(range((ring_count-1)*n,ring_count*n))]
        mesh('Pickup sculpted bedside',vertices,faces,paint,closed=True)
    for name,y in (('Pickup headboard',begin),('Pickup closed tailgate',end+.014)):
        section_width = w*(.813 if y<begin+.01 else .859)
        x = section_width*.5
        vertices = [(xx,y+yy,z) for xx,yy,z in
                    ((-x,-.036,1.052),(x,-.036,1.052),(x,.048,1.052),(-x,.048,1.052),
                     (-x,-.036,1.246),(x,-.036,1.246),(x,.048,1.246),(-x,.048,1.246))]
        faces = ((0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7))
        mesh(name,vertices,faces,paint,rounded=.047)


def build_tail(w,l,deck,style,paint,back):
    spec = TAILS[style]
    span,height,drop,finish = spec.bumper
    finishes = {'dark':BUMPER_PLASTIC,'satin':BUMPER_GREY,'paint':paint,'chrome':CHROME,'cream':TRIM}
    material = finishes[finish]
    z_base = deck-drop

    def surface_at(x,z):
        pivot = back(x,z).y
        step = .025
        slope_x = (back(x+step,z).y-back(x-step,z).y)/(2*step)
        slope_z = (back(x,z+step).y-back(x,z-step).y)/(2*step)

        def smooth(x1,z1,offset):
            tangent = pivot+max(-.8,min(.8,slope_x))*(x1-x)+max(-1.1,min(1.1,slope_z))*(z1-z)
            fit = back(x1,z1).y
            variation = max(-.029,min(.029,fit-tangent))
            return Vector((x1,tangent+.53*variation+offset,z1))
        return smooth

    def panel(label,x,z,width,high,color,depth=.015,shape=.45,lean=0,surface=None):
        rings = 20
        mount = surface or surface_at(x,z)
        verts = []
        for factor,offset in ((.94,-.007),(1,.003),(.92,depth),(.68,depth+.003)):
            for step in range(rings):
                angle = step*2*pi/rings
                dx = cos(angle)
                dz = sin(angle)
                across = width*.5*abs(dx)**shape*(1 if dx>=0 else -1)
                up = high*.5*abs(dz)**shape*(1 if dz>=0 else -1)
                verts.append(mount(x+across*factor,z+(up+lean*across)*factor,offset))
        count = len(verts)
        faces = [(j*rings+i,j*rings+(i+1)%rings,(j+1)*rings+(i+1)%rings,(j+1)*rings+i)
                 for j in range(3) for i in range(rings)]
        faces += [tuple(reversed(range(rings))),tuple(range(count-rings,count))]
        return mesh(label,verts,faces,color,closed=True)

    # Roll the beam down and around the actual rear skin.
    bumper_section = ((-.010,-.47),(.026,-.44),(.057,-.28),(.070,.06),(.053,.36),
                      (.022,.50),(-.010,.42))
    n = len(bumper_section)
    vertices = []
    for i in range(31):
        u = 2*i/30-1
        corner = abs(u)**4
        recess = 1-min(1,max(0,(abs(u)-.20)/.22))
        for depth,z in bumper_section:
            offset = depth*(1-.65*corner)*(1-.70*recess**2)
            p = back(u*w*span*.5,z_base+z*height*(1-.38*corner)+height*.12*corner,offset)
            vertices.append(p)
    faces = [tuple(reversed(range(n))),tuple(range(30*n,31*n))]
    faces += [(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i)
              for j in range(30) for i in range(n)]
    mesh('Wraparound bumper tied to the rear body',vertices,faces,material,closed=True)

    lane,dz,lamp_span,lamp_height = spec.lamp
    lamp_x,lamp_z,lamp_w = w*lane,deck+dz,w*lamp_span
    shape = {'city':.93,'delivery':.72,'sport':.67,'low':.73}.get(style,.40)
    lean = .34 if style in ('city','sport') else .09
    if style=='muscle':
        panel('Recessed matte rear panel',0,lamp_z,w*.845,lamp_height*1.50,FRAME,.009,.49)
    for sign in (-1,1):
        cx = lamp_x*sign
        mount = surface_at(cx,lamp_z)
        outline_finish = CHROME if style=='low' else WINDOW_SEAL
        panel('Contoured rear lamp seat',cx,lamp_z,lamp_w,lamp_height,outline_finish,.012,shape,lean*sign,mount)
        if style in ('workvan','suv','delivery','minivan','trail','pickup','city'):
            panel('Curved red rear lamp',cx,lamp_z+lamp_height*.105,lamp_w*.80,lamp_height*.67,
                  TAIL,.021,shape,lean*sign,mount)
            panel('Clear lower reversing chamber',cx,lamp_z-lamp_height*.303,lamp_w*.67,lamp_height*.175,
                  REVERSE,.021,shape,lean*sign,mount)
        elif style in ('low','muscle'):
            count = 2 if style=='low' else 3
            for i in range(count):
                x = cx+lamp_w*(i-(count-1)*.5)*(.403 if count==2 else .26)
                panel('Inset rear brake element',x,lamp_z+.008,lamp_w/(count+.50),lamp_height*.79,
                      TAIL,.021,.78 if count==2 else .40,.08*sign,mount)
            panel('Recessed rear reverse bar',sign*w*.123,deck-drop+.065,w*.069,.043,REVERSE,.017,.41)
        else:
            panel('Horizontal red rear chamber',cx-sign*lamp_w*.062,lamp_z+.008,lamp_w*.72,lamp_height*.72,
                  TAIL,.021,shape,lean*sign,mount)
            panel('Rear reverse cell',cx+sign*lamp_w*.337,lamp_z-.009,lamp_w*.227,lamp_height*.44,
                  REVERSE,.021,shape,lean*sign,mount)
        if style in ('pickup','trail','suv','workvan','delivery','minivan'):
            panel('Lower bumper reflector',sign*w*.329,z_base-.003,w*.092,.041,REAR_REFLECTOR,.025,.50)
    plate_z = deck-.155 if style=='minivan' else z_base+height*.67
    panel('Seated plate surround',0,plate_z,w*.253,.104,FRAME,.018,.35)
    panel('Ivory rear registration plate',0,plate_z,w*.210,.071,WHITEWALL,.026,.29)
    if style in ('wagon','hatch','city','suv','trail','minivan','workvan','delivery'):
        panel('Liftgate release strip',0,deck-.064,w*.225,.037,FRAME,.022,.47)
    elif style=='pickup':
        panel('Recessed black tailgate release',0,deck+.098,w*.240,.045,FRAME,.021,.45)
    if style in ('sedan','taxi','muscle','low'):
        lid = [back(w*x,deck+z,.003) for x,z in
               ((-.376,-.092),(-.301,-.013),(-.217,.004),(0,.009),(.217,.004),(.301,-.013),(.376,-.092))]
        line('Continuous trunk-lid joint',lid,.005,MOLD)
    if style=='sport':
        panel('Sculpted lower diffuser panel',0,z_base-.055,w*.662,height*.53,FRAME,.019,.51)
        for x in (-.245,-.15,.15,.245):
            end = back(w*x,z_base-.081,.024)
            line('Lower diffuser fin',[end+Vector((0,-.139,.027)),end],.012,FRAME)
    return drop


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
    width_factor,setback,cowl_follow = FRONT_STANCE[style]
    w *= width_factor
    axles = (front*l,rear*l)
    hull = build_hull(w,l,samples,axles,r,paint,style)
    face_tree = BVHTree.FromPolygons([vertex.co.copy() for vertex in hull.data.vertices],
                                     [tuple(face.vertices) for face in hull.data.polygons])

    def attachment(point,side,offset=.003):
        _,y,z = point
        hit,_,_,_ = face_tree.ray_cast(Vector((side*w,y,z)),Vector((-side,0,0)),w*.8)
        if hit is None:
            hit,_,_,_ = face_tree.find_nearest(Vector(point))
        return Vector((hit.x+side*offset,hit.y,hit.z))

    scuttle,header,roof_drop = FRONT_CABINS[style]
    scuttle += setback*cowl_follow/l
    cabin_height = h+roof_drop
    rear_base = steps[3]-.033 if style=='taxi' else steps[3]
    rear_header = steps[2]+(.038 if style=='city' else 0)
    steps = (scuttle,header,rear_header,rear_base)
    ys,mirror_anchor,cabin_skin = cabin(w,l,cabin_height,steps,samples,paint,style)
    for axle in axles:
        arch_trim(w,l,axles,axle,r,paint,style,attachment)
    tail = .5*l
    z_tail = samples[-1]
    if style=='pickup':
        pickup_bed(w,l,samples,axles,ys[3],tail,paint)
    bar_mat = CHROME if style in ('low','muscle','wagon') else FRAME
    if style=='sedan':
        patina = mat('Used sedan painted sill',BODY_COLORS[7],.86,path=PAINT/'sedan_patina.png')

    # Rear trim follows the body and glazed/cargo closure in the same frame.
    rear_verts,rear_faces = [],[]
    back_names = ('Rear window','Closed rear cargo door skin','Pickup closed tailgate','Pickup sculpted bedside')
    for section in [hull,*[part for part in collection.objects
                           if part.type=='MESH' and part.name.startswith(back_names)]]:
        base = len(rear_verts)
        rear_verts.extend(vertex.co.copy() for vertex in section.data.vertices)
        rear_faces.extend(tuple(base+v for v in face.vertices) for face in section.data.polygons)
    rear_tree = BVHTree.FromPolygons(rear_verts,rear_faces)

    def back(x,z,offset=0):
        hit,_,_,_ = rear_tree.ray_cast(Vector((x,tail+.40,z)),Vector((0,-1,0)),l*.448)
        if hit is None:
            hit,_,_,_ = rear_tree.find_nearest(Vector((x,tail-.052,z)))
        return Vector((x,hit.y+offset,z))

    rear_drop = build_tail(w,l,z_tail,style,paint,back)
    for sign in (-1,1):
        anchor = Vector((sign*mirror_anchor.x,mirror_anchor.y,mirror_anchor.z))
        stalk = anchor+Vector((sign*.126,.020,.001))
        mirror_center = stalk+Vector((sign*.036,.018,.036))
        line('Mirror stalk attached at the A pillar',[anchor,stalk,mirror_center],.037,FRAME)
        mirror_material = FRAME if style in ('pickup','trail','workvan','delivery','taxi') else paint
        mirror_dims = (.206,.185,.196) if style in ('workvan','delivery') else (.184,.169,.145)
        cube('Mirror housing',mirror_center,mirror_dims,mirror_material,.066)
        cube('Mirror insert',mirror_center+Vector((sign*.007,.081,0)),(.149,.020,.071),GLASS,.024)
        for y in ([ys[1]+.27] if style in ('low','sport','muscle','city','hatch','pickup') else [ys[1]+.25,(ys[1]+ys[2])*.5+.29]):
            pos = point_on(samples,y/l)-.129
            handle = attachment((sign*w*.501,y,pos),sign,.012)
            cube('Door pull',handle,(.034,.137,.037),CHROME,.013)
        if style!='city':
            rocker = max(.31,r*.91)
            points = [attachment((sign*w*.469,l*t,rocker),sign,.014)
                      for t in (-.20,-.16,-.09,0,.09,.16,.20)]
            line('Fitted rocker molding',points,.035,bar_mat)
        if style in ('workvan','delivery'):
            cargo_rail = [attachment((sign*w*.50,l*travel,point_on(samples,travel)-.146),sign,.004)
                          for travel in (.026,.088,.15,.212,.274,.336,.398)]
            line('Fitted track for the cargo door',cargo_rail,.012,paint)
        if style=='taxi':
            for j in range(23):
                for row in (0,1):
                    if (row+j)%2==0:
                        y = -l*.251+j*l*.025
                        z = .761+row*.055
                        curved_patch('Taxi checker on the side skin',
                                     lambda u,v:attachment((sign*w*.51,y+u*l*.0246,z+v*.055),sign,.0025),
                                     DARK,(sign,0,0),4,3)
        if style=='sedan':
            curved_patch('Faded lower door finish',lambda u,v:
                         attachment((sign*w*.486,l*(u-.5)*.406,.374+v*.133),sign,.004),
                         patina,(sign,0,0),18,6)
        if style in ('wagon','low','hatch','sedan','pickup'):
            strip_material = CHROME if style in ('wagon','low') else FRAME
            points = [attachment((sign*w*.501,l*t,point_on(samples,t)-.15),sign,.011)
                      for t in (-.318,-.232,-.146,-.06,.026,.112,.198,.284,.36)]
            line('Continuous side molding',points,.015,strip_material)
        door_span = {
            'pickup':(-.169,.067), 'trail':(-.166,.096), 'wagon':(-.182,.043,.244),
            'suv':(-.178,.054,.242), 'workvan':(-.202,-.027,.357), 'hatch':(-.196,.177),
            'city':(-.192,.191), 'sedan':(-.194,.047,.232), 'low':(-.143,.164),
            'muscle':(-.140,.161), 'sport':(-.146,.123), 'taxi':(-.166,.067,.256),
            'delivery':(-.211,.018,.360), 'minivan':(-.197,.019,.284),
        }[style]
        rocker_z = .435 if style in ('trail','pickup','suv') else .352
        for edge in door_span:
            top_z = point_on(samples,edge)-.041
            seam = [attachment((sign*w*.515,l*edge+.031*(p**3),top_z+(rocker_z-top_z)*p),sign,.0015)
                    for p in (0,.18,.36,.54,.72,.90,1)]
            line('Door shutline seated on the outer skin',seam,.0032,MOLD)
        first,last = door_span[0],door_span[-1]
        lower = [attachment((sign*w*.50,l*(first+(last-first)*i/16),rocker_z-.012*sin(pi*i/16)),sign,.0025)
                 for i in range(17)]
        line('Continuous lower door return',lower,.0035,MOLD)
        if style=='low':
            def fin(u,v):
                y = l*(.128+u*.36)
                x = sign*w*(.386+.060*u+.044*v)
                height = point_on(samples,y/l)-.066+(u**1.65)*(.246*(1-v))
                return x,y,height
            tail_fin = curved_patch('Fender grows into sculpted tailfin',fin,paint,(sign,0,1),22,6)
            bevel = tail_fin.modifiers.new('Integrated painted metal edge','SOLIDIFY')
            bevel.thickness = .023
            line('Swept chrome tailfin edge',[fin(i/15,0) for i in range(16)],.016,CHROME)
        if style=='sport':
            def side_duct(u,v,offset=.003):
                rounded = sin(pi*v)**.75
                y = l*(.081+.064*v+(.086+.024*rounded)*u)
                z = .437+v*.399
                return attachment((sign*w*.51,y,z),sign,offset)
            curved_patch('Side intake rounded outer edge',side_duct,paint,(sign,0,0),18,12)
            curved_patch('Inset upper side air channel',lambda u,v:side_duct(.17+.71*u,.081+v*.83,.008),
                         BLACK,(sign,0,0),15,11)
            for edge in (.38,.69):
                line('Cooling vanes seated in side vent',
                     [side_duct(edge,.14+step*.071,.011) for step in range(11)],.006,FRAME)
    # Closed cover and cross-members keep the underside clean in rolls.
    clearance = {'low':.155,'sport':.155,'trail':.38,'suv':.31,'pickup':.32}.get(style,.242)
    cube('Rounded center floor cover',(0,0,clearance+.054),(w*.56,l*.46,.083),UNDERBODY,.028)
    for axle in axles:
        cube('Recessed suspension cross-member',(0,axle,max(clearance+.043,r+.036)),
             (w*.69,.142,.065),FRAME,.025)
    if style in ('wagon','suv','minivan'):
        for side in (-1,1):
            def roof_anchor(t):
                return cabin_skin(1,t,side*(.481 if style=='minivan' else .524))
            rail = []
            for station in (.11,.26,.45,.63,.81,.92):
                rail.append(roof_anchor(station)+Vector((0,0,.035+.025*sin(pi*station))))
            line('Low roof rail with rounded ends',rail,.024,FRAME)
            for station in (.11,.92):
                bottom = roof_anchor(station)
                cube('Rack foot seated into the actual roof',bottom+Vector((0,0,.019)),
                     (.062,.150,.049),FRAME,.018)
    if style=='muscle':
        scoop_z = point_on(samples,-.30)
        curved_patch('Raised hood with faired scoop',lambda u,v:((u-.5)*.64,-l*.394+v*.72,
                  scoop_z+.197*(1-v)*sin(pi*u)),paint,(0,0,1),16,9)
        cube('Recessed air scoop mouth',(0,-l*.396,scoop_z+.082),(.454,.047,.139),DARK,.028)
    if style=='taxi':
        cube('Taxi roof lamp black plinth',(0,ys[1]+.185,cabin_height+.022),(.563,.333,.073),FRAME,.023)
        cube('Tall taxi roof lantern',(0,ys[1]+.185,cabin_height+.157),(.491,.286,.274),AMBER,.065)
        badge(key,(0,ys[1]+.030,cabin_height+.151),0,.68)
    locations = (-.29,.29) if style in ('muscle','sport','low') else (.36,)
    for index,fraction in enumerate(locations):
        outlet_y = tail+(.082 if style in ('muscle','sport') else .042)
        outlet_z = max(.170,z_tail-rear_drop-.126)
        x = w*fraction
        tailpipe(key,index,(x,outlet_y,outlet_z),(x,tail-.187,outlet_z+.022),
                 .055 if style in ('workvan','pickup','muscle','sport') else .042)
        pipe_z = max(clearance+.026,outlet_z+.027)
        pipe_mid = (tail-.39)*.42
        line('Exhaust tubing seated into the muffler',
             [(x,tail-.190,outlet_z+.022),(x,tail-.31,pipe_z),
              (x,tail-.49,pipe_z),(x*.67,pipe_mid,pipe_z+.015),(x*.67,-l*.19,pipe_z+.022)],
             .031,STEEL)
        cube('Rounded underbody muffler',(x,tail-.402,pipe_z+.006),(.196,.282,.113),STEEL,.036)
    pieces = mesh_objects()
    bpy.context.view_layer.update()
    runtime.append(merge_node(pieces,key+'_Body',export_root))
    for ob in pieces:
        ob.parent = export_root
    front_wheel_inset = {'sport':.054,'city':.049}.get(style,0)
    for label,y in [('F',axles[0]),('R',axles[1])]:
        inset = front_wheel_inset if label=='F' else 0
        for side,letter in [(-1,'L'),(1,'R')]:
            bake_wheel(key,label+letter,(side*(w*.5-t*.26-inset),y,r),r,t,side,style)
    return dict(size=[round(w,3),round(h,3),round(l,3)],wheelbase=round(axles[1]-axles[0],3),
                radius=r,front_setback=setback,front_wheel_inset=front_wheel_inset)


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
    finish = (.73,.72,.64,.59,.78,.70,.67,.87,.49,.54,.43,.70,.75,.66,.67)[i]
    paint = mat(key+' matched enamel',BODY_COLORS[i],finish,path=PAINT/(key+'_body.png'))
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
