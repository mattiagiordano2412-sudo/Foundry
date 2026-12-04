"""Projected front contours and aperture positions traced from the fleet sheet.

Profiles are in metres. Opening x and width are fractions of the full body
width. Opening heights and centers are fractions of the nose's own height,
measured upwards from the chin. Paired openings mirror across the centerline.
"""

from dataclasses import dataclass


@dataclass(frozen=True)
class Nose:
    bottom: float
    top: float
    width: float
    sweep: float
    # Inset in metres from the leading edge, from chin to hood.
    profile: tuple
    # Height of the upper bumper edge and finish.
    bumper: tuple
    # Rocker, bumper corner, side shoulder, lamp corner, bonnet shoulder, crown.
    contour: tuple


SQUARE = ((.74,.016),(.93,.102),(1,.366),(.983,.729),(.892,.921),(.58,.988))
ANGULAR = ((.73,.019),(.956,.133),(1,.397),(.974,.706),(.907,.911),(.59,.989))
ROUND = ((.64,.027),(.893,.148),(1,.360),(.988,.662),(.854,.867),(.57,.975))
AERO = ((.765,.023),(.954,.117),(1,.364),(.977,.695),(.848,.905),(.55,.977))

NOSES = {
    'pickup':   Nose(.548,1.201,.952,.129,(.286,.052,.006,.030,.057,.080,.139),(.452,'plastic'),SQUARE),
    'trail':    Nose(.557,1.215,.931,.122,(.286,.066,.005,.033,.059,.096,.149),(.340,'offroad'),SQUARE),
    'wagon':    Nose(.453,.934,.971,.107,(.226,.044,.005,.026,.040,.065,.119),(.471,'grey'),ANGULAR),
    'suv':      Nose(.536,1.286,.970,.146,(.245,.062,.007,.041,.051,.068,.142),(.478,'body'),ANGULAR),
    'workvan':  Nose(.447,1.176,.966,.151,(.214,.041,.006,.022,.042,.084,.226),(.371,'plastic'),SQUARE),
    'hatch':    Nose(.390,.916,.961,.157,(.210,.047,.007,.028,.049,.077,.153),(.478,'body'),ANGULAR),
    'city':     Nose(.377,.873,.948,.202,(.193,.067,.010,.025,.048,.100,.260),(.463,'body'),ROUND),
    'sedan':    Nose(.398,.959,.972,.128,(.216,.041,.009,.030,.051,.073,.123),(.453,'body'),ANGULAR),
    'low':      Nose(.327,.890,.983,.106,(.237,.043,.010,.005,.036,.071,.124),(.475,'chrome'),SQUARE),
    'muscle':   Nose(.419,1.048,.983,.110,(.244,.065,.026,.002,.025,.046,.127),(.377,'chrome'),ANGULAR),
    'sport':    Nose(.297,.894,.985,.189,(.222,.047,.004,.031,.071,.129,.256),(.55,'body'),AERO),
    'taxi':     Nose(.404,1.056,.983,.151,(.234,.053,.006,.027,.037,.064,.133),(.468,'plastic'),ANGULAR),
    'delivery': Nose(.396,1.058,.950,.169,(.207,.042,.007,.028,.050,.104,.206),(.396,'plastic'),ROUND),
    'minivan':  Nose(.386,1.002,.969,.173,(.204,.052,.008,.034,.065,.125,.246),(.538,'cream'),ROUND),
}


@dataclass(frozen=True)
class Opening:
    x: float
    z: float
    width: float
    height: float
    shape: str
    kind: str
    tilt: float = 0


# Lamps have their own perimeter and edge material. Split lenses share a
# housing, with the turn indicator outside or under the main reflector.
LAMPS = {
    'pickup':   (Opening(.328,.651,.194,.364,'box','square'),Opening(.325,.395,.136,.112,'box','amber')),
    'trail':    (Opening(.327,.646,.152,.298,'oval','round'),Opening(.329,.407,.085,.119,'box','amber'),Opening(.322,.193,.130,.236,'oval','recovery')),
    'wagon':    (Opening(.323,.673,.259,.349,'box','double_strip'),Opening(.337,.262,.111,.113,'box','amber')),
    'suv':      (Opening(.322,.735,.265,.375,'swept_box','stacked'),Opening(.343,.326,.087,.164,'oval','fog')),
    'workvan':  (Opening(.333,.563,.235,.388,'swept_box','van'),Opening(.337,.205,.095,.088,'box','amber')),
    'hatch':    (Opening(.325,.674,.252,.323,'swept_box','strip'),Opening(.330,.305,.097,.097,'box','amber')),
    'city':     (Opening(.298,.715,.183,.365,'egg','soft',.108),Opening(.331,.286,.063,.130,'oval','fog')),
    'sedan':    (Opening(.325,.661,.245,.309,'swept_box','strip'),Opening(.338,.276,.108,.103,'box','amber')),
    'low':      (Opening(.318,.261,.106,.100,'box','amber'),),
    'muscle':   (Opening(.457,.594,.032,.077,'box','amber'),),
    'sport':    (Opening(.316,.710,.243,.236,'blade','sport',.108),),
    'taxi':     (Opening(.333,.678,.229,.333,'swept_box','strip'),),
    'delivery': (Opening(.335,.589,.191,.313,'swept_box','van_half'),),
    'minivan':  (Opening(.314,.665,.254,.315,'petal','soft',.042),Opening(.326,.297,.077,.137,'oval','fog')),
}

# Complete grille openings and air ducts. The lowrider and muscle car have
# four round lamps, but only the latter shares one full-width black pocket.
GRILLES = {
    'pickup':   (Opening(0,.637,.427,.418,'box','pickup_three'),),
    'trail':    tuple(Opening(i*.065,.660,.047,.377,'box','vertical') for i in range(-3,4)),
    'wagon':    (Opening(0,.672,.379,.340,'box','wagon_grid'),),
    'suv':      (Opening(0,.731,.350,.385,'box','truck_two'),
                 Opening(0,.334,.455,.153,'box','deep')),
    'workvan':  (Opening(0,.575,.413,.438,'box','van_three'),),
    'hatch':    (Opening(0,.663,.326,.117,'chin','narrow'),
                 Opening(0,.319,.449,.180,'chin','lower_slats')),
    'city':     (Opening(0,.329,.461,.167,'chin','lower_slats'),),
    'sedan':    (Opening(0,.657,.389,.310,'box','sedan_grid'),
                 Opening(0,.284,.436,.140,'chin','deep')),
    'low':      (Opening(0,.646,.914,.423,'low_contour','low_grid'),),
    'muscle':   (Opening(0,.596,.865,.456,'box','muscle_four'),Opening(0,.225,.445,.108,'chin','deep')),
    'sport':    (Opening(0,.271,.467,.310,'trapezoid','lower_slats'),
                 Opening(.355,.293,.177,.308,'duct','deep')),
    'taxi':     (Opening(0,.664,.397,.328,'box','taxi_grid'),Opening(0,.296,.466,.131,'chin','deep')),
    'delivery': (Opening(0,.561,.300,.155,'chin','micro_two'),),
    'minivan':  (Opening(0,.632,.315,.135,'chin','narrow'),Opening(0,.317,.407,.147,'chin','lower_slats')),
}

SLATS = {
    # Horizontal slats, thickness relative to cavity height, vertical bars.
    'pickup_three': (2,.158,0), 'wagon_grid': (3,.048,3), 'truck_two': (1,.285,0),
    'van_three': (2,.164,0), 'narrow': (1,.125,0), 'lower_slats': (3,.052,0),
    'sedan_grid': (3,.062,1), 'low_grid': (4,.048,5), 'muscle_four': (2,.067,1),
    'taxi_grid': (3,.073,3), 'micro_two': (1,.132,0),
}
