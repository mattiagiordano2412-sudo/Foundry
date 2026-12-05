extends RefCounted

const CountyLayout := preload("res://scripts/island/outskirts_layout.gd")
const DistrictCast := preload("res://scripts/civilians/district_cast.gd")

# Map, name, two anchors on the public pedestrian route, half width, and roles.
# A broader concourse can support several parallel routes around the anchors.
const ZONES := [
	[&"metro","Downtown · viale finanziario",Vector2(-1139,-365),Vector2(-1090,-365),4.3,[0,1,2,3],true],
	[&"metro","Mercato occidentale",Vector2(-1446,-231),Vector2(-1464,-272),5.5,[4,5,6,2],true],
	[&"metro","Marina · passeggiata",Vector2(1241,1133),Vector2(1205,1090),6.0,[7,8,2,5],false],
	[&"metro","Lido settentrionale",Vector2(-273,-925),Vector2(-201,-925),5.6,[7,9,10,5],false],
	[&"metro","Foresta · sentiero della cascata",Vector2(1115,-366),Vector2(1151,-366),4.1,[11,12,13,9],false],
	[&"metro","Aerodromo · piazzale pubblico",Vector2(641,-548),Vector2(681,-548),5.2,[14,15,2,16],false],
	[&"metro","Colline · belvedere",Vector2(-1292,471),Vector2(-1242,531),7.8,[17,13,10,3],false],
	[&"metro","Valle · stazione e studi",Vector2(286,690),Vector2(326,690),6.4,[3,1,16,2],true],
	[&"metro","Deposito Sud",Vector2(-459,571),Vector2(-475,540),5.8,[15,14,2,18],false],
	[&"metro","Piccola Città",Vector2(744,256),Vector2(768,220),5.6,[17,6,5,2],true],
	[&"metro","Porto · banchina di servizio",Vector2(-1654,-915),Vector2(-1659,-882),5.0,[15,14,8,16],false],
	[&"metro","Foce · passerelle",Vector2(-222,1187),Vector2(-190,1225),9.2,[8,11,13,9],false],
	[&"compact","Isola compatta · porto",Vector2(-174,-119),Vector2(-180,-87),4.2,[15,14,2,18],false],
	[&"compact","Isola compatta · piazza",Vector2(-100,-60),Vector2(-70,-58),4.4,[0,3,5,6],true],
	[&"compact","Isola compatta · bosco",Vector2(57,21),Vector2(81,6),4.3,[11,12,13,9],false],
	[&"compact","Isola compatta · lido",Vector2(-37,-124),Vector2(-8,-122),5.1,[7,9,10,5],false],
	[&"compact","Isola compatta · aerodromo",Vector2(44,-46),Vector2(75,-48),4.5,[14,15,16,18],false],
	[&"compact","Isola compatta · officine",Vector2(-113,83),Vector2(-122,56),5.2,[18,2,15,6],false],
	[&"compact","Isola compatta · quartiere residenziale",Vector2(76,120),Vector2(96,102),5.5,[17,10,5,6],true],
	[&"pine","Pine Creek · distributore",Vector2(8,-13.1),Vector2(15,-24.4),3.7,[5,14,12,2],true],
	[&"pine","Pine Creek · cabine e anello",Vector2(-9,4.7),Vector2(-26,4.1),3.4,[11,12,17,13],false],
	[&"hood","Pine Creek · lago orientale",Vector2(43,24.5),Vector2(70,23.2),3.6,[11,12,13,9],false],
	[&"hood","Hood · minimarket e botteghe",Vector2(-60,-74.7),Vector2(-88,-74.7),4.1,[4,5,2,6],true],
	[&"hood","Hood · campetto",Vector2(-72,-59.2),Vector2(-101,-57.7),4.2,[10,19,17,6],false],
	[&"hood","Hood · officine e cortili",Vector2(-108,-75.1),Vector2(-151,-75.1),4.2,[18,2,17,19],true],
]
# Role, core wardrobe, regular gesture, two habits, and normal walking speed.
const JOBS := [
	["Impiegata",0,1,"controlla l’orologio","riordina i documenti",1.33],
	["Addetto ai servizi",4,2,"fa il giro degli ingressi","consulta il taccuino",1.20],
	["Corriere",2,3,"si orienta con il telefono","sistema la tracolla",1.61],
	["Pendolare",0,2,"aspetta al capolinea","controlla la banchina",1.41],
	["Commerciante",1,3,"sistema la borsa della spesa","fa una pausa fuori dal negozio",1.08],
	["Cliente",4,3,"si ferma davanti alle vetrine","controlla la lista della spesa",1.13],
	["Barista",1,4,"si prende una pausa col bicchiere","si affaccia sull’ingresso",1.18],
	["Bagnante",8,5,"ammira il mare","fa una foto alla baia",1.02],
	["Addetto alla marina",7,2,"controlla il pontile","rilegge una nota di lavoro",1.26],
	["Turista",8,5,"si ferma per fare foto","indica il panorama",1.17],
	["Sportiva",3,6,"si stira le braccia","riprende a camminare con passo rapido",1.65],
	["Escursionista",5,5,"controlla l’imbocco del sentiero","si ferma al belvedere",1.28],
	["Guida del parco",5,2,"verifica la segnaletica","controlla il suo itinerario",1.30],
	["Visitatore",9,4,"si prende una pausa","si guarda intorno con calma",1.01],
	["Addetta alla manutenzione",6,2,"passa in rassegna il piazzale","controlla la lista dei lavori",1.24],
	["Magazziniere",6,3,"fa avanti e indietro dall’area di consegna","sistema l’attrezzatura",1.30],
	["Tecnica",7,2,"controlla il taccuino","ispeziona la zona di servizio",1.32],
	["Residente",9,4,"si ferma a riposare","saluta lungo il percorso",.97],
	["Meccanico",7,1,"sistema i guanti","si ferma fuori dall’officina",1.14],
	["Giocatore al campetto",3,6,"fa due movimenti di riscaldamento","aspetta a bordo campo",1.55],
]
const PEOPLE_PER_ZONE := 16
const ALTERNATE_WARDROBE := [4,7,5,9,4,0,9,3,6,9,8,2,7,4,7,2,6,4,6,8]
const FIRST := ["Ari","Nina","Leo","Iris","Bruno","Lina","Milo","Sofia","Noa","Marta","Teo","Ada",
	"Rita","Luca","Eva","Yuri","Zoe","Enzo","Dalia","Nico","Vera","Omar","Mina","Ivo","Lio"]
const LAST := ["Costa","Moretti","Riva","Pini","Solano","Sanna","Faro","Valli","Lago","Marin",
	"Zeno","Serra","Vento","Leoni","Canale","Basso"]
const COLORS := ["#407171","#ad664c","#436d8f","#93759a","#d39b4e","#678759","#895659","#294950",
	"#b4a07e","#626a80","#ca8072","#467e94","#7b8969","#744d54","#8c744f","#657eb5"]
const HAIR := ["#282830","#5d3426","#d9a95e","#815040","#916847","#433028","#aeb0b6","#884333","#20232b","#c8b9a2"]

const WARD_PALETTE := [
	["#354a58","#5d515d","#41534d","#6c6252","#515f7d","#825d50"], # downtown
	["#806447","#a3755b","#58756a","#633f4f","#5b6d84","#a58e5f"], # shops + homes
	["#446f7c","#89a5a2","#a57768","#aa956a","#637e98","#bdb397"], # waterfront
	["#56694d","#78794f","#6e6552","#9c8660","#55726c","#925e49"], # forest and lake
	["#585e64","#596578","#7a694f","#536c64","#6f5653","#a3845f"], # transport/service
	["#6d586f","#40667c","#75734d","#8c5a51","#577268","#827060"], # Hood 
]
const WARD_FAMILY := [0,1,2,2,3,4,3,0,4,1,4,2,4,0,3,2,4,4,1,4,3,3,5,5,5]
const PERSONA := ["Prudente","Diretto","Socievole","Premuroso","Osservatore"]
const IMPULSE := ["misura le distanze","va dritto per la sua strada","cerca compagnia","nota chi ha bisogno","studia quel che succede"]
const RHYTHM := ["con pause brevi","senza fretta","con passo deciso","con soste frequenti"]

# The seven compact-map groups keep all their existing identities, but now
# live on appropriate public routes in Metropoli instead of an alternate map.
const UNIFIED_COMPACT_HOMES := {12:10,13:1,14:4,15:3,16:5,17:8,18:9}

static func zones(map: StringName, include_hood: bool) -> Array[Dictionary]:
	var selected: Array[Dictionary] = []
	for i in ZONES.size():
		var entry: Array = ZONES[i]
		var county: bool = entry[0] in [&"pine",&"hood"]
		var compact: bool = map==&"unified" and UNIFIED_COMPACT_HOMES.has(i)
		if map!=&"unified" and entry[0]!=map and not (map==&"pine" and include_hood and entry[0]==&"hood"):
			continue
		var bias := CountyLayout.OFFSET if map==&"unified" and county else Vector2.ZERO
		var route := PackedVector2Array([entry[2]+bias,entry[3]+bias])
		var width: float = entry[4]
		var crossing: bool = entry[6]
		var display_name: String = entry[1]
		var profiles := people_at(i)
		if compact:
			var host: Array=ZONES[UNIFIED_COMPACT_HOMES[i]]
			var a: Vector2=host[2]
			var b: Vector2=host[3]
			# Retain the proven corridor, with its own offset focal points.
			route=PackedVector2Array([a.lerp(b,.13),a.lerp(b,.95)])
			width=host[4]
			crossing=host[6]
			display_name=String(host[1])+" · secondo giro"
			for person: Dictionary in profiles:
				person.zone=display_name
		selected.append({"key":i,"map":entry[0],"name":display_name,"route":route,"width":width,
			"crossing":crossing,"people":profiles})
	return selected

static func people_at(zone: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for number in PEOPLE_PER_ZONE:
		# Keep the original residents and their identifiers when expanding the roster.
		var new_resident := number>=8
		var id := zone*8+number%8+(ZONES.size()*8 if new_resident else 0)
		var entry: Array = ZONES[zone]
		var role: int = entry[5][number%4]
		var job: Array = JOBS[role]
		result.append({
			"id":id,"slot":number,"ward":zone,"name":FIRST[(zone+number*7)%FIRST.size()]+" "+LAST[number],
			"zone":entry[1],"job":role,"role":job[0],"habit":job[3+(number%8)/4],"gesture":job[2],
			"speed":float(job[5])+((id*11)%7-3)*.035,"temper":(number*3+zone)%5,
			"frame":(number+zone*4+zone/6)%9,"height":1.40+((id*23+zone)%17)*.032,
			"face":(number*7+zone*3+zone/5)%10,"hair":(number*5+zone*3+zone/3+number/4+(5+zone%5 if new_resident else 0))%14,
			"wardrobe":ALTERNATE_WARDROBE[role] if new_resident else job[1],"cut":(zone+number+zone/3)%4,"prop":(role+number*2+zone)%11,
			"fabric":Color(COLORS[(id*13+zone)%COLORS.size()]),
			"hair_color":Color(HAIR[(id*7+zone)%HAIR.size()]),
			"stride":.37+((id*9)%10)*.018,"lag":.14+((id*29)%13)*.045,
		})
		var person: Dictionary = result[-1]
		var temper: int = person.temper
		person["personality"] = "%s: %s %s" % [PERSONA[temper],IMPULSE[temper],RHYTHM[(id/5+zone)%4]]
		var rhythm := float(posmod(id*137,401))/400.0
		person["routine_pause"] = 2.8+rhythm*4.4
		person["lag"] = float(person.lag)+rhythm*.032
		var palette: Array = WARD_PALETTE[WARD_FAMILY[zone]]
		var regional := Color(palette[(role*3+id*17+number/4)%palette.size()])
		var variation: Color = person.fabric
		person["fabric"] = regional.lerp(variation,.33 if job[1] in [0,5,6,7] else .49)
		DistrictCast.apply(person)
	return result

