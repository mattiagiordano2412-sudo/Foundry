"""Rest volumes shared by the mesh generator and the skin weights."""
import numpy as np


def smoothstep(start, end, value):
    fraction = np.clip((value - start) / (end - start), 0, 1)
    return fraction * fraction * (3 - 2 * fraction)


def ellipsoid(x, y, z, center, radii):
    dx, dy, dz = x - center[0], y - center[1], z - center[2]
    a, b, c = radii
    radial_length = np.sqrt((dx/a)**2 + (dy/b)**2 + (dz/c)**2)
    gradient_length = np.sqrt((dx/a**2)**2 + (dy/b**2)**2 + (dz/c**2)**2)
    return np.where(gradient_length > 1e-6,
                    radial_length*(radial_length-1)/np.maximum(gradient_length, 1e-6),
                    -min(radii))


def tube(x, y, z, a, b, start, end):
    d = np.subtract(b, a)
    ax, ay, az = x-a[0], y-a[1], z-a[2]
    along = np.clip((ax*d[0]+ay*d[1]+az*d[2])/np.dot(d, d), 0, 1)
    return np.sqrt((ax-d[0]*along)**2+(ay-d[1]*along)**2+(az-d[2]*along)**2) - start - (end-start)*along


def merge(a, b, radius):
    return np.minimum(a, b)-.25/radius*np.maximum(radius-np.abs(a-b), 0)**2


def character_regions(x, y, z):
    torso = merge(ellipsoid(x, y, z, (0,.024,.858), (.215,.162,.369)),
                  ellipsoid(x, y, z, (0,.019,.665), (.210,.151,.184)), .096)
    arms = []
    legs = []
    for side in (1, -1):
        limb_x = x*side
        # The inside forearm has clearance against the torso. It broadens toward
        # the shoulder, and the fist keeps its original rest shape and socket.
        inside = 1-smoothstep(.31,.38,limb_x)
        clearance = .081*np.exp(-((z-.969)/.102)**2)*(.62+.38*inside)
        arm_x = limb_x-clearance
        upper = tube(arm_x, y, z, (.176,.011,1.083), (.319,.012,.862), .104, .070)
        lower = tube(arm_x, y, z, (.319,.012,.862), (.386,-.013,.692), .072, .058)
        fist = ellipsoid(limb_x, y, z, (.405,-.025,.616), (.077,.076,.085))
        thumb = ellipsoid(limb_x, y, z, (.368,-.066,.641), (.038,.040,.048))
        arms.append(merge(merge(upper, lower, .061), merge(fist, thumb, .020), .053))
        thigh = tube(limb_x, y, z, (.128,.018,.649), (.174,-.001,.329), .105, .082)
        shin = tube(limb_x, y, z, (.174,-.001,.329), (.197,.022,.091), .083, .062)
        foot = ellipsoid(limb_x, y, z, (.197,-.037,.059), (.070,.103,.057))
        legs.append(merge(merge(thigh, shin, .071), foot, .043))
    neck = ellipsoid(x, y, z, (0,.012,1.21), (.104,.100,.105))
    head = ellipsoid(x, y, z, (0,0,1.455), (.268,.244,.261))
    return merge(torso, neck, .042), arms, legs, head
