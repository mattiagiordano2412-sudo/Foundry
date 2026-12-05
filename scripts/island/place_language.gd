extends RefCounted
## Rules for what a street is, not a random decoration set. Shape, uses, edge
## and detail are tied to the same part of town. Keep regional roads connected.
enum Place { NORMAL, TERRACED_SHORE, MARINA_WORKS, OCEAN_AVENUE, MARINA_HOMES, HIGH_STREET, MARKET_LANES, RAIL_INDUSTRY, HILLS, LIDO, CANAL }
const PAVING := [
	Color("#aa9c8b"),Color("#bdac94"),Color("#938c7f"),Color("#ada298"),Color("#b2a894"),
	Color("#a7a5a0"),Color("#a79581"),Color("#9a9386"),Color("#a49880"),Color("#a59a87"),Color("#94988a"),
]
const EDGE := [
	Color("#b7ad9c"),Color("#9e7971"),Color("#726f65"),Color("#839797"),Color("#807967"),
	Color("#7d8991"),Color("#866952"),Color("#766e69"),Color("#857b66"),Color("#a48166"),Color("#72847e"),
]
const COLORS := [
	Color("#cabea9"),Color("#e2b9a2"),Color("#a39b85"),Color("#c1cbd0"),Color("#d3c4a6"),
	Color("#bdc1c3"),Color("#d0a489"),Color("#ada299"),Color("#c5b38f"),Color("#e0c3a9"),Color("#a3ae99"),
]
static func kind(ward: int,p: Vector2) -> int:
	match ward:
		0,1:
			return Place.HIGH_STREET
		2:
			return Place.MARKET_LANES
		3,9:
			return Place.RAIL_INDUSTRY
		4:
			return Place.HILLS
		5,6:
			if p.y>1037.0:
				return Place.TERRACED_SHORE
			if p.x>1290.0 and p.y>843.0:
				return Place.MARINA_WORKS
			if p.y<809.0:
				return Place.OCEAN_AVENUE
			return Place.MARINA_HOMES
		7:
			return Place.CANAL
		8:
			return Place.LIDO
	return Place.NORMAL
static func stories(place: int,old: int,signature: int) -> int:
	match place:
		Place.TERRACED_SHORE:
			return mini(old,2+signature%2)
		Place.MARINA_WORKS:
			return mini(old,2)
		Place.OCEAN_AVENUE:
			return clampi(old+(1 if signature%5>1 else 0),3,6)
		Place.MARINA_HOMES,Place.MARKET_LANES,Place.HILLS,Place.LIDO:
			return mini(old,3+signature%2)
		Place.CANAL:
			return mini(old,3+signature%2)
		Place.RAIL_INDUSTRY:
			return 2+signature%3
	return old
static func effective_shops(place: int,n: int,signature: int) -> int:
	if n<=0:
		return n
	match place:
		Place.TERRACED_SHORE,Place.HIGH_STREET:
			return maxi(2,n)
		Place.MARINA_WORKS,Place.RAIL_INDUSTRY:
			return 0 if signature%3!=0 else mini(n,1)
		Place.MARINA_HOMES,Place.HILLS:
			return mini(n,1) if signature%4==0 else 0
		Place.OCEAN_AVENUE:
			return n
	return n
