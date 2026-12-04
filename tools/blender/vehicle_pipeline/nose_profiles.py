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
    # Transition length as a fraction of body length, fender rise, corner exponent.
    loft: tuple
    # The face narrows toward its leading corners while the fenders keep their track.
    taper: float = 0


# Hand-set cross-sections, from the bottom center up to the hood crown.
# The separate loft controls describe how far the shape continues backwards,
# how much the fenders stand above the centre and how the leading corners turn.
NOSES = {
    # High, compact truck nose with a deep chin and mild dome under the cab.
    'pickup': Nose(.443,1.235,.932,.118,(.238,.075,.002,.025,.048,.077,.153),(.415,'plastic'),
                   ((.68,.012),(.938,.097),(1,.304),(.990,.695),(.876,.923),(.565,.996)),(.208,.029,.72),.032),
    # Upright radiator panel between high fenders. The bumper stands proud.
    'trail': Nose(.598,1.354,.908,.099,(.258,.061,-.027,.001,.052,.065,.114),(.287,'offroad'),
                  ((.74,.026),(.980,.108),(1,.300),(.944,.757),(.883,.945),(.615,.998)),(.220,.035,.75)),
    # Horizontal wagon bonnet with square corners and a shallow roll into the lights.
    'wagon': Nose(.429,.960,.997,.086,(.170,.064,-.009,.020,.051,.068,.126),(.423,'grey'),
                  ((.830,.018),(.976,.083),(1,.353),(.985,.731),(.950,.941),(.734,.995)),(.221,.010,.95),.023),
    # A full lower bumper, a high grille and rolled shoulders on the SUV.
    'suv': Nose(.479,1.330,.972,.130,(.211,.069,.002,.047,.107,.116,.148),(.457,'body'),
                ((.670,.009),(.908,.083),(1,.342),(.988,.701),(.917,.918),(.649,.995)),(.249,.052,.82),.028),
    # Near-vertical truck grille, with a plane above it leading to a recessed cowl.
    'workvan': Nose(.399,1.178,.927,.171,(.219,.053,.003,.022,.051,.116,.322),(.399,'plastic'),
                    ((.771,.014),(.942,.086),(1,.336),(.998,.657),(.893,.868),(.662,.974)),(.187,.018,.77),.068),
    # Low, nearly horizontal grille with corner lamps following the fenders outward.
    'hatch': Nose(.373,.887,.965,.159,(.153,.047,.002,.021,.054,.084,.173),(.427,'body'),
                  ((.733,.036),(.924,.155),(1,.385),(.983,.694),(.899,.919),(.570,.988)),(.227,.018,.83),.032),
    # An ovoid top line, an inset bonnet and pear-shaped lenses on the outer roll.
    'city': Nose(.369,.960,.941,.248,(.183,.074,.005,.009,.057,.161,.337),(.441,'body'),
                 ((.579,.015),(.836,.141),(1,.379),(.967,.637),(.838,.857),(.533,.968)),(.255,.043,.66),.027),
    # Tall, flat peak with a heavy burgundy valance and rectangular optics.
    'sedan': Nose(.355,1.009,.973,.148,(.151,.048,.000,.025,.046,.066,.132),(.465,'body'),
                  ((.808,.012),(.959,.112),(1,.380),(.998,.710),(.944,.924),(.686,.994)),(.228,.024,.84),.026),
    # Broad, low two-tier chrome front that bends back only at the dual lamps.
    'low': Nose(.318,.887,1.006,.104,(.175,.041,-.020,.015,.048,.078,.131),(.436,'chrome'),
                ((.867,.018),(.986,.090),(1,.323),(.998,.761),(.950,.938),(.707,.991)),(.200,.018,.97)),
    # A shallow V in plan, a thick bonnet and an uninterrupted black lamp panel.
    'muscle': Nose(.395,1.118,.984,.144,(.228,.067,.020,-.006,.021,.045,.112),(.389,'chrome'),
                   ((.688,.021),(.908,.094),(1,.373),(.993,.765),(.930,.930),(.617,.986)),(.230,.052,.76)),
    # Narrow nose at the lip, high fender-mounted lenses and three large ducts.
    'sport': Nose(.253,.913,.992,.258,(.189,.044,-.003,.039,.096,.192,.371),(.523,'body'),
                  ((.750,.019),(.971,.114),(1,.393),(.982,.715),(.912,.887),(.535,.975)),(.252,.105,.69),.157),
    # Squarer sedan centre grille and a solid, dark bumper turned in at the corners.
    'taxi': Nose(.374,1.050,.970,.114,(.178,.046,-.016,.031,.047,.072,.149),(.426,'plastic'),
                 ((.806,.018),(.969,.095),(1,.372),(.978,.697),(.925,.911),(.698,.989)),(.198,.014,.91),.046),
    # A rounded forward cab, with narrower optics and a short low mouth.
    'delivery': Nose(.414,1.084,.923,.186,(.171,.048,.002,.031,.064,.148,.258),(.389,'plastic'),
                     ((.708,.020),(.941,.119),(1,.331),(.963,.639),(.830,.873),(.619,.971)),(.216,.022,.81),.036),
    # Sloping bonnet continued from the glass, with an ivory wrap and broad lenses.
    'minivan': Nose(.337,1.054,.960,.235,(.198,.064,.004,.012,.057,.145,.331),(.526,'cream'),
                    ((.665,.017),(.915,.121),(1,.381),(.978,.659),(.839,.883),(.588,.978)),(.233,.026,.81),.086),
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
    'pickup':   (Opening(.331,.652,.183,.367,'pickup_lamp','square'),Opening(.326,.382,.142,.118,'box','amber')),
    'trail':    (Opening(.324,.628,.142,.354,'oval','round'),Opening(.326,.364,.088,.106,'box','amber'),Opening(.318,.183,.126,.215,'oval','recovery')),
    'wagon':    (Opening(.337,.671,.251,.389,'wagon_lamp','double_strip'),Opening(.337,.262,.111,.113,'box','amber')),
    'suv':      (Opening(.329,.714,.244,.367,'suv_lamp','stacked'),Opening(.343,.326,.087,.164,'oval','fog')),
    'workvan':  (Opening(.335,.548,.230,.370,'work_lamp','van'),Opening(.344,.188,.107,.106,'box','amber')),
    'hatch':    (Opening(.330,.664,.259,.363,'hatch_lamp','strip'),Opening(.330,.305,.097,.097,'box','amber')),
    'city':     (Opening(.296,.687,.198,.407,'egg','soft',.149),Opening(.331,.286,.063,.130,'oval','fog')),
    'sedan':    (Opening(.336,.675,.265,.338,'sedan_lamp','strip'),Opening(.338,.276,.108,.103,'box','amber')),
    'low':      (Opening(.318,.261,.106,.100,'box','amber'),),
    'muscle':   (Opening(.457,.594,.032,.077,'box','amber'),),
    'sport':    (Opening(.313,.713,.250,.241,'blade','sport',.150),),
    'taxi':     (Opening(.333,.686,.249,.370,'taxi_lamp','strip'),),
    'delivery': (Opening(.335,.590,.191,.350,'delivery_lamp','van_half'),),
    'minivan':  (Opening(.319,.647,.267,.310,'petal','van_half',.068),Opening(.326,.297,.077,.137,'oval','fog')),
}

# Complete grille openings and air ducts. The lowrider and muscle car have
# four round lamps, but only the latter shares one full-width black pocket.
GRILLES = {
    'pickup':   (Opening(0,.613,.451,.474,'pickup_grille','pickup_three'),),
    'trail':    tuple(Opening(i*.067,.644,.045,.490,'slot','vertical') for i in range(-3,4)),
    'wagon':    (Opening(0,.661,.411,.393,'wagon_grille','wagon_grid'),),
    'suv':      (Opening(0,.712,.377,.422,'truck_grille','truck_two'),
                 Opening(0,.300,.423,.172,'chin','deep')),
    'workvan':  (Opening(0,.580,.397,.470,'van_grille','van_three'),),
    'hatch':    (Opening(0,.663,.326,.117,'chin','narrow'),
                 Opening(0,.297,.488,.207,'hatch_mouth','lower_slats')),
    'city':     (Opening(0,.312,.466,.191,'city_mouth','lower_slats'),),
    'sedan':    (Opening(0,.667,.384,.373,'sedan_grille','sedan_grid'),
                 Opening(0,.284,.436,.140,'chin','deep')),
    'low':      (Opening(0,.634,.916,.445,'low_contour','low_grid'),),
    'muscle':   (Opening(0,.606,.873,.471,'muscle_grille','muscle_four'),Opening(0,.225,.445,.108,'chin','deep')),
    'sport':    (Opening(0,.264,.478,.318,'trapezoid','lower_slats'),
                 Opening(.357,.292,.194,.328,'duct','deep')),
    'taxi':     (Opening(0,.673,.387,.394,'taxi_grille','taxi_grid'),Opening(0,.296,.466,.131,'chin','deep')),
    'delivery': (Opening(0,.570,.294,.209,'delivery_grille','micro_two'),),
    'minivan':  (Opening(0,.632,.315,.135,'chin','narrow'),Opening(0,.284,.446,.173,'minivan_mouth','lower_slats')),
}

SLATS = {
    # Horizontal slats, thickness relative to cavity height, vertical bars.
    'pickup_three': (2,.158,0), 'wagon_grid': (3,.048,3), 'truck_two': (1,.285,0),
    'van_three': (2,.164,0), 'narrow': (1,.125,0), 'lower_slats': (3,.052,0),
    'sedan_grid': (3,.062,1), 'low_grid': (4,.048,5), 'muscle_four': (2,.067,1),
    'taxi_grid': (3,.073,3), 'micro_two': (1,.132,0),
}
