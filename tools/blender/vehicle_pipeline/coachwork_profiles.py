"""Side and rear proportions for the Alpha Sandbox cars.

The concept sheet defines the front three-quarter view. The rear profiles
extend each car's own silhouette and styling into the hidden views.
"""

from dataclasses import dataclass


@dataclass(frozen=True)
class Tail:
    # Rounded corner retreat, deck rake and the length of the blend into the side.
    sweep: float
    rake: float
    reach: float
    # Width fraction, height, recess from the tail deck, and finish of the bumper.
    bumper: tuple
    # Rear lamp center x fraction, height relative to deck, width fraction and height.
    lamp: tuple
    # Width and height of back glass, upper corners, wrap at the sides.
    glass: tuple


TAILS = {
    'pickup':   Tail(.101,.032,.15,(.905,.186,.343,'dark'),(.344,-.061,.122,.188),
                     (.713,.649,.100,.060)),
    'trail':    Tail(.091,.018,.13,(.937,.194,.318,'dark'),(.336,-.131,.116,.149),
                     (.792,.658,.061,.041)),
    'wagon':    Tail(.093,.029,.16,(.951,.150,.256,'satin'),(.315,-.097,.178,.137),
                     (.812,.660,.053,.041)),
    'suv':      Tail(.129,.038,.16,(.977,.243,.317,'paint'),(.342,-.072,.125,.204),
                     (.765,.632,.075,.074)),
    'workvan':  Tail(.084,.020,.11,(.970,.205,.251,'dark'),(.356,.082,.108,.283),
                     (0,0,0,0)),
    'hatch':    Tail(.156,.051,.23,(.957,.188,.236,'paint'),(.331,-.039,.176,.163),
                     (.734,.689,.089,.083)),
    'city':     Tail(.202,.063,.22,(.871,.173,.166,'paint'),(.309,.004,.119,.201),
                     (.725,.594,.148,.190)),
    'sedan':    Tail(.113,.029,.17,(.950,.178,.232,'paint'),(.312,-.096,.197,.129),
                     (.784,.720,.070,.062)),
    'low':      Tail(.121,.019,.19,(.974,.175,.273,'chrome'),(.339,-.103,.253,.122),
                     (.792,.686,.114,.095)),
    'muscle':   Tail(.118,.042,.20,(.942,.119,.274,'chrome'),(.280,-.120,.254,.130),
                     (.791,.706,.107,.099)),
    'sport':    Tail(.178,.060,.23,(.945,.177,.239,'paint'),(.306,-.081,.249,.077),
                     (.692,.623,.145,.135)),
    'taxi':     Tail(.087,.029,.145,(.969,.195,.303,'dark'),(.326,-.095,.197,.155),
                     (.791,.707,.069,.056)),
    'delivery': Tail(.146,.034,.17,(.939,.189,.240,'dark'),(.335,.027,.115,.228),
                     (0,0,0,0)),
    'minivan':  Tail(.157,.050,.20,(.960,.193,.275,'cream'),(.327,.056,.106,.183),
                     (.734,.614,.127,.146)),
}

# Both glass bands are tied to the A and D pillars. Front/rear upper corner
# insets are fractions of each window's length, rather than a common angle.
# upper edge, sill edge, leading and trailing corner inset, rounding.
SIDE_WINDOWS = {
    'pickup':   (.729,.967,.100,.026,.067), 'trail': (.743,.963,.022,.034,.047),
    'wagon':    (.742,.965,.070,.083,.061), 'suv': (.731,.965,.083,.101,.076),
    'workvan':  (.729,.966,.113,.025,.077), 'hatch': (.722,.961,.095,.154,.092),
    'city':     (.607,.971,.126,.141,.112), 'sedan': (.707,.961,.121,.133,.071),
    'low':      (.685,.966,.134,.151,.093), 'muscle': (.687,.945,.175,.181,.094),
    'sport':    (.627,.952,.162,.179,.104), 'taxi': (.722,.964,.096,.135,.064),
    'delivery': (.727,.963,.125,.043,.097), 'minivan': (.690,.950,.161,.141,.098),
}

# The crest is raised only through the nose-to-cowl transition. Values are
# maximum lift as a fraction of the existing crest-to-body height mismatch.
BONNET_BLEND = {
    'pickup': .57, 'trail': .86, 'wagon': .58, 'suv': .83, 'workvan': .41,
    'hatch': .44, 'city': .63, 'sedan': .61, 'low': .50, 'muscle': .64,
    'sport': .73, 'taxi': .52, 'delivery': .40, 'minivan': .46,
}
