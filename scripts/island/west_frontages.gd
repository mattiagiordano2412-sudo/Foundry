extends "res://scripts/island/west_region.gd"

const MARKET_COURT := Vector2(-1190,-261)
const HILL_OVERLOOK := Vector2(-1285,495)
const QUAY_COURT := Vector2(-1603,-900)
const MARKET_BRICK := Color("#a77460")
const TERRACE_STONE := Color("#9c907a")
const SEAFRONT_COPING := Color("#d0c0a3")
const QUAY_MARINE := Color("#45636c")

func layout_district_streets() -> void:
	super.layout_district_streets()
	# Keep these lots out of automatic frontage and support-block allocation.
	reserved_lots.append(Rect2(-1215,-276,43,32))
	reserved_lots.append(Rect2(-1308,484,49,42))
	reserved_lots.append(Rect2(-1610,-912,23,19))

func complete_blocks() -> void:
	super.complete_blocks()
	market_court()
	hill_overlook()
	public_quay()
	flush()
	register_west_stops()

func market_court() -> void:
	var forecourt := PackedVector2Array([Vector2(-1218,-271),Vector2(-1209,-270),Vector2(-1207,-263),
		Vector2(-1176,-265),Vector2(-1174,-250),Vector2(-1208,-246),Vector2(-1217,-250)])
	ground_patch(forecourt,.158,Color("#a99b8c"))
	var east_row := [
		[Vector2(-1206,-267.5),Vector2(12,9),4,-.14,10],
		[Vector2(-1192,-267.0),Vector2(14,9.5),6,-.12,19],
		[Vector2(-1178,-267.0),Vector2(12,10),3,.14,27],
	]
	for parcel in east_row:
		var base := at(parcel[0])
		street_building(base,parcel[1],parcel[2],parcel[3],District.MARKET,parcel[4],2)
		var entry: Vector2 = parcel[0] + Vector2(0,parcel[1].y*.5+1.6)
		ground_patch(oriented_lot(entry,Vector2(parcel[1].x-.4,3.8),parcel[3]),.170,SEAFRONT_COPING)
		var building: Vector2 = parcel[1]
		var threshold := at(entry)
		flower_box(threshold+Vector3(building.x*.37,0,.32),Vector2(1.33,.72),parcel[3])
	var arcade := at(Vector2(-1193,-253))
	open_shelter(arcade,Vector2(20.8,4.35),-.10,MARKET_BRICK,"GALLERIA DEL MERCATO",3.17)
	for i in 4:
		var p := at(Vector2(-1202.5+i*5.7,-250.95))
		bench(p,PI)
		if i%2==0:
			flower_box(p+Vector3(1.68,0,.72),Vector2(1.36,1.15),0)
	broadleaf(at(Vector2(-1177,-250)),1.18)
	broadleaf(at(Vector2(-1207,-248.7)),1.10)
	lamp(at(Vector2(-1215,-251)),PI*.5)
	lamp(at(Vector2(-1184,-265.2)),0)
	market_paving_bands()
	record("Isolato commerciale della Galleria",&"edificio",at(MARKET_COURT))
	record("Galleria attraversabile e vetrine sul cortile",&"struttura",arcade)

func market_paving_bands() -> void:
	for i in 11:
		ground_patch(oriented_lot(Vector2(-1212.2+i*3.1,-258.8-i*.11),Vector2(.065,5.9),-.11),
			.173,Color("#857c71"))
	for i in 7:
		var p := Vector2(-1223.9-i*.76,-251.9-i*.46)
		ground_patch(oriented_lot(p,Vector2(.42,2),1.01),.175,WHITE)

func hill_overlook() -> void:
	var tiers := [
		[Vector2(-1301,493),Vector2(11.9,10.2),-.10,6],
		[Vector2(-1286,507),Vector2(13.2,11.9),.29,11],
		[Vector2(-1270,516),Vector2(11.1,10.4),.51,13],
	]
	for site in tiers:
		var center: Vector2 = site[0]
		var dims: Vector2 = site[1]
		var yaw: float = site[2]
		var building := at(center)
		var frame := Basis(Vector3.UP,yaw)
		# Each plinth takes its level from a different contour. The facade and
		# side retaining walls extend down to the local terrain surface.
		hill_terrace(building,dims,yaw)
		terrace_house(building,dims,yaw,site[3])
		var garden := building+frame*Vector3(0,0,-dims.y*.5-2.0)
		shrub(at(planar(garden+frame.x*2.7)),1.04)
		shrub(at(planar(garden-frame.x*2.6)),.77)

	var rim := PackedVector2Array([Vector2(-1292,492),Vector2(-1289,488),Vector2(-1281,489),
		Vector2(-1275,494),Vector2(-1278,500),Vector2(-1289,500)])
	ground_patch(rim,.169,Color("#bdac92"))
	var spine := PackedVector2Array([Vector2(-1288,483),Vector2(-1288,488),Vector2(-1285,493),
		Vector2(-1281,497),Vector2(-1277,501)])
	bind_walk(spine,2.1,Color("#b8aa96"))
	coping_rail(at(Vector2(-1281,489)),at(Vector2(-1275,494)),TERRACE_STONE)
	coping_rail(at(Vector2(-1275,494)),at(Vector2(-1278,500)),TERRACE_STONE)
	bench(at(Vector2(-1281,491.2)),.73)
	lettering("TERRAZZE  /  BELVEDERE",at(Vector2(-1284,490))+Vector3.UP*1.04,.24,WHITE,.72)
	for point in [Vector2(-1293,491),Vector2(-1279,487),Vector2(-1276,500),Vector2(-1291,502)]:
		var p := at(point)
		crag(p+Vector3.UP*.15,Vector3(1.1,.58,.88),TERRACE_STONE,.38)
		grass_patch(p+Vector3(.32,.08,.23),.7,1.40)
	record("Belvedere delle terrazze e passaggio residenziale",&"struttura",at(HILL_OVERLOOK))

func hill_terrace(base: Vector3,dims: Vector2,yaw: float) -> void:
	var frame := Basis(Vector3.UP,yaw)
	var width := dims.x+2.6
	var front := dims.y*.5+1.45
	var patio := base+frame*Vector3(0,-.045,dims.y*.5+.36)
	box(patio,Vector3(width,.25,2.44),SEAFRONT_COPING,true,yaw)
	for side in [-1,1]:
		var start := base+frame*Vector3(width*.5*side,0,-dims.y*.5)
		var finish := base+frame*Vector3(width*.5*side,0,front)
		var bottom := minf(ground(planar(start)),ground(planar(finish)))-.26
		var height := maxf(.38,base.y-bottom+.24)
		box((start+finish)*.5+Vector3.UP*(.16-height*.5),Vector3(.40,height,dims.y+1.48),
			TERRACE_STONE,false,yaw)
	var door := base+frame*Vector3(0,.1,front)
	var approach := at(planar(door+frame.z*2.30))+Vector3.UP*.13
	residential_walk(door,approach,SEAFRONT_COPING)

func public_quay() -> void:
	var apron := PackedVector2Array([Vector2(-1608,-899),Vector2(-1601,-911),Vector2(-1592,-911),
		Vector2(-1588,-899),Vector2(-1596,-892),Vector2(-1606,-892)])
	ground_patch(apron,.164,Color("#a99f8c"))
	var concourse := PackedVector2Array([Vector2(-1608,-867),Vector2(-1607,-882),Vector2(-1607,-890),
		Vector2(-1604,-896),Vector2(-1600,-900),Vector2(-1596,-903)])
	bind_walk(concourse,2.65,WHARF_PAVING)
	var canopy := at(Vector2(-1598,-904.5))
	open_shelter(canopy,Vector2(10.8,4.0),.12,QUAY_MARINE,"MOLO OVEST  /  ACCESSO PUBBLICO",3.02)
	bench(at(Vector2(-1599,-905.9)),.12)
	bench(at(Vector2(-1595.6,-905.8)),.12)
	lamp(at(Vector2(-1592.6,-903.1)),0)
	for i in 7:
		var point := Vector2(-1607.1+i*2.05,-907.1-i*.27)
		var p := at(point)
		if not is_road_lane(point,.67):
			bollard(p)
			ground_patch(oriented_lot(point+Vector2(0,-.26),Vector2(1.35,.17),-.12),.171,Color("#e4c078"))
	lettering("01  /  MERCI",at(Vector2(-1628,-901.9))+Vector3.UP*2.35,.39,WHITE,.71)
	lettering("PEDONI",at(Vector2(-1606,-890))+Vector3.UP*1.83,.32,WHITE,.29)
	record("Atrio pubblico e corsie operative del Molo Ovest",&"struttura",canopy)

func open_shelter(base: Vector3,dimensions: Vector2,yaw: float,paint: Color,title: String,height: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,yaw),base)
	var count := 4 if dimensions.x>15.0 else 3
	for i in count:
		var x := lerpf(-dimensions.x*.47,dimensions.x*.47,float(i)/(count-1))
		for z in [-dimensions.y*.45,dimensions.y*.45]:
			var foot := at(planar(t*Vector3(x,0,z)))
			box(foot+Vector3.UP*height*.46,Vector3(.19,height,.19),paint,true,yaw)
			box(foot+Vector3.UP*.16,Vector3(.34,.32,.34),SEAFRONT_COPING,false,yaw)
	box(t*Vector3(0,height,0),Vector3(dimensions.x,.28,dimensions.y),paint,false,yaw)
	box(t*Vector3(0,height-.15,dimensions.y*.5-.02),Vector3(dimensions.x,.38,.16),paint.darkened(.18),false,yaw)
	lettering(title,t*Vector3(0,height-.14,dimensions.y*.5+.08),.24,METRO_LIGHT,yaw)
	for i in count-1:
		var x := lerpf(-dimensions.x*.32,dimensions.x*.32,float(i)/maxi(1,count-2))
		box(t*Vector3(x,height-.2,0),Vector3(1.56,.075,.19),Color("#f0d7a0"),false,yaw)

func coping_rail(from: Vector3,to: Vector3,paint: Color) -> void:
	var start := from+Vector3.UP*.42
	var finish := to+Vector3.UP*.42
	beam(start,finish,.83,paint,.29)
	beam(start+Vector3.UP*.52,finish+Vector3.UP*.52,.085,QUAY_MARINE,.14)
	for i in 5:
		var post := from.lerp(to,float(i)*.25)
		box(post+Vector3.UP*.55,Vector3(.102,1.1,.102),QUAY_MARINE,true)

func register_west_stops() -> void:
	var stop_node := Node3D.new()
	stop_node.name = "West_District_Atelier"
	stop_node.set_meta(&"atelier_people",[
		west_stop("Galleria del Mercato",1,[Vector2(-1215,-256.7),Vector2(-1205,-257),Vector2(-1178,-257)],[4,5,6,2],6),
		west_stop("Belvedere delle Terrazze",6,[Vector2(-1288,485),Vector2(-1286,491),Vector2(-1280,498)],[17,13,10,3],4),
		west_stop("Atrio del Molo Ovest",10,[Vector2(-1606,-891),Vector2(-1601,-897),Vector2(-1594,-899)],[15,14,8,13],4),
	])
	add_child(stop_node)

func west_stop(title: String,ward: int,points: Array[Vector2],roles: Array[int],capacity: int) -> Dictionary:
	return {"name":title,"ward":ward,"route":PackedVector2Array(points),
		"width":1.15,"periods":[0,1,2],"roles":roles,"capacity":capacity}
