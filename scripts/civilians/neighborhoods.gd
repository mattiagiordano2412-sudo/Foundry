extends RefCounted
## Local schedules and pedestrian density for all 25 existing corridors.
## Order: identity key, three local activities, local population targets.
## Windows: morning (06–12), afternoon/evening (12–22), night (22–06).
const PLACES := [
	[&"financial",["ingressi e uffici","bar e commissioni","rientro e servizi"],[12,9,5]],
	[&"market",["banchi e consegne","spesa e caffè","chiusura delle botteghe"],[13,11,4]],
	[&"marina",["pontili e manutenzione","passeggiata sul porto","ultimo giro lungo la baia"],[8,13,6]],
	[&"beach",["corsa sul lido","bagnanti e foto","bordo del lido"],[7,12,4]],
	[&"falls",["escursioni alla cascata","belvedere e ritorno","ultimo tratto del sentiero"],[8,10,3]],
	[&"airfield",["turno del piazzale","consegne e servizi","controlli di fine turno"],[11,8,4]],
	[&"lookout",["salita al belvedere","passeggiata panoramica","ritorno verso casa"],[7,10,4]],
	[&"rail",["stazione e lavoro","rientro e cambio turno","attesa dell’ultima corsa"],[13,11,6]],
	[&"depot",["carico e scarico","lavori e consegne","ultimo giro del deposito"],[11,8,4]],
	[&"smalltown",["apertura delle botteghe","spesa e bar","passeggiata dopo cena"],[10,12,6]],
	[&"dock",["arrivo delle merci","manutenzione della banchina","sorveglianza del molo"],[12,8,4]],
	[&"estuary",["ispezione della passerella","passeggiata alla foce","rientro dal lungofiume"],[7,10,3]],
	[&"compact_port",["banchina e magazzino","fine delle consegne","presidio del molo"],[11,8,4]],
	[&"compact_square",["tragitto verso il lavoro","piazza e caffè","incontri di sera"],[11,12,6]],
	[&"compact_woods",["sentiero e segnaletica","giro del bosco","ritorno dal sentiero"],[7,10,3]],
	[&"compact_lido",["allenamento sul lungomare","spiaggia e foto","ultima passeggiata"],[7,12,4]],
	[&"compact_airfield",["turno di apertura","servizi del piazzale","chiusura del piazzale"],[10,8,4]],
	[&"compact_shops",["officine e fornitori","ritiro delle consegne","rientro dalle officine"],[10,9,4]],
	[&"compact_homes",["uscita da casa","spesa e vicinato","passeggiata residenziale"],[8,11,7]],
	[&"pine_fuel",["rifornimento e consegne","sosta e spesa","ultimo rifornimento"],[11,10,5]],
	[&"pine_cabins",["giro delle baite","sentiero e vicinato","rientro alle baite"],[7,10,4]],
	[&"pine_lake",["cammino al lago","belvedere e foto","rientro dal lago"],[7,11,3]],
	[&"hood_shops",["apertura e consegne","spesa e chiacchiere","ultime commissioni"],[11,13,6]],
	[&"hood_court",["allenamento del mattino","partite e incontri","bordo campo e rientro"],[6,13,7]],
	[&"hood_garage",["inizio del turno","ritiri e vicinato","rientro dai cortili"],[11,9,5]],
]
# Role scores documented in catalog order. Work and visitor patterns don't
# imply a temperament. Different profiles in the same role get a stable offset.
const ROLE_HOURS := [
	[8,1,0],[6,2,2],[8,3,0],[8,5,1],[9,6,0],[2,9,4],[4,9,5],[1,10,0],[8,4,0],[1,9,1],
	[7,8,2],[9,5,0],[8,3,1],[3,8,4],[9,3,1],[9,2,0],[8,4,1],[3,5,10],[9,3,0],[1,10,7],
]
const VISITS := {0:[1,7],1:[0],3:[2],5:[8],7:[0],8:[5],10:[8],12:[17],13:[18],18:[13],19:[20],20:[19],22:[23,24],23:[22],24:[22]}

static func period(hour: float) -> int:
	var h := fposmod(hour,24.0)
	return 0 if h>=6.0 and h<12.0 else (1 if h>=12.0 and h<22.0 else 2)

static func target(ward: int, block: int, low: bool) -> int:
	var cap: int = PLACES[ward][2][block]
	return maxi(3,cap-(2 if low else 0))

static func preference(person: Dictionary, ward: int, block: int) -> int:
	var kind := int(person.job)
	var id := int(person.id)
	var base: int = ROLE_HOURS[kind][block]
	# Critical local context: the same job has a different rhythm at the
	# foreshore, at the Hood court, and at the forecourt.
	if ward==23 and kind in [10,19]:
		base += 4 if block==1 else (-3 if block==0 else 2)
	elif ward==22 and kind in [4,2]:
		base += 4 if block==0 else 0
	elif ward==19 and kind in [14,2]:
		base += 3 if block==0 else 0
	elif ward==24 and kind in [18,2]:
		base += 4 if block==0 else 0
	elif ward==0 and kind in [0,3]:
		base += 4 if block==0 else 0
	return base*8+((id*127+block*13+ward*19)%23)

static func ranked(people: Array, ward: int, block: int) -> Array:
	var result := people.duplicate()
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var x := preference(a,ward,block)
		var y := preference(b,ward,block)
		return a.id<b.id if x==y else x>y)
	return result

static func destination(person: Dictionary, block: int, available: Dictionary) -> int:
	var home: int = person.ward
	var links: Array = VISITS.get(home,[])
	# One in eight locals takes a short visit in the late block. Use existing
	# identities/routes; no cross-world teleport or fabricated duplicate.
	if block==1 and int(person.slot) in [5,14] and not links.is_empty():
		var other: int = links[int(person.id)%links.size()]
		if available.has(other):
			return other
	return home

static func focus_fraction(person: Dictionary, ward: int, block: int) -> float:
	var job := int(person.job)
	# Working and visiting routes gather at different ends of a local corridor.
	# Anchor order is authored as in the catalog; do not extend across roads.
	match ward:
		0,7: return .19 if job in [0,1,3,16] and block==0 else .76
		1,22: return .24 if job in [2,4,14] else .72
		2,3,10,12,15: return .27 if job in [8,14,15,16] and block==0 else .82
		5,8,16,17,24: return .18 if job in [2,14,15,18] else .78
		19: return .34 if job in [2,14] else .76
		23: return .80 if job in [10,19] and block==1 else .27
		_: return .27 if job in [1,11,12,17] and block==0 else .78

static func assigned(wards: Array[Dictionary],block: int) -> Dictionary:
	var source := {}
	var groups := {}
	for ward in wards:
		source[ward.key] = ward
		groups[ward.key] = []
	for ward in wards:
		for person: Dictionary in ward.people:
			var dest := destination(person,block,source)
			var record := person.duplicate()
			record["visit_ward"] = dest
			record["activity"] = PLACES[dest][1][block]
			record["focus_fraction"] = focus_fraction(person,dest,block)
			if dest != person.ward:
				record["slot"] = 16+int(person.id)
			groups[dest].append(record)
	for key in groups:
		groups[key] = ranked(groups[key],int(key),block)
	return groups
