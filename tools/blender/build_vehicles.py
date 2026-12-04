"""Build the Alpha Sandbox fleet in metres, Blender forward along -Y."""

from pathlib import Path
from math import cos, sin, sqrt, pi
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
from car_sections import BODY, CAB, WINDSHIELDS
from colors import PAINT as BODY_COLORS

# Width, length, roof height, tire radius, tire width, front and rear axle
# offsets, profile samples, glasshouse stations, and physical trim family.
DESIGNS = [
 (1.86,3.97,1.98,.386,.244,-.289,.292,[1.145,1.146,1.150,1.150,1.075,1.074,1.056,1.033],[-.254,-.194,.036,.076],'pickup'),
 (1.82,3.30,1.97,.453,.288,-.301,.292,[1.152,1.166,1.181,1.182,1.147,1.145,1.13,1.108],[-.200,-.158,.421,.476],'trail'),
 (1.75,4.35,1.665,.320,.181,-.294,.277,[.901,.901,.903,.915,.913,.895,.876,.853],[-.255,-.137,.385,.466],'wagon'),
 (1.95,3.81,2.13,.410,.254,-.278,.277,[1.189,1.208,1.230,1.230,1.224,1.206,1.181,1.116],[-.268,-.145,.368,.450],'suv'),
 (2.02,4.35,2.36,.367,.229,-.327,.269,[1.000,1.119,1.186,1.193,1.196,1.189,1.176,1.14],[-.411,-.276,.433,.490],'workvan'),
 (1.62,3.17,1.55,.305,.178,-.302,.287,[.810,.825,.858,.878,.873,.854,.832,.800],[-.313,-.133,.304,.441],'hatch'),
 (1.54,2.61,1.71,.283,.178,-.329,.30,[.658,.772,.898,.932,.922,.864,.803,.701],[-.428,-.139,.180,.480],'city'),
 (1.78,3.78,1.67,.323,.187,-.295,.286,[.902,.921,.953,.964,.959,.949,.930,.887],[-.292,-.111,.152,.348],'sedan'),
 (2.00,4.72,1.40,.339,.203,-.309,.309,[.810,.812,.818,.822,.821,.838,.845,.821],[-.206,-.064,.153,.273],'low'),
 (1.96,4.18,1.60,.379,.271,-.298,.287,[.982,.990,1.012,1.068,1.059,1.052,1.010,.950],[-.161,-.031,.171,.318],'muscle'),
 (1.94,3.52,1.455,.347,.252,-.298,.290,[.662,.753,.854,.887,.889,.933,.919,.813],[-.266,-.007,.132,.368],'sport'),
 (1.86,3.85,1.88,.337,.211,-.288,.286,[.935,.956,.984,1.002,.999,.994,.973,.925],[-.228,-.066,.172,.315],'taxi'),
 (1.73,3.20,2.06,.321,.204,-.327,.279,[.927,1.027,1.102,1.103,1.089,1.079,1.064,1.021],[-.407,-.263,.421,.478],'delivery'),
 (1.88,3.87,1.98,.339,.206,-.324,.282,[.788,.935,1.056,1.086,1.079,1.062,1.036,.972],[-.447,-.187,.362,.492],'minivan'),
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
ARCH_GREY = mat('Textured grey off-road flares',(75,79,76),.89)
WINDOW_SEAL = mat('Window seals',(48,55,61),.86)
DASHBOARD = mat('Molded anthracite dashboard',(38,45,51),.89)
MOLD = mat('Pressed dark seam',(71,72,72),.83)
REFLECTOR = mat('Reflector core',(255,242,207),.28)
REVERSE = mat('Reverse lens',(205,212,206),.44)
BLACK = mat('Deep recess',(25,29,32),.93)
STEEL = mat('Warm brushed exhaust alloy',(163,148,132),.43,.30)
LAMP = mat('Warm lamp lenses',(255,231,173),.47)
LAMP_REED = mat('Reeded lamp lens optics',(200,172,119),.30,.16)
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
    ys = [-.5*l+i*l/36 for i in range(37)]
    verts,uv = [],[]
    sill = {'trail':.415,'pickup':.332,'suv':.340,'workvan':.275,'delivery':.265,
            'low':.122,'sport':.121,'city':.185}.get(style,.231)
    section = BODY[style][1:]
    for y in ys:
        t = y/l
        taper = shell_width(t,axles,l,style)
        top = point_on(samples,t)
        end_rise = .144 if style in ('pickup','suv','trail','workvan','delivery') else .103
        floor = sill+end_rise*max(0,(abs(t)-.368)/.132)**1.35
        clearance = r+(.072 if style in ('trail','pickup','suv') else .038)
        arch = max(floor,max((r+sqrt(clearance**2-(a-y)**2) if abs(a-y)<clearance else floor for a in axles)))
        arch = min(arch,top-.084)
        profile = [(0,floor),(section[0][0],floor),(section[1][0],arch)]
        for x,z in section[2:]:
            profile.append((x,arch+(top-arch)*z))
        profile.append((0,top+.018))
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
    belts,shoulder,roof,bow,camber,openings = CAB[style]
    roof_height = h - {'city':.034,'sport':.064,'taxi':.052,'muscle':.029}.get(style,0)
    crowns = [point_on(samples,steps[0])+.046,roof_height,
              roof_height-{'city':.119,'sport':.068,'minivan':.032}.get(style,.009),
              point_on(samples,steps[3])+.047]
    profile = ((0,(0,1.0)),(.52,(roof[0]*.78,1.0)),(.71,roof),
               (.844,shoulder),(.975,(.993,.133)),(1,(1,0)))

    def skin(segment,t,u):
        y = ys[segment]*(1-t)+ys[segment+1]*t
        if segment in (0,2):
            direction = -1 if segment==0 else 1
            y += direction*w*bow*(1-u*u)*sin(t*pi)
        base = point_on(samples,y/l)-.022
        crown = crowns[segment]*(1-t)+crowns[segment+1]*t
        crown += (camber if segment==1 else bow*.5)*sin(t*pi)
        belt = (belts[segment]*(1-t)+belts[segment+1]*t)*w*.5
        roundness = {'city':3.3,'sport':3.9,'minivan':5.7}.get(style)
        if roundness:
            x,z = abs(u),max(0,1-abs(u)**roundness)**.62
        else:
            x,z = section_interpolate(profile,abs(u))
        return Vector((x*belt*(-1 if u<0 else 1),y,base+(crown-base)*z))

    # Paint only the opaque panels, leaving actual openings for the side glass.
    low_edge,high_edge = .963,.756
    for side in (-1,1):
        glass_seal = CHROME if style=='low' else WINDOW_SEAL
        def panel_patch(label,first,last,inner,outer,material=render_paint,offset=0):
            if last-first<.001:
                return
            curved_patch(label,lambda u,v:skin(1,first+(last-first)*u,side*(inner+(outer-inner)*v))
                         +Vector((side*offset,0,0)),material,(side,0,1),12,8)
        panel_patch('Roof crown',0,1,0,high_edge)
        panel_patch('Painted window sill',0,1,low_edge,1)
        previous = 0
        for first,last in openings:
            panel_patch('Structural window pillar',previous,first,high_edge,low_edge)
            inset = .014 if style in ('trail','wagon','hatch','sedan','taxi') else .022
            for edge in (first,last-inset):
                panel_patch('Vertical window gasket',edge,edge+inset,high_edge,low_edge,glass_seal,.006)
            panel_patch('Upper window gasket',first,last,high_edge,high_edge+.013,glass_seal,.006)
            panel_patch('Lower window gasket',first,last,low_edge-.013,low_edge,glass_seal,.006)
            panel_patch('Transparent side glass',first+inset,last-inset,high_edge+.012,low_edge-.012,
                        SIDE_TINT if cargo or style=='sport' else WINDSCREEN,.009)
            previous = last
        panel_patch('Rear roof pillar and cargo panel',previous,1,high_edge,low_edge)
    curved_patch('Rear glasshouse flow',lambda u,t:skin(2,t,u*2-1),render_paint,(0,1,1),28,10)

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
    if not cargo:
        def rear_glass(u,v):
            across = (2*u-1)*.86*(1-.14*v)
            t = .91-.78*v
            return skin(2,t,across)+Vector((0,.018,.022))
        curved_patch('Rear window seal',rear_glass,WINDOW_SEAL,(0,1,1))
        curved_patch('Curved rear glass',lambda u,v:rear_glass(.019+u*.962,.025+v*.95)+Vector((0,.013,.009)),GLASS,(0,1,1))
        curved_patch('Rear glass reflection',lambda u,v:rear_glass(.041+u*.92,.662+v*.145+.09*sin(u*pi))+Vector((0,.016,.014)),SKY,(0,1,1))

    if cargo:
        for side in (-1,1):
            def cargo_edge(t,height):
                return skin(1,t,side*(.942-height*.181))+Vector((side*.008,0,0))
            line('Shallow same-colour cargo door seam',[cargo_edge(t,k) for t,k in
                 ((.36,.05),(.39,.02),(.92,.02),(.955,.06),(.955,.79),(.92,.84),(.39,.84),(.36,.79),(.36,.05))],
                 .009,render_paint)
    if style in ('suv','wagon','minivan','taxi','sedan'):
        for side in (-1,1):
            y = ys[1]+(ys[2]-ys[1])*.64
            cube('Rear passenger backrest',(side*w*.206,y,roof_height-.352),(w*.249,.17,.48),seat_mat,.062)
            cube('Rear padded head restraint',(side*w*.206,y,roof_height-.162),(w*.122,.12,.128),seat_mat,.041)
    return ys


def arch_trim(w,l,axles,axle,r,track,style):
    material = ARCH_GREY if style=='trail' else FRAME if style in ('pickup','suv','delivery','workvan') else CHROME if style=='low' else track
    for side in (-1,1):
        points = []
        for i in range(19):
            theta = (.14+(pi-.28)*i/18)
            y = axle+cos(theta)*(r+.070)
            z = r+sin(theta)*(r+.059)
            x = side*w*.492*shell_width(y/l,axles,l,style)
            points.append((x,y,z))
        bulk = .085 if style=='trail' else .054 if style in ('suv','pickup') else .021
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


def socket(name,outline,lip_y,depth,trim,interior=BLACK):
    """A recessed opening. Outline points carry their own sweep around the fascia."""
    center = sum((Vector(p) for p in outline),Vector())/len(outline)
    rings = [(1,0),(.88,-.012),(.78,depth*.34),(.71,depth)]
    verts = []
    for scale,offset in rings:
        for point in outline:
            x,y,z = center.lerp(Vector(point),scale)
            verts.append((x,y+lip_y+offset,z))
    count = len(outline)
    faces = [(j*count+i,j*count+(i+1)%count,(j+1)*count+(i+1)%count,(j+1)*count+i)
             for j in range(len(rings)-1) for i in range(count)]
    faces.append(tuple(range((len(rings)-1)*count,len(rings)*count)))
    part = mesh(name,verts,faces,trim)
    part.data.materials.append(interior)
    for polygon in part.data.polygons:
        if polygon.index>=count*2:
            polygon.material_index = 1
        polygon.use_smooth = polygon.index!=len(faces)-1


def sport_nose(w,nose,z,paint):
    socket('Wide central ram-air pocket',[
        (-w*.32,0,z-.30),(-w*.26,-.011,z-.143),(w*.26,-.011,z-.143),
        (w*.32,0,z-.30),(w*.26,0,z-.331),(-w*.26,0,z-.331)],nose-.092,.089,paint)
    molded_bar('Continuous sill under the three intakes',w*.92,.178,.085,nose-.068,z-.348,-1,paint)
    for side in (-1,1):
        socket('Individually recessed outer brake duct',[(side*x*w,y,z+h) for x,y,h in
            ((.262,-.008,-.28),(.311,.014,-.122),(.444,.105,-.106),(.482,.153,-.260),(.430,.118,-.296))],
            nose-.084,.063,paint)
        def lamp_sample(u,v):
            x = side*w*(.213+.239*u)
            envelope = max(0,1-(2*u-1)**2)**.48
            return x,nose+.36*u*u+v*.107*envelope,z+.054+.172*u+(v-.41)*.171*envelope
        curved_patch('Swept dark headlight housing',lamp_sample,WINDOW_SEAL,(0,-1,1),16,5)
        curved_patch('Tapered swept lens',lambda u,v:Vector(lamp_sample(.013+.968*u,.09+.81*v))
                     +Vector((0,-.009,.008)),LAMP,(0,-1,1),16,4)
        line('Outer hood ridge',[(side*w*.338,nose+.24,z+.204),(side*w*.326,nose+.42,z+.252),
                                (side*w*.285,nose+.65,z+.275),(side*w*.23,nose+.82,z+.249)],.014,paint)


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
    for row in (-.39,-.08,.24):
        half = r*sqrt(1-row*row)*.67
        line('Radial lamp lens rib',[(x-half,y-.055,z+row*r),(x,y-.060,z+row*r),
             (x+half,y-.055,z+row*r)],.009,LAMP_REED)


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
    bumper_height = {'trail':.267,'pickup':.249,'suv':.235,'workvan':.261,'delivery':.252,'city':.192,
                     'low':.251,'muscle':.226,'minivan':.282,'wagon':.222,'taxi':.247,'sedan':.205,'hatch':.176,'sport':.095}[style]
    bumper_drop = .317 if style in ('pickup','trail','workvan','delivery','suv') else .252
    if style=='sport':
        sport_nose(w,nose,z_front,paint)
    else:
        depth = .39 if style in ('trail','pickup','workvan','taxi','low') else .307 if style in ('suv','minivan','muscle','wagon') else .275
        molded_bar('Rounded wraparound front bumper',w*(.86 if style=='city' else .97),depth,bumper_height,
                   nose-.030,z_front-bumper_drop,-1,bumper)
    rear_drop = .304 if style in ('pickup','trail','suv','workvan','delivery') else .246
    molded_bar('Rounded wraparound rear bumper',w*.93,.213,.174,tail+.031,z_tail-rear_drop,1,bumper)
    grill_width,grill_height,drop = {
        'pickup':(.46,.330,.120),'trail':(.52,.365,.105),'wagon':(.47,.239,.102),
        'suv':(.52,.301,.104),'workvan':(.46,.319,.120),'hatch':(.33,.145,.096),
        'city':(.51,.130,.234),'sedan':(.46,.228,.095),'low':(.52,.240,.080),
        'muscle':(.54,.257,.081),'sport':(.47,.164,.251),'taxi':(.45,.272,.110),
        'delivery':(.35,.163,.095),'minivan':(.29,.094,.084),
    }[style]
    grille_projection = .126 if style in ('city','sport') else .039
    if style=='city':
        outline = [(w*.238*cos(i*pi/9),0,z_front-drop+.078*sin(i*pi/9)) for i in range(18)]
        socket('Rounded recessed lower intake',outline,nose-.158,.042,paint)
    elif style=='minivan':
        sphere('Compact rounded upper vent',(0,nose-.109,z_front-.096),(w*.134,.021,.049),BLACK)
    elif style!='sport':
        intake(w*grill_width,nose-grille_projection,z_front-drop,grill_height,style)
    if style in ('pickup','hatch','suv','sedan','taxi','minivan'):
        if style in ('suv','minivan'):
            outline = [(w*.235*cos(i*pi/9),0,z_front-bumper_drop-.017+.105*sin(i*pi/9)) for i in range(18)]
            socket('Deep lower bumper center opening',outline,nose-.167,.048,bumper)
        else:
            cube('Lower bumper opening',(0,nose-.165,z_front-bumper_drop-.020),(w*.48,.067,.097),BLACK,.043)
    if style=='sedan':
        patina = mat('Used sedan painted sill',BODY_COLORS[7],.86,path=PAINT/'sedan_patina.png')
        cube('Faded front lip',(0,nose-.082,z_front-.285),(w*.75,.162,.062),patina,.026)
        cube('Faded rear lip',(0,tail+.052,z_tail-.247),(w*.76,.171,.070),patina,.027)
    for sign in (-1,1):
        cx = sign*w*.349
        if style in ('low','muscle','trail'):
            if style=='muscle':
                cube('Full-width black fascia',(sign*w*.266,nose-.026,z_front-.060),(w*.405,.103,.293),BLACK,.041)
            if style=='trail':
                round_lamp(cx,nose-.025,z_front-.046,.140,style)
                sphere('Utility bumper pad',(cx,nose-.192,z_front-.289),(.113,.071,.111),ARCH_GREY)
                cylinder('Round towing eye boss',(cx*.58,nose-.164,z_front-.388),
                         (cx*.58,nose-.230,z_front-.388),.053,.052,FRAME,12)
            else:
                for x in (.281,.388):
                    round_lamp(sign*w*x,nose-.064,z_front-.080,.114 if style=='muscle' else .106,style)
        elif style=='city':
            lens_base = Vector((sign*w*.304,nose+.139,z_front+.029))
            surround = sphere('Inset oval headlamp seat',lens_base,(.166,.089,.200),paint)
            lens = sphere('Curved wide oval headlamp',lens_base+Vector((0,-.013,.018)),(.151,.073,.183),LAMP)
            for part in (surround,lens):
                part.rotation_euler.x = -.69
                part.rotation_euler.y = sign*.16
            round_lamp(sign*w*.287,nose-.101,z_front-.208,.042,style)
        elif style=='minivan':
            lamp = sphere('Wraparound oval van housing',(sign*w*.325,nose+.016,z_front-.071),(.194,.105,.122),FRAME)
            lamp.rotation_euler.z = sign*.39
            lens = sphere('Wraparound oval monovolume lens',(sign*w*.330,nose-.028,z_front-.06),(.180,.084,.103),LAMP)
            lens.rotation_euler.z = sign*.40
        elif style!='sport':
            width = w*(.182 if style in ('pickup','delivery') else .224)
            height = {'pickup':.309,'suv':.279,'workvan':.271,'delivery':.246,'wagon':.209,
                      'hatch':.207,'sedan':.224,'taxi':.239}[style]
            cube('Full depth headlamp cluster',(sign*w*.335,nose-.027,z_front-.076),
                 (width+.063,.158,height),CHROME if style=='suv' else WINDOW_SEAL,.053)
            cube('Molded cream headlamp lens',(sign*w*.309,nose-.103,z_front-.058),(width*.825,.059,height*.78),LAMP,.046)
            for reed in (-.265,-.14,-.01,.12,.245):
                point = (sign*w*.309+width*reed,nose-.133,z_front-.058)
                cube('Pressed optics inside headlamp',point,(.008,.007,height*.58),LAMP_REED,.003)
            cube('Horizontal headlamp cutoff',(sign*w*.309,nose-.139,z_front-.089),
                 (width*.72,.008,.018),REFLECTOR,.006)
            if style=='pickup':
                cube('Amber indicator under the main lamp',(sign*w*.318,nose-.117,z_front-.257),
                     (.133,.057,.068),AMBER,.024)
            else:
                cube('Amber corner lens in the same cluster',(sign*w*.424,nose-.075,z_front-.100),
                     (.089,.103,height*.59),AMBER,.025)
            if style=='wagon':
                cube('Divided reflector',(sign*w*.327,nose-.134,z_front-.059),(.014,.019,height*.73),CHROME,.005)
        if style in ('trail','muscle'):
            cube('Auxiliary amber marker',(sign*w*.439,nose-.021,z_front-.153),(.108,.102,.069),AMBER,.022)
        if style in ('suv','minivan'):
            round_lamp(cx,nose-.136,z_front-bumper_drop-.025,.056,style)
        if style=='city':
            rear_lens = sphere('Shallow rear quarter brake lens',(sign*w*.343,tail-.084,z_tail-.021),
                               (.053,.052,.125),TAIL)
            rear_lens.rotation_euler.x = -.48
            rear_lens.rotation_euler.z = sign*.28
            sphere('Flush reversing lens',(sign*w*.367,tail-.005,z_tail-.087),(.039,.015,.021),REVERSE)
        else:
            tail_h = .280 if style in ('delivery','workvan','minivan') else .115
            tail_x = w*(.391 if style in ('delivery','workvan','minivan','suv') else .334)
            cube('Rear lamp bezel',(sign*tail_x,tail+.007,z_tail-.069),(w*.165,.092,tail_h+.027),FRAME,.046)
            cube('Brake lens',(sign*tail_x,tail+.055,z_tail-.069),(w*.142,.048,tail_h),TAIL,.037)
            cube('Reverse lens',(sign*tail_x,tail+.077,z_tail-.103),(w*.081,.022,.033),REVERSE,.009)
            cube('Rear reflector gasket',(sign*tail_x,tail+.080,z_tail-.040),
                 (w*.126,.014,.016),MOLD,.005)
        mirror_y = ys[0]+l*.127
        mirror_z = point_on(samples,mirror_y/l)+.16
        cube('Mirror arm',(sign*w*.485,mirror_y,mirror_z),(.17,.115,.049),FRAME,.02)
        mirror_material = FRAME if style in ('pickup','trail','workvan','delivery','taxi') else paint
        mirror_dims = (.206,.185,.196) if style in ('workvan','delivery') else (.184,.169,.145)
        cube('Mirror housing',(sign*w*.535,mirror_y,mirror_z+.039),mirror_dims,mirror_material,.066)
        cube('Mirror insert',(sign*w*.548,mirror_y+.085,mirror_z+.035),(.149,.020,.071),GLASS,.024)
        if style in ('pickup','workvan','delivery','trail','suv'):
            cube('Corner running reflector',(sign*w*.427,nose-.125,z_front-bumper_drop-.048),
                 (.112,.038,.045),AMBER,.012)
        for y in ([ys[1]+.27] if style in ('low','sport','muscle','city','hatch','pickup') else [ys[1]+.25,(ys[1]+ys[2])*.5+.29]):
            pos = point_on(samples,y/l)-.129
            cube('Door pull',(sign*w*.501,y,pos),(.034,.144,.045),CHROME,.016)
        if style!='city':
            cube('Rocker molding',(sign*w*.469,0,max(.30,r*.82)),(.075,l*.43,.117),bar_mat,.029)
        if style=='workvan' or style=='delivery':
            cube('Cargo rail',(sign*w*.487,l*.161,samples[4]-.14),(.065,l*.47,.065),paint,.024)
        if style=='taxi':
            for j in range(21):
                for row in (0,1):
                    if (row+j)%2==0:
                        y = -l*.218+j*l*.025
                        x = sign*w*.492*shell_width(y/l,axles,l,style)
                        cube('Taxi checker belt',(x,y,.759+row*.066),(.023,l*.024,.065),DARK,.004)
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
            def side_duct(u,v):
                y = l*(.057+.143*u+.057*v)
                return (sign*w*(.455+.018*u+.049*v-.019*sin(pi*u)*sin(pi*v)),y,
                        .398+.447*v+.026*u*v)
            curved_patch('Shaped side intake wet edge',side_duct,paint,(sign,0,0),14,9)
            curved_patch('Deep black air path behind door',lambda u,v:Vector(side_duct(.24+.67*u,.12+v*.75))
                         +Vector((sign*.008,0,0)),BLACK,(sign,0,0),12,8)
            line('Rising aero rocker',[(sign*w*.473,-l*.19,.30),(sign*w*.48,.01,.30),
                                       (sign*w*.498,l*.178,.400)],.029,paint)
    if style not in ('sport','city','muscle','low'):
        cube('Front plate',(0,nose-.141,z_front-bumper_drop-.023),(.257,.021,.081),WHITEWALL,.013)
    cube('Rear plate',(0,tail+.106,z_tail-rear_drop+.114),(.322,.031,.090),WHITEWALL,.017)
    if style in ('wagon','suv','minivan'):
        for side in (-1,1):
            for y in (ys[1]+.15,ys[2]-.16):
                cube('Rack stand',(side*w*.273,y,h+.019),(.082,.165,.070),FRAME,.028)
            cube('Roof rail',(side*w*.273,(ys[1]+ys[2])*.5,h+.061),(.084,ys[2]-ys[1]-.12,.063),FRAME,.032)
    if style=='pickup':
        # The bed has real raised sides, a tailgate and a dark load floor.
        bottom,back = ys[3]+.025,tail-.078
        cube('Open load floor',(0,(bottom+back)*.5,1.069),(w*.81,back-bottom,.043),FRAME,.015)
        for side in (-1,1):
            cube('Pickup bed rails',(side*w*.421,(bottom+back)*.5,1.210),(.117,back-bottom,.299),paint,.067)
            cube('Black rail cap with a tie rail',(side*w*.423,(bottom+back)*.5,1.361),
                 (.127,back-bottom+.064,.054),FRAME,.018)
        cube('Tailgate',(0,back,1.204),(w*.89,.139,.341),paint,.061)
        for i in range(-4,5):
            cube('Pressed bed liner rib',(i*w*.082,(bottom+back)*.5,1.094),
                 (.054,back-bottom-.10,.017),ARCH_GREY,.007)
        cube('Tailgate inset handle',(0,back+.074,1.227),(.231,.029,.079),FRAME,.012)
    if style=='muscle':
        scoop_z = point_on(samples,-.30)
        curved_patch('Raised hood with faired scoop',lambda u,v:((u-.5)*.64,-l*.394+v*.72,
                  scoop_z+.152*(1-v)*sin(pi*u)),paint,(0,0,1),16,9)
        cube('Recessed air scoop mouth',(0,-l*.396,scoop_z+.061),(.454,.047,.107),DARK,.028)
    if style=='taxi':
        cube('Taxi roof lamp black plinth',(0,ys[1]+.185,h+.022),(.563,.333,.073),FRAME,.023)
        cube('Tall taxi roof lantern',(0,ys[1]+.185,h+.157),(.491,.286,.274),AMBER,.065)
        badge(key,(0,ys[1]+.030,h+.151),0,.68)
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
    cylinder('Brushed speedometer bezel',(0,-.435,1.269),(0,-.438,1.285),.077,.071,CHROME,20)
    line('Speedometer needle',[(0,-.438,1.286),(.025,-.458,1.290),(.042,-.475,1.292)],.009,AMBER)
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
