extends RefCounted

# Gas and braking are m/s². Grip is lateral damping per second. Turn is
# maximum front-wheel angle in degrees. Travel is suspension movement in metres.
# Pairs of grip values describe asphalt, then dirt.
const ENTRIES := [
	["work_pickup","Pickup da lavoro","Pine Creek · distributore",Vector3(17.50,0,-12.49),PI/2,
		[6.1,7.1,4.7,3.8,33,.19,21.5,.44,.49]],
	["short_4x4","Fuoristrada corto","Pine Creek · sentiero del lago",Vector3(27.5,0,-2.55),PI/2,
		[5.0,7.3,4.7,7.9,42,.27,20.0,.19,.66]],
	["station_wagon","Station wagon","Pine Creek · cabine a sud",Vector3(-9.22,0,-15.58),-.15,
		[3.7,7.8,7.9,4.9,30,.13,20.0,.10,.46]],
	["family_suv","SUV familiare","Pine Creek · vialetto delle cabine",Vector3(-9.0,0,7.18),PI/2,
		[4.2,7.2,6.1,5.1,33,.21,20.5,.16,.41]],
	["work_van","Furgone da lavoro","Pine Creek · retro del distributore",Vector3(23.05,0,-12.0),0,
		[3.4,5.1,5.6,3.9,25,.15,18.3,.13,.35]],
	["nineties_hatch","Utilitaria anni ’90","Pine Creek · vialetto basso",Vector3(-11.45,0,-7.75),0,
		[3.8,8.0,6.9,4.9,43,.13,16.9,.10,.70]],
	["city_compact","Compatta cittadina","Hood · minimarket",Vector3(3.43,0,19.82),-PI/2,
		[5.6,11.1,9.0,5.1,44,.12,18.8,.07,.87]],
	["used_sedan","Berlina usata","Hood · via residenziale",Vector3(-3.48,0,48.66),PI/2,
		[4.8,7.5,6.7,4.4,32,.14,21.0,.20,.49]],
	["lowrider","Lowrider","Hood · campetto",Vector3(-3.57,0,26.8),PI/2,
		[4.1,6.5,5.6,2.1,31,.087,19.8,.25,.40]],
	["muscle","Muscle car","Hood · vicolo dell’officina",Vector3(21.86,0,95.82),-PI/2,
		[8.3,7.9,5.8,2.75,35,.135,25.9,.87,.61]],
	["sport_coupe","Coupé sportiva","Hood · strada principale",Vector3(3.52,0,52.15),-PI/2,
		[7.1,10.5,12.8,3.8,36,.091,26.7,.12,.87]],
	["taxi","Taxi","Hood · negozi",Vector3(3.52,0,28.5),-PI/2,
		[4.6,7.1,7.0,4.2,34,.16,21.8,.13,.42]],
	["delivery_van","Furgoncino delle consegne","Hood · retro del minimarket",Vector3(21.67,0,19.95),-PI/2,
		[6.3,6.7,4.9,3.8,37,.19,18.9,.25,.59]],
	["minivan","Monovolume","Hood · parcheggio residenziale",Vector3(-3.45,0,94.82),PI/2,
		[3.9,7.3,6.8,4.75,37,.21,19.8,.10,.65]],
	["scrambler","Moto scrambler","Raccordo · ponte del Pino",Vector3(-35.25,0,-74.00),-PI/2,
		[7.2,10.6,10.8,7.3,43,.16,23.2,.08,.91]],
]

static func world_position(index: int, district: Node3D) -> Vector3:
	var placement: Vector3 = ENTRIES[index][3]
	if index>=6 and index<14:
		return district.to_global(Vector3(placement.x,placement.y,-placement.z))
	return placement
