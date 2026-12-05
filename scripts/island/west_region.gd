extends "res://scripts/island/street_finish.gd"
## The western districts use the retained regional roads and selected new local streets.

const WHARF := [Vector2(-1651.8,-900.8),Vector2(-1639.4,-900.18),Vector2(-1633.5,-900.35),
	Vector2(-1626.0,-900.15),Vector2(-1618.0,-893.9),Vector2(-1610,-880)]
const MARKET_STREET := [Vector2(-1344,-242),Vector2(-1280,-268),Vector2(-1223,-294),
	Vector2(-1198,-289),Vector2(-1176,-278),Vector2(-1150,-281),Vector2(-1130,-295),
	Vector2(-1053,-280),Vector2(-940,-285)]
const MARKET_LANE := [Vector2(-1223,-294),Vector2(-1230,-269),Vector2(-1224,-246),
	Vector2(-1199,-232),Vector2(-1176,-215)]
const HILL_LINK := [Vector2(-1450,220),Vector2(-1423,259),Vector2(-1409,310),
	Vector2(-1415,350),Vector2(-1395,392),Vector2(-1340,420)]
const PORT_LANE := [Vector2(-1626,-900.15),Vector2(-1611,-916),Vector2(-1597,-929),Vector2(-1581,-927)]
const PAVING := Color("#a49b88")
const WHARF_PAVING := Color("#aba49a")
const HILL_PAVING := Color("#9c8067")

var west_car_route := PackedVector2Array()
var west_walk_route := PackedVector2Array()
var west_alternatives: Dictionary = {}

func raw_height(point: Vector2) -> float:
	var base := super.raw_height(point)
	# A raised residential crown and a lower shoulder form the actual
	# terrain under houses and streets, confined to the western hills.
	if not Rect2(-1585,248,528,580).has_point(point):
		return base
	var crown := ((point-Vector2(-1344,542))/Vector2(224,286)).length()
	var shoulder_grade := ((point-Vector2(-1434,441))/Vector2(128,165)).length()
	return base + 26.0*(1.0-smoothstep(.12,1.0,crown)) + 6.0*(1.0-smoothstep(.1,1.0,shoulder_grade))

func layout_district_streets() -> void:
	super.layout_district_streets()
	add_regional_road(smooth_route(MARKET_LANE,false),8.2)
	add_regional_road(smooth_route(HILL_LINK,false),8.7)
	add_regional_road(smooth_route(PORT_LANE,false),8.4)
	west_alternatives = {&"market_lane":smooth_route(MARKET_LANE,false),
		&"hill_link":smooth_route(HILL_LINK,false),&"port_lane":smooth_route(PORT_LANE,false)}
	build_west_routes()

func register_city_street(points: Array,width: float,district: int) -> void:
	if district==District.MARKET and points[0]==MARKET_STREET[0] and points[-1]==MARKET_STREET[-1]:
		super.register_city_street(MARKET_STREET,width,district)
	else:
		super.register_city_street(points,width,district)

func build_west_routes() -> void:
	var main_port := coast_slice(road_segments[0],Vector2(-1610,-880),Vector2(-1240,-645))
	var main_west := coast_slice(road_segments[1],Vector2(-1240,-645),Vector2(-1305,-385))
	var civic := coast_slice(smooth_route(WEST_STREETS[2][2],false),Vector2(-1286,-363),Vector2(-1150,-375))
	# Drivers coming from the port can peel off before the sharp angle of
	# the older junction, joining the civic avenue in its direction of travel.
	var station_feed := smooth_route([main_west[-1],main_west[-1]+Vector2(-1,11),
		Vector2(-1304,-365),Vector2(-1295,-361.7),civic[0]],false)
	add_regional_road(station_feed,8.0)
	west_alternatives[&"station_feed"] = station_feed
	var offices := coast_slice(smooth_route(WEST_STREETS[8][2],false),Vector2(-1150,-375),Vector2(-1130,-295))
	var market := coast_slice(smooth_route(MARKET_STREET,false),Vector2(-1130,-295),Vector2(-1223,-294))
	var rail := coast_slice(smooth_route(WEST_STREETS[15][2],false),Vector2(-1176,-215),Vector2(-1160,65))
	var belt := coast_slice(road_segments[2],Vector2(-1160,65),Vector2(-1390,-20))
	var hillside_main := coast_slice(road_segments[1],Vector2(-1390,-20),Vector2(-1450,220))
	var last := coast_slice(smooth_route(HILL_STREETS[1][2],false),Vector2(-1340,420),Vector2(-1292,471))
	for section: PackedVector2Array in [smooth_route(WHARF,false),main_port,main_west,station_feed,civic,offices,market,
			west_alternatives.market_lane,rail,belt,hillside_main,west_alternatives.hill_link,last]:
		append_section(west_car_route,section)

	# Keep the old western spine available as a second way between the
	# districts, for drivers who do not need to enter the Market blocks.
	var bypass := PackedVector2Array()
	var outer_avenue := coast_slice(road_segments[1],Vector2(-1240,-645),Vector2(-1340,420))
	append_section(bypass,outer_avenue)
	append_section(bypass,last)
	west_alternatives[&"bypass"] = bypass

	# Walk from the dock apron to the outer side of the regional avenue and
	# carry the through-walk through the western shopping junction.
	var port_walk := smooth_route([Vector2(-1654,-901.7),Vector2(-1646,-901.6),Vector2(-1640,-902.15),
		Vector2(-1633,-902.25),Vector2(-1626,-902.25),Vector2(-1619,-898),Vector2(-1610,-885),Vector2(-1608,-867),Vector2(-1597,-861)],false)
	var through := coast_slice(road_segments[1],Vector2(-1240,-645),Vector2(-1450,220))
	var hill_walk := smooth_route(HILL_LINK,false)
	var foot_alcove := shoulder(last,7.8)
	for section: PackedVector2Array in [port_walk,shoulder(main_port,9.3).slice(6),shoulder(through,9.3),
			shoulder(hill_walk,7.8),foot_alcove]:
		append_section(west_walk_route,section)
	var downtown_cut := smooth_route([Vector2(-1329,-319),Vector2(-1293,-296),Vector2(-1260,-287),
		Vector2(-1228,-301),Vector2(-1208,-305),Vector2(-1190,-302)],false)
	west_alternatives[&"downtown_walk"] = downtown_cut
	var hill_cut := smooth_route([Vector2(-1346,428),Vector2(-1339,448),Vector2(-1321,465),
		Vector2(-1302,471),Vector2(-1295,478),Vector2(-1288,483)],false)
	west_alternatives[&"hill_walk"] = hill_cut
	bind_walk(west_walk_route,3.8,PAVING)
	bind_walk(downtown_cut,3.0,PAVING)
	bind_walk(hill_cut,2.7,HILL_PAVING)

func append_section(line: PackedVector2Array,piece_of_line: PackedVector2Array) -> void:
	# Join adjacent streets at their shared endpoints or a short marked crossing.
	for point in piece_of_line:
		if line.is_empty() or line[-1].distance_squared_to(point)>.025:
			line.append(point)

func coast_slice(line: PackedVector2Array,start: Vector2,finish: Vector2) -> PackedVector2Array:
	var first := closest_index(line,start)
	var last := closest_index(line,finish)
	var points := line.slice(mini(first,last),maxi(first,last)+1)
	if last<first:
		points.reverse()
	return points

func closest_index(line: PackedVector2Array,point: Vector2) -> int:
	var distance := INF
	var index := 0
	for i in line.size():
		var error := line[i].distance_squared_to(point)
		if error<distance:
			distance = error
			index = i
	return index

func shoulder(line: PackedVector2Array,width: float) -> PackedVector2Array:
	var outside := PackedVector2Array()
	for i in line.size():
		var along := line[maxi(0,i-1)].direction_to(line[mini(i+1,line.size()-1)])
		outside.append(line[i]+Vector2(-along.y,along.x)*width)
	return outside

func bind_walk(line: PackedVector2Array,width: float,skin: Color) -> void:
	add_walk(line,width,skin)
	# Reserve the pavement at the scale of a building lot before the
	# street-facing fronts and back lots are generated.
	for i in range(0,line.size()-1,4):
		var last := mini(i+4,line.size()-1)
		var bounds := Rect2(line[i],Vector2.ZERO)
		for j in range(i+1,last+1):
			bounds = bounds.expand(line[j])
		reserved_lots.append(bounds.grow(width*.5+.58))

func docks() -> void:
	super.docks()
	# The original ramp meets the raised wharf. The new road feeds its
	# eastern landing rather than running into the warehouse side wall.
	add_regional_road(smooth_route(WHARF.slice(1),false),7.2)
	var transfer := Vector3(-1626.0,1.51,-900.15)
	var inland := at(Vector2(-1618.0,-893.9))+Vector3.UP*.13
	port_ramp_section(Vector3(-1641.8,1.457,-900.2),transfer)
	port_ramp_section(transfer,inland)
	flush()
