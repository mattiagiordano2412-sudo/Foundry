"""Build the shaped nose skin and its inset optics and air openings."""

from math import cos, pi, sin

from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

from nose_profiles import NOSES, GRILLES, LAMPS, SLATS


def soften_ring(points, steps=4, curvature=.62):
    sample = []
    count = len(points)
    for i, a in enumerate(points):
        b = points[(i+1) % count]
        left = (b-points[i-1])*(curvature*.5)
        right = (points[(i+2) % count]-a)*(curvature*.5)
        for step in range(steps):
            t = step/steps
            sample.append(a.lerp(b,t*t*(3-2*t)) + left*(t*(1-t)**2) + right*(t*t*(t-1)))
    return sample


def border(w, style):
    profile = NOSES[style]
    span = w*profile.width*.5
    contour = [Vector((0,0)), *(Vector((x*span,z)) for x,z in profile.contour), Vector((0,1))]
    contour += [Vector((-x,z)) for x,z in reversed(contour[1:-1])]
    return soften_ring(contour)


def mapping(w, nose_y, style):
    profile = NOSES[style]
    stations = (0,.145,.30,.45,.61,.785,1)

    def at(x, z, depth=0):
        i = sum(z>station for station in stations[1:-1])
        a,b = stations[i:i+2]
        t = min(1,max(0,(z-a)/(b-a)))
        height = b-a
        depth_start,depth_end = profile.profile[i:i+2]
        before,after = max(0,i-1),min(len(stations)-1,i+2)
        gradient = (depth_end-depth_start)/height
        tangent_a = (depth_end-profile.profile[before])/(b-stations[before])
        tangent_b = (profile.profile[after]-depth_start)/(stations[after]-a)
        if tangent_a*gradient<=0:
            tangent_a = 0
        if tangent_b*gradient<=0:
            tangent_b = 0
        y = (depth_start*(1-t*t*(3-2*t))+depth_end*t*t*(3-2*t)
             +t*(1-t)**2*height*tangent_a+t*t*(t-1)*height*tangent_b)
        corner = min(1.05,abs(x)/(w*.5))
        _,rise,corner_curve = profile.loft
        sweep = profile.sweep*corner**(corner_curve*2.7)*(.86+.24*z)
        shoulder = rise*corner**2*sin(pi*z*.84)**2
        height = profile.bottom+z*(profile.top-profile.bottom)+shoulder
        front_x = x*(1-profile.taper*corner**1.25*(.84+.16*sin(pi*z)))
        return Vector((front_x,nose_y+y+sweep+depth,height))

    return at


def opening_outline(spec, w, side):
    if spec.shape=='oval' or spec.shape=='egg':
        points = [(cos(i*pi/12)*(.47+.04*sin(i*pi/12)) if spec.shape=='egg' else cos(i*pi/12)*.5,
                   sin(i*pi/12)*.5) for i in range(24)]
    else:
        outlines = {
            'box': ((.5,0),(.49,.38),(.39,.5),(-.39,.5),(-.49,.38),(-.5,0),
                    (-.49,-.38),(-.39,-.5),(.39,-.5),(.49,-.38)),
            'swept_box': ((.5,.04),(.46,.29),(.34,.42),(-.38,.50),(-.5,.36),(-.5,-.35),
                          (-.35,-.49),(.29,-.47),(.44,-.32)),
            'chin': ((.50,.24),(.48,.41),(.31,.50),(-.31,.50),(-.48,.41),(-.50,.24),
                     (-.46,-.21),(-.33,-.43),(0,-.50),(.33,-.43),(.46,-.21)),
            'trapezoid': ((.50,-.19),(.46,-.42),(.32,-.50),(-.32,-.50),(-.46,-.42),(-.50,-.19),
                           (-.36,.41),(-.27,.50),(.27,.50),(.36,.41)),
            'low_contour': ((.5,0),(.48,.35),(.42,.49),(.31,.50),(.23,.39),(0,.37),
                            (-.23,.39),(-.31,.50),(-.42,.49),(-.48,.35),(-.5,0),
                            (-.46,-.37),(-.37,-.50),(-.21,-.44),(0,-.43),(.21,-.44),
                            (.37,-.50),(.46,-.37)),
            'duct': ((.49,-.16),(.41,.37),(.25,.5),(-.26,.43),(-.50,.32),(-.41,-.26),
                     (-.30,-.46),(.22,-.50),(.40,-.41)),
            'blade': ((.50,.28),(.42,.49),(.15,.43),(-.26,.27),(-.50,.03),(-.43,-.29),
                      (-.32,-.48),(.09,-.39),(.35,-.14)),
            'petal': ((.50,.12),(.39,.39),(.17,.48),(-.24,.49),(-.46,.36),(-.50,.10),
                      (-.42,-.31),(-.19,-.48),(.17,-.41),(.40,-.24)),
            'pickup_lamp': ((.5,0),(.46,.35),(.34,.48),(-.32,.50),(-.46,.37),(-.50,.09),
                            (-.47,-.37),(-.34,-.49),(.31,-.49),(.46,-.36)),
            'wagon_lamp': ((.5,0),(.486,.414),(.43,.48),(-.46,.5),(-.50,.407),(-.50,-.389),
                           (-.435,-.49),(.43,-.49),(.488,-.389)),
            'suv_lamp': ((.50,.13),(.44,.36),(.29,.48),(-.39,.49),(-.49,.38),(-.50,-.27),
                         (-.43,-.44),(-.31,-.50),(.28,-.48),(.43,-.31)),
            'work_lamp': ((.50,.22),(.44,.41),(.31,.44),(-.43,.5),(-.50,.38),(-.50,-.40),
                          (-.43,-.50),(.31,-.49),(.45,-.39)),
            'hatch_lamp': ((.50,.22),(.41,.44),(.33,.48),(-.40,.48),(-.49,.34),(-.50,-.33),
                           (-.40,-.47),(.31,-.50),(.47,-.36)),
            'sedan_lamp': ((.50,.09),(.47,.33),(.37,.45),(-.43,.49),(-.50,.34),(-.50,-.39),
                           (-.41,-.49),(.38,-.50),(.48,-.33)),
            'taxi_lamp': ((.50,.01),(.49,.29),(.38,.47),(-.42,.5),(-.49,.39),(-.50,-.39),
                          (-.41,-.49),(.35,-.49),(.47,-.33)),
            'delivery_lamp': ((.50,.23),(.39,.46),(.15,.50),(-.34,.49),(-.49,.37),(-.50,-.28),
                              (-.41,-.44),(-.28,-.49),(.29,-.46),(.46,-.27)),
            'pickup_grille': ((.50,.07),(.47,.40),(.37,.49),(-.37,.49),(-.47,.40),(-.50,.07),
                              (-.46,-.37),(-.37,-.49),(.37,-.49),(.46,-.37)),
            'slot': ((.48,.06),(.47,.38),(.31,.48),(-.31,.48),(-.47,.38),(-.48,.06),
                     (-.42,-.39),(-.27,-.49),(.27,-.49),(.42,-.39)),
            'wagon_grille': ((.50,0),(.485,.442),(.42,.49),(-.42,.49),(-.485,.442),(-.50,0),
                             (-.485,-.440),(-.42,-.49),(.42,-.49),(.485,-.44)),
            'truck_grille': ((.50,.27),(.45,.43),(.36,.49),(-.36,.49),(-.45,.43),(-.50,.27),
                             (-.44,-.29),(-.30,-.46),(0,-.50),(.30,-.46),(.44,-.29)),
            'van_grille': ((.50,.20),(.44,.40),(.31,.49),(-.31,.49),(-.44,.40),(-.50,.20),
                           (-.434,-.39),(-.32,-.49),(.32,-.49),(.434,-.39)),
            'sedan_grille': ((.50,.29),(.443,.436),(.31,.49),(-.31,.49),(-.443,.436),(-.50,.29),
                             (-.41,-.35),(-.32,-.48),(.32,-.48),(.41,-.35)),
            'muscle_grille': ((.50,.03),(.49,.38),(.41,.49),(-.41,.49),(-.49,.38),(-.50,.03),
                              (-.477,-.34),(-.406,-.49),(.406,-.49),(.477,-.34)),
            'taxi_grille': ((.50,.22),(.48,.41),(.34,.49),(-.34,.49),(-.48,.41),(-.50,.22),
                            (-.45,-.32),(-.34,-.47),(.34,-.47),(.45,-.32)),
            'delivery_grille': ((.50,.18),(.44,.39),(.28,.50),(-.28,.50),(-.44,.39),(-.50,.18),
                                (-.41,-.28),(-.27,-.47),(.27,-.47),(.41,-.28)),
            'hatch_mouth': ((.50,.18),(.45,.40),(.28,.47),(-.28,.47),(-.45,.40),(-.50,.18),
                            (-.46,-.24),(-.27,-.43),(0,-.49),(.27,-.43),(.46,-.24)),
            'city_mouth': ((.50,.28),(.44,.44),(.28,.48),(-.28,.48),(-.44,.44),(-.50,.28),
                           (-.42,-.25),(-.29,-.42),(0,-.50),(.29,-.42),(.42,-.25)),
            'minivan_mouth': ((.50,.15),(.44,.37),(.29,.45),(-.29,.45),(-.44,.37),(-.50,.15),
                              (-.42,-.30),(-.23,-.47),(0,-.50),(.23,-.47),(.42,-.30)),

        }
        points = soften_ring([Vector(p) for p in outlines[spec.shape]],2,.45)
    return [Vector((side*w*(spec.x+spec.width*x),spec.z+spec.height*z+spec.tilt*x)) for x,z in points]


def inside(point, polygon):
    x,z = point
    crossings = ((a.y>z)!=(b.y>z) and x<(b.x-a.x)*(z-a.y)/(b.y-a.y)+a.x
                 for a,b in zip(polygon,polygon[1:]+polygon[:1]))
    return sum(crossings)%2 == 1


def split_optics(spec, x, z):
    if spec.kind=='stacked':
        return 'amber' if z<-.297 and x>-.20 else 'lens_dark' if z<-.232 else 'lens'
    if spec.kind=='van':
        return 'amber' if z<-.223 else 'lens'
    if spec.kind=='van_half':
        return 'amber' if x>.185 and z>.005 else 'lens'
    if spec.kind in ('double_strip','strip'):
        if x>(.271 if spec.kind=='double_strip' else .282):
            return 'amber'
        if spec.kind=='double_strip' and -.161<x<-.117:
            return 'lens_dark'
    return 'lens'


def add_nose(verts, faces, slots, guide, width, nose_y, style, materials):
    """Fill the front ring with constrained triangles and fitted openings.

    The first ring comes from the body. The visible rim and the cavity
    walls reuse its coordinates. No flat nose caps sit behind the skin.
    """
    at = mapping(width,nose_y,style)
    indices = {label: idx for idx,label in enumerate(materials)}

    def triangle(a,b,c,material):
        faces.append((a,b,c))
        slots.append(indices[material])

    def ring_faces(outer,inner,material):
        for i,j in enumerate(outer):
            q = (i+1)%len(outer)
            triangle(j,outer[q],inner[q],material)
            triangle(j,inner[q],inner[i],material)

    def add_vertex(point, depth=0):
        verts.append(at(*point,depth))
        return len(verts)-1

    apertures = []
    for specs, group in ((GRILLES[style],'grille'),(LAMPS[style],'lamp')):
        for spec in specs:
            mirrored = group=='lamp' or spec.shape=='duct'
            for side in (-1,1) if mirrored else (1,):
                outline = opening_outline(spec,width,side)
                area = sum(a.x*b.y-a.y*b.x for a,b in zip(outline,outline[1:]+outline[:1]))
                if area<0:
                    outline.reverse()
                if not all(inside(p,guide) for p in outline):
                    raise ValueError(f"{style} {spec}: outside front skin")
                apertures.append((spec,group,side,outline))

    coords = list(guide)
    edges = [(i,(i+1)%len(guide)) for i in range(len(guide))]
    for _,_,_,outline in apertures:
        start = len(coords)
        coords.extend(outline)
        edges.extend((start+i,start+(i+1)%len(outline)) for i in range(len(outline)))
    # Each opening is fully contained and has a perimeter independent of
    # its neighbor. A point inside another opening indicates a bad layout.
    for i,(_,_,_,outline) in enumerate(apertures):
        for other_spec,_,_,other in apertures[:i]:
            overlaps = any(inside(p,other) for p in outline) or any(inside(p,outline) for p in other)
            if overlaps:
                raise ValueError(f"{style}: intersecting openings {apertures[i][0]} and {other_spec}")
    for iz in range(1,32):
        for ix in range(-24,25):
            p = Vector((width*ix/50,iz/32))
            if inside(p,guide) and not any(inside(p,opening) for _,_,_,opening in apertures):
                coords.append(p)

    points,_,cells,origins,_,_ = delaunay_2d_cdt(coords,edges,[],0,1e-7)
    body = len(guide)
    indices_by_input = {}
    skin_indices = []
    for p,sources in zip(points,origins):
        if sources and sources[0]<body:
            index = sources[0]
        else:
            index = add_vertex(p)
        skin_indices.append(index)
        for j in sources:
            indices_by_input[j] = index

    for cell in cells:
        a,b,c = (points[i] for i in cell)
        center = (a+b+c)/3
        if not inside(center,guide) or any(inside(center,opening) for _,_,_,opening in apertures):
            continue
        triangle(*(skin_indices[i] for i in cell),'paint')

    start = body
    for spec,group,side,outline in apertures:
        outer = [indices_by_input[i] for i in range(start,start+len(outline))]
        start += len(outline)
        attach_opening(verts,at,spec,group,side,outline,outer,width,ring_faces,triangle,add_vertex)


def attach_opening(verts, at, spec, group, side, outline, outer, width, ring_faces, triangle, vertex):
    center = Vector((side*spec.x*width,spec.z))

    def scaled_ring(scale, depth):
        return [vertex(center.lerp(p,scale),depth) for p in outline]

    def fan(ring, material, depth):
        inside_index = vertex(center,depth)
        for i,j in enumerate(ring):
            triangle(j,ring[(i+1)%len(ring)],inside_index,material)

    def fitted_bar(x,z,w,h,depth,material):
        # The inset grid and bars sit between the back and the sloped wall.
        corners = [(x-w*.5,z-h*.5),(x+w*.5,z-h*.5),
                   (x+w*.5,z+h*.5),(x-w*.5,z+h*.5)]
        back,front = [[vertex(p,depth+d) for p in corners] for d in (.014,0)]
        ring_faces(back,front,material)
        triangle(front[0],front[1],front[2],material)
        triangle(front[0],front[2],front[3],material)

    if group=='grille':
        bright = spec.kind in ('wagon_grid','truck_two','low_grid','muscle_four','taxi_grid')
        rim_material = 'chrome' if bright else 'trim' if spec.kind in ('pickup_three','van_three','sedan_grid') else 'paint'
        if spec.kind in ('deep','lower_slats','vertical','narrow','micro_two'):
            rim_material = 'trim' if spec.kind in ('narrow','micro_two') else 'paint'
        rolled = scaled_ring(.943,-.005)
        pocket = scaled_ring(.858,.018)
        bottom = scaled_ring(.792,.068)
        ring_faces(outer,rolled,rim_material)
        ring_faces(rolled,pocket,rim_material)
        ring_faces(pocket,bottom,'wall')
        fan(bottom,'dark',.074)
        if spec.kind in SLATS:
            count,thickness,uprights = SLATS[spec.kind]
            wide = spec.width*width
            x,z = center
            dark_bars = spec.kind in ('pickup_three','van_three','micro_two','lower_slats','narrow')
            for i in range(count):
                level = z+spec.height*((i+1)/(count+1)-.5)*.81
                span = .48 if spec.kind in ('muscle_four','low_grid') else .68
                finish = 'paint' if spec.kind=='pickup_three' else 'trim' if dark_bars else 'chrome' if bright else 'grey'
                fitted_bar(x,level,wide*span,spec.height*thickness,.030+.001*i,finish)
            for i in range(uprights):
                span = .46 if spec.kind=='low_grid' else .65
                location = x+wide*((i+1)/(uprights+1)-.5)*span
                fitted_bar(location,z,.012,spec.height*.715,.049,'grey')
        if spec.kind in ('muscle_four','low_grid'):
            is_low = spec.kind=='low_grid'
            for direction in (-1,1):
                for location in ((.281,.386) if is_low else (.260,.365)):
                    optical_circle(wide=width*.099,tall=.340 if is_low else .329,
                                   point=Vector((direction*location*width,spec.z)),
                                   depth=.012,vertex=vertex,ring_faces=ring_faces,triangle=triangle)
        return

    if spec.kind=='recovery':
        casing = scaled_ring(.975,-.018)
        shoulder = scaled_ring(.919,-.064)
        socket = scaled_ring(.733,-.070)
        inset = scaled_ring(.651,-.061)
        ring_faces(outer,casing,'offroad')
        ring_faces(casing,shoulder,'offroad')
        ring_faces(shoulder,socket,'grey')
        ring_faces(socket,inset,'trim')
        fan(inset,'offroad',-.059)
        return

    optical = spec.kind not in ('amber','fog')
    rim = 'lens_dark' if spec.kind in ('round','square','strip','sport') else 'chrome' if spec.kind=='fog' else 'paint'
    shoulder = scaled_ring(.921,-.003)
    glass = scaled_ring(.826,-.009)
    ring_faces(outer,shoulder,rim)
    ring_faces(shoulder,glass,'lens_dark' if optical else rim)
    # Radial samples keep the lens smoothly bent around the fender. The
    # amber and main reflectors are chambers of a shared molded unit.
    previous = glass
    for scale,depth in ((.705,-.019),(.460,-.024),(.225,-.027),(.035,-.028)):
        current = scaled_ring(scale,depth)
        for i,j in enumerate(previous):
            k = (i+1)%len(previous)
            a,b,c,d = j,previous[k],current[k],current[i]
            split_lens_face(verts,(a,b,c),triangle,at,center,spec,width,side)
            split_lens_face(verts,(a,c,d),triangle,at,center,spec,width,side)
        previous = current
    fan(previous,'amber' if spec.kind=='amber' else 'lens',-.028)


def split_lens_face(verts, face, triangle, at, center, spec, width, side):
    scale = at(0,1).z-at(0,0).z
    start = at(*center)
    cuts = {
        'strip': ((0,.282),), 'double_strip': ((0,-.161),(0,-.117),(0,.271)),
        'van': ((1,-.223),), 'van_half': ((0,.185),(1,.005)),
        'stacked': ((1,-.232),(1,-.297),(0,-.20)),
    }

    def coords(point):
        return side*(point.x-start.x)/(width*spec.width), (point.z-start.z)/(scale*spec.height)

    polygons = [face]
    for axis,limit in cuts.get(spec.kind,()):
        halves = []
        for polygon in polygons:
            positive,negative = [],[]
            for a,b in zip(polygon,polygon[1:]+polygon[:1]):
                da = coords(verts[a])[axis]-limit
                db = coords(verts[b])[axis]-limit
                (positive if da>=0 else negative).append(a)
                if (da>=0)!=(db>=0):
                    point = verts[a].lerp(verts[b],da/(da-db))
                    index = len(verts)
                    verts.append(point)
                    positive.append(index)
                    negative.append(index)
            halves.extend(half for half in (positive,negative) if len(half)>=3)
        polygons = halves
    for polygon in polygons:
        p = sum((verts[i] for i in polygon),Vector((0,0,0)))/len(polygon)
        material = 'amber' if spec.kind=='amber' else split_optics(spec,*coords(p))
        for i in range(1,len(polygon)-1):
            triangle(polygon[0],polygon[i],polygon[i+1],material)


def optical_circle(wide,tall,point,depth,vertex,ring_faces,triangle):
    circle = [(cos(i*pi/12)*wide*.5,sin(i*pi/12)*tall*.5) for i in range(24)]
    rings = [[vertex(point+Vector(p)*scale,depth+d) for p in circle]
             for scale,d in ((1,0),(.90,-.017),(.75,-.023),(.52,-.034),(.26,-.041))]
    for i,material in enumerate(('chrome','lens_dark','lens','lens')):
        ring_faces(rings[i],rings[i+1],material)
    center = vertex(point,depth-.044)
    for i,index in enumerate(rings[-1]):
        triangle(index,rings[-1][(i+1)%24],center,'lens')
