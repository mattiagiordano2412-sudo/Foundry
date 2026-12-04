"""Front elevations read independently from the approved fourteen-car sheet.

Horizontal coordinates are fractions of the entire body width. Heights and
depths are metres relative to the hood's centerline at the leading edge.
"""

# Total width, height, downward offset, corner wrap, depth, finish.
BUMPERS = {
    'pickup': (.99,.262,.376,.095,.188,'plastic'),
    'trail': (1.01,.240,.392,.078,.199,'offroad'),
    'wagon': (1.00,.181,.260,.128,.139,'grey'),
    'suv': (1.01,.336,.310,.153,.149,'body'),
    'workvan': (1.01,.243,.393,.149,.176,'plastic'),
    'hatch': (.98,.226,.261,.142,.137,'body'),
    'city': (.96,.244,.237,.152,.105,'body'),
    'sedan': (.99,.246,.276,.117,.158,'body'),
    'low': (1.014,.205,.251,.112,.166,'chrome'),
    'muscle': (.985,.110,.269,.111,.145,'chrome'),
    'sport': (.99,.262,.242,.208,.092,'body'),
    'taxi': (1.00,.251,.330,.121,.174,'plastic'),
    'delivery': (.995,.245,.313,.165,.161,'plastic'),
    'minivan': (1.004,.300,.275,.173,.154,'cream'),
}

# x center, z relative to hood, width as a fraction of body, height, radius,
# sweep extra (metres), lens geometry.
LAMPS = {
    'pickup': ((.346,-.133,.151,.239,.050,0,'square'),),
    'trail': ((.332,-.119,.148,.243,.118,-.005,'round'),),
    'wagon': ((.343,-.100,.177,.165,.023,.014,'divided'),),
    'suv': ((.322,-.080,.222,.153,.043,.005,'divided'),),
    'workvan': ((.348,-.147,.169,.207,.034,.047,'divided'),),
    'hatch': ((.317,-.085,.211,.157,.028,.016,'square'),),
    'city': ((.327,+.108,.163,.223,.090,.061,'egg'),),
    'sedan': ((.326,-.098,.193,.181,.033,.011,'square'),),
    'low': ((.286,-.069,.110,.161,.078,-.007,'round'),
            (.405,-.070,.111,.172,.078,-.001,'round')),
    'muscle': ((.287,-.091,.108,.177,.082,-.006,'round'),
               (.405,-.088,.113,.182,.087,-.003,'round')),
    'sport': ((.336,+.102,.215,.132,.045,.080,'sweep'),),
    'taxi': ((.318,-.100,.199,.173,.025,.013,'square'),),
    'delivery': ((.345,-.116,.162,.204,.043,.033,'square'),),
    'minivan': ((.317,-.005,.228,.196,.084,.085,'egg'),),
}

# The amber lens placement follows the reference. Split lenses with lower
# ambers share one housing by keeping the molding between the two optics.
MARKERS = {
    'pickup': ((.351,-.299,.106,.074,.010,0),),
    'trail': ((.335,-.284,.072,.077,.020,.008),),
    'wagon': ((.445,-.101,.049,.142,.010,.030),(.342,-.285,.116,.047,.012,-.071)),
    'suv': ((.391,-.186,.097,.057,.020,.029),),
    'workvan': ((.347,-.284,.150,.070,.013,.047),),
    'hatch': ((.435,-.084,.062,.145,.018,.041),(.340,-.278,.113,.057,.019,-.051)),
    'city': (),
    'sedan': ((.439,-.096,.056,.157,.018,.040),(.333,-.312,.113,.048,.010,-.065)),
    'low': ((.331,-.221,.084,.052,.017,-.070),),
    'muscle': ((.473,-.112,.045,.069,.016,.027),),
    'sport': (),
    'taxi': ((.441,-.108,.056,.157,.018,.036),),
    'delivery': ((.412,-.178,.053,.097,.015,.057),),
    'minivan': (),
}
