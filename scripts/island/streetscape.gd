extends "res://scripts/island/infill.gd"
## Street furniture follows the actual road curves. The city keeps the same lot line on every façade.

# The variants differ in their silhouette, window rhythm and ground floor.
enum Architecture { STONE_STEPS, BRICK_LOFT, ROUNDED, STRONG_CORNICES, COPPER_FRAME, GARDEN_TERRACES }
const CITY_PROFILES := {
	Vector2i(-122,-79): Architecture.ROUNDED,
	Vector2i(-121,-52): Architecture.BRICK_LOFT,
	Vector2i(-124,-25): Architecture.GARDEN_TERRACES,
	Vector2i(-77,-85): Architecture.STRONG_CORNICES,
	Vector2i(-55,-77): Architecture.STONE_STEPS,
	Vector2i(-77,-25): Architecture.BRICK_LOFT,
	Vector2i(-43,-44): Architecture.ROUNDED,
	Vector2i(-124,-101): Architecture.STRONG_CORNICES,
	Vector2i(-66,-99): Architecture.BRICK_LOFT,
	Vector2i(-47,-99): Architecture.COPPER_FRAME,
	Vector2i(-33,-81): Architecture.GARDEN_TERRACES,
	Vector2i(-29,-65): Architecture.COPPER_FRAME,
	Vector2i(-130,-58): Architecture.STRONG_CORNICES,
	Vector2i(-137,-85): Architecture.STONE_STEPS,
	Vector2i(-128,-8): Architecture.COPPER_FRAME,
	Vector2i(-69,-11): Architecture.BRICK_LOFT,
	Vector2i(-51,-24): Architecture.GARDEN_TERRACES,
	Vector2i(-30,-33): Architecture.STRONG_CORNICES,
}
const FRAMES := [Color("#c9b8a0"),Color("#a56855"),Color("#aeb9af"),Color("#b9b09c"),Color("#638980"),Color("#8b8679")]
const PANES := [Color("#56767d"),Color("#506373"),Color("#42666e"),Color("#57616b"),Color("#345a63"),Color("#53716f")]
const APRONS := [Color("#b1a294"),Color("#a9a092"),Color("#909087"),Color("#a7a48e"),Color("#9c9b87")]

var loft_material: ShaderMaterial

func tower(p: Vector3,w: float,d: float,h: float,mode: int) -> void:
	var lot := Vector2i(roundi(p.x),roundi(p.z))
	if not detailed or not CITY_PROFILES.has(lot):
		super.tower(p,w,d,h,mode)
		return
	make_city_building(p,w,d,h,CITY_PROFILES[lot])

func make_city_building(p: Vector3,w: float,d: float,h: float,style: Architecture) -> void:
	var stone: Color = FRAMES[style]
	var glass: Color = PANES[style]
	var podium := minf(4.5,h*.29)
	var upper := h-podium
	# The plinth retains the old collision footprint and the roof is purely scenery.
	box(p+Vector3.UP*podium*.5,Vector3(w,podium,d),stone,true)
	city_entrances(p,w,d,podium,style)
	var base := p+Vector3.UP*podium
	match style:
		Architecture.ROUNDED:
			rounded_office(base,w,d,upper,stone,glass)
		Architecture.STONE_STEPS:
			city_volume(base,w*.88,d*.89,upper*.74,stone,glass,style)
			city_volume(base+Vector3(-w*.078,upper*.74,0),w*.61,d*.67,upper*.26,stone.lightened(.11),glass,style)
			box(base+Vector3(-w*.078,upper+.54,0),Vector3(w*.42,.96,d*.42),stone.lightened(.13))
			column(base+Vector3(-w*.078,upper+2.35,0),.095,.053,2.77,METAL,8)
		Architecture.BRICK_LOFT:
			city_volume(base,w*.98,d*.98,upper,stone,glass,style)
			for edge in [-.27,.28]:
				box(base+Vector3(w*edge,upper+.49,-d*.13),Vector3(1.42,.90,1.66),stone.darkened(.17))
		Architecture.STRONG_CORNICES:
			city_volume(base,w*.95,d*.93,upper,stone,glass,style)
			box(base+Vector3(0,upper+.23,0),Vector3(w,.46,d),stone.lightened(.17))
			box(base+Vector3(0,upper+.58,-d*.17),Vector3(w*.53,.65,d*.39),Color("#786763"))
		Architecture.COPPER_FRAME:
			city_volume(base+Vector3(-w*.04,0,0),w*.81,d*.82,upper,stone,glass,style)
			box(base+Vector3(-w*.04,upper+.48,0),Vector3(w*.75,.90,d*.80),stone.darkened(.13))
			box(base+Vector3(-w*.30,upper+.93,d*.12),Vector3(w*.17,1.62,d*.54),stone.darkened(.21))
		Architecture.GARDEN_TERRACES:
			city_volume(base,w*.94,d*.93,upper*.49,stone,glass,style)
			var step := base+Vector3(w*.11,upper*.49,-d*.10)
			city_volume(step,w*.68,d*.66,upper*.32,stone.lightened(.07),glass,style)
			city_volume(step+Vector3(w*.07,upper*.32,-d*.06),w*.47,d*.43,upper*.19,stone.lightened(.13),glass,style)
			for terrace in [base+Vector3(0,upper*.49,d*.40),step+Vector3(0,upper*.32,d*.28)]:
				box(terrace+Vector3.UP*.13,Vector3(w*.62,.26,.68),IVORY)
				for side in [-.22,0.0,.22]:
					box(terrace+Vector3(w*side,.36,0),Vector3(w*.17,.32,.54),HEDGE)

func city_entrances(p: Vector3,w: float,d: float,h: float,style: Architecture) -> void:
	var frame: Color = FRAMES[style].lightened(.15)
	var lintel: Color = FRAMES[style].darkened(.13)
	for side in 4:
		var yaw := side*PI*.5
		var basis := Basis(Vector3.UP,yaw)
		var span := w if side%2==0 else d
		var z := (d if side%2==0 else w)*.5
		var bays := maxi(2,floori(span/3.6))
		var pitch := span/bays
		for i in bays:
			var x := (i-(bays-1)*.5)*pitch
			box(p+basis*Vector3(x,h*.48,z+.085),Vector3(pitch-.54,h-.67,.18),frame,false,yaw)
			var glass: Color = PANES[style].darkened(.13)
			box(p+basis*Vector3(x,(h+.15)*.47,z+.187),Vector3(pitch-.89,h-1.10,.075),glass,false,yaw)
			box(p+basis*Vector3(x, h-.54,z+.27), Vector3(pitch-.85,.16,.18), lintel,false,yaw)
			if i==bays/2 or style==Architecture.ROUNDED:
				box(p+basis*Vector3(x,1.12,z+.243),Vector3(.073,2.15,.10),frame,false,yaw)
				box(p+basis*Vector3(x,1.09,z+.299),Vector3(.44,.07,.092),Color("#b29a6e"),false,yaw)
			if style==Architecture.STONE_STEPS or style==Architecture.STRONG_CORNICES:
				box(p+basis*Vector3(x-pitch*.5+.17,h*.49,z+.299),Vector3(.27,h-.25,.43),frame,false,yaw)
		box(p+basis*Vector3(0,h-.19,z+.16),Vector3(span-.24,.26,.29),frame,false,yaw)
		if style==Architecture.BRICK_LOFT or style==Architecture.GARDEN_TERRACES:
			box(p+basis*Vector3(0,h-.55,z+.44),Vector3(span*.55,.21,.94),lintel,false,yaw)

func city_volume(p: Vector3,w: float,d: float,h: float,stone: Color,glass: Color,style: Architecture) -> void:
	box(p+Vector3.UP*h*.5,Vector3(w,h,d),stone)
	box(p+Vector3.UP*(h+.10),Vector3(w+.24,.22,d+.24),stone.lightened(.14))
	var floors := maxi(1,roundi(h/2.95))
	var rise := h/floors
	for side in 4:
		var yaw := side*PI*.5
		var face := Basis(Vector3.UP,yaw)
		var span := w if side%2==0 else d
		var z := (d if side%2==0 else w)*.5+.034
		var columns := maxi(2,roundi(span/(2.66 if style==Architecture.BRICK_LOFT else 2.08)))
		var pitch := span*.90/columns
		if style==Architecture.BRICK_LOFT:
			if loft_material==null:
				loft_material = ShaderMaterial.new()
				loft_material.shader = preload("res://assets/island_facade.gdshader")
				loft_material.set_shader_parameter("base_color",stone)
				loft_material.set_shader_parameter("brick",true)
			facade_panel(p+face*Vector3(0,h*.5,z-.015),Vector2(span-.10,h-.045),yaw,loft_material)
		match style:
			Architecture.STONE_STEPS, Architecture.COPPER_FRAME:
				# Vertical bays make the ribbed towers read as single pieces at a distance.
				for i in columns:
					var x := (i-(columns-1)*.5)*pitch
					box(p+face*Vector3(x,h*.49,z),Vector3(pitch*.72,h-.44,.071),glass,false,yaw)
					box(p+face*Vector3(x-pitch*.47,h*.50,z+.064),Vector3(.15 if style==Architecture.COPPER_FRAME else .26,h,.22),stone.lightened(.12),false,yaw)
				for storey in range(1,floors):
					box(p+face*Vector3(0,storey*rise,z+.047),Vector3(span*.90,.136,.105),stone.darkened(.15),false,yaw)
			Architecture.STRONG_CORNICES, Architecture.GARDEN_TERRACES:
				# Broad bands and projecting slab edges give these volumes a horizontal silhouette.
				for storey in floors:
					var y := (storey+.53)*rise
					box(p+face*Vector3(0,y,z),Vector3(span*.91,rise*.52,.082),glass,false,yaw)
					box(p+face*Vector3(0,y-rise*.29,z+.16),Vector3(span+.21,.16,.47),stone.lightened(.21),false,yaw)
					for col in range(1,columns,2):
						box(p+face*Vector3((col-columns*.5)*pitch,y,z+.064),Vector3(.079,rise*.53,.095),stone,false,yaw)
			Architecture.BRICK_LOFT:
				for storey in floors:
					var y := (storey+.53)*rise
					for i in columns:
						var x := (i-(columns-1)*.5)*pitch
						box(p+face*Vector3(x,y,z),Vector3(pitch*.71,rise*.64,.09),stone.lightened(.31),false,yaw)
						box(p+face*Vector3(x,y,z+.076),Vector3(pitch*.60,rise*.52,.074),glass,false,yaw)
						box(p+face*Vector3(x,y-rise*.32,z+.102),Vector3(pitch*.77,.12,.19),stone.lightened(.31),false,yaw)
						if not lean_rendering:
							box(p+face*Vector3(x,y,z+.121),Vector3(.064,rise*.52,.063),stone.lightened(.22),false,yaw)

func rounded_office(p: Vector3,w: float,d: float,h: float,stone: Color,glass: Color) -> void:
	var radius := minf(w,d)*.455
	var center := p+Vector3(w*.045,0,0)
	column(center+Vector3.UP*h*.50,radius,radius,h,glass,20)
	for floor in maxi(2,roundi(h/2.7)):
		var y := h*float(floor)/maxi(2,roundi(h/2.7))
		column(center+Vector3.UP*y,radius+.13,radius+.13,.16,stone,20)
	for i in 12:
		var angle := TAU*float(i)/12
		var edge := Vector3(cos(angle),0,sin(angle))*radius*.993
		column(center+edge+Vector3.UP*h*.50,.06,.06,h,stone.darkened(.15),8)
	column(center+Vector3.UP*(h+.09),radius+.21,radius+.21,.35,stone,20)
	column(center+Vector3.UP*(h+.67),radius*.64,radius*.64,.97,stone.darkened(.08),20)

# Each small group serves the surrounding blocks. Sparse stretches get pullouts and signs,
# while dense streets get short, walkable sequences of doors, street furniture and lighting.
enum Verge { CITY, WORKS, COAST, WOODS, VILLAGE }
const ROADSIDE_GROUPS := [
	[[&"shelter",&"bicycle_rack"],[&"kiosk",&"parklet"],[&"parklet",&"utility_props"]],
	[[&"utility_props",&"guard_rail"],[&"shelter",&"utility_props"],[&"guard_rail",&"utility_props"]],
	[[&"parklet",&"guard_rail"],[&"trail_board",&"guard_rail"],[&"shelter",&"bicycle_rack"]],
	[[&"trail_board",&"guard_rail"],[&"guard_rail",&"trail_board"],[&"trail_board",&"parklet"]],
	[[&"pickup_point",&"parklet"],[&"shelter",&"pickup_point"],[&"trail_board",&"pickup_point"]],
]
const PROPS_SIZE := {
	&"shelter": Vector3(2.90,2.50,1.43), &"kiosk": Vector3(2.50,2.23,1.95),
	&"parklet": Vector3(3.00,1.00,.84), &"utility_props": Vector3(1.86,1.26,.78),
	&"bicycle_rack": Vector3(2.74,.94,.62), &"trail_board": Vector3(2.05,1.99,.43),
	&"guard_rail": Vector3(3.15,.70,.38), &"pickup_point": Vector3(1.46,1.00,.58),
}
const VERGE_SIGNS := ["FERMATA", "ACCESSO SERVIZI", "LIDO", "SENTIERO", "PICCOLA CITTÀ"]

var dressed_routes: Array[int] = []
var roadside_placements := 0

func roadsides() -> void:
	join_roadside_paving()
	for index in road_segments.size():
		dressed_routes.append(dress_route(road_segments[index],index))
	super.roadsides()

func join_roadside_paving() -> void:
	var pavement := SurfaceTool.new()
	pavement.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in road_segments.size():
		var route := road_segments[index]
		var half_width := 5.3 if index==0 else 4.0
		for shoulder in [-1,1]:
			for i in range(1,route.size()):
				var a := route[i-1]
				var b := route[i]
				var zone := verge_type(a.lerp(b,.5))
				if zone not in [Verge.CITY,Verge.WORKS]:
					continue
				var direction_a: Vector2 = route[maxi(0,i-2)].direction_to(b).orthogonal()*shoulder
				var direction_b: Vector2 = a.direction_to(route[mini(route.size()-1,i+1)]).orthogonal()*shoulder
				var inner := half_width+.27
				var outer := half_width+(2.18 if zone==Verge.CITY else 1.35)
				var edge_a := a+direction_a*inner
				var edge_b := b+direction_b*inner
				var outer_a := a+direction_a*outer
				var outer_b := b+direction_b*outer
				if coastal_distance(edge_a)<5.2 or not away_from_road(edge_a,half_width+.10) or not away_from_road(edge_b,half_width+.10):
					continue
				var tint := Color("#baaea1") if zone==Verge.CITY else Color("#8e8980")
				for p in [edge_a,outer_a,edge_b,edge_b,outer_a,outer_b]:
					pavement.set_normal(Vector3.UP)
					pavement.set_color(tint.srgb_to_linear())
					pavement.add_vertex(point(p,.043))
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.roughness = .96
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface(pavement.commit(),finish).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func dress_route(route: PackedVector2Array, index: int) -> int:
	var interval := 21.0 if index==0 else 17.5
	var distance := 0.0
	var next_group := 10.0+fmod(index*4.3,interval*.68)
	var placed := 0
	var marker_index := 0
	for i in range(1,route.size()):
		var a := route[i-1]
		var b := route[i]
		var length := a.distance_to(b)
		if length<.001:
			continue
		var tangent := (b-a)/length
		while distance+length>next_group:
			var anchor := a+tangent*(next_group-distance)
			var area := verge_type(anchor)
			var sign_value := -1.0 if (marker_index+index)%2==0 else 1.0
			var did_place := false
			for shoulder in [sign_value,-sign_value]:
				var outward: Vector2 = tangent.orthogonal()*shoulder
				if dress_shoulder(anchor,tangent,outward,area,marker_index,index==0):
					placed += 1
					did_place = true
					break
			if did_place and area in [Verge.CITY,Verge.WORKS]:
				var cover := anchor+tangent*1.65+tangent.orthogonal()*2.68*sign_value
				column(point(cover,.045),.28,.28,.018,Color("#68696b"),12)
				column(point(cover,.056),.20,.20,.009,Color("#5b5c5e"),12)
			# Try a closer sample after a junction, a rock cut or an occupied setback.
			next_group += interval if did_place else interval*.56
			marker_index += 1
		distance += length
	return placed

func verge_type(p: Vector2) -> Verge:
	if p.y< -113.5 or (p.x>129 and p.y>73) or (p.y>119 and p.x< -82):
		return Verge.COAST
	if p.x< -149 and p.y< -43 or p.x>=26 and p.x<89 and p.y< -30:
		return Verge.WORKS
	if p.x<30 and p.y<24:
		return Verge.CITY
	if p.x>76 and p.y<61:
		return Verge.WOODS
	if p.y>74 and p.x>23:
		return Verge.VILLAGE
	return Verge.WORKS if p.x< -55 or p.y<80 else Verge.VILLAGE

func dress_shoulder(anchor: Vector2,tangent: Vector2,outward: Vector2,zone: Verge,stamp: int,perimeter: bool) -> bool:
	var yaw := atan2(-outward.x,-outward.y)
	var pair: Array = ROADSIDE_GROUPS[zone][stamp%3]
	var offset := 8.15 if perimeter else 7.1
	var p := anchor+outward*offset
	if not place_road_prop(pair[0],p,yaw):
		p += outward*2.15
		if not place_road_prop(pair[0],p,yaw):
			return false
	var companion := p+tangent*3.1+outward*.22
	place_road_prop(pair[1],companion,yaw)
	if pair[0] in [&"shelter",&"kiosk",&"parklet"]:
		box(point(p,-.054),Vector3(3.65,.18,2.25),APRONS[zone],false,yaw)
		verge_walk(p-outward*1.12,p-outward*(1.72 if perimeter else 2.45),1.53)
	if zone in [Verge.CITY,Verge.WORKS] or pair[0]==&"shelter":
		var pole := p-tangent*2.35
		if clear_space(pole,Vector2(.42,.42),5.65):
			lamp(point(pole),yaw-PI*.5)
	if pair[0]==&"shelter" or pair[0]==&"trail_board":
		var heading := Basis(Vector3.UP,yaw)
		var offset_3d := Vector3(-.25,2.28,.70) if pair[0]==&"shelter" else Vector3(.01,1.65,.18)
		lettering(VERGE_SIGNS[zone],point(p)+heading*offset_3d,.142,IVORY,yaw)
	return true

func place_road_prop(key: StringName,p: Vector2,yaw: float) -> bool:
	var size: Vector3 = PROPS_SIZE[key]
	var c := absf(cos(yaw))
	var s := absf(sin(yaw))
	var extent := Vector2(size.x*c+size.z*s,size.x*s+size.z*c)
	if coastal_distance(p)<4.0 or not clear_space(p,extent,5.75):
		return false
	var level := ground(p)
	for offset in [Vector2(extent.x*.44,0),Vector2(-extent.x*.44,0),Vector2(0,extent.y*.44),Vector2(0,-extent.y*.44)]:
		if absf(ground(p+offset)-level)>.33:
			return false
	var is_low := size.y<1.17
	if not models.place(key,point(p),size,yaw,Color.WHITE,not lean_rendering or not is_low):
		return false
	if key in [&"shelter",&"guard_rail",&"trail_board"]:
		# Only the rails and posts take collision. Entering the shelter remains possible.
		var face := Basis(Vector3.UP,yaw)
		var post_height := 1.9 if key!=&"guard_rail" else .67
		for side in [-1,1]:
			box_collision(point(p)+face*Vector3(size.x*.42*side,post_height*.5,-size.z*.20),Vector3(.19,post_height,.19),face)
	else:
		box_collision(point(p,size.y*.34),Vector3(size.x*.89,size.y*.68,size.z*.85),Basis(Vector3.UP,yaw))
	occupy(p,extent)
	roadside_placements += 1
	return true

func house(p: Vector3,w: float,d: float,h: float,color: Color,yaw: float) -> void:
	super.house(p,w,d,h,color,yaw)
	if not detailed:
		return
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	var frame := Color("#c5b9a2")
	var glazing := Color("#65747b")
	var i := posmod(roundi(p.x*.8-p.z*.7),4)
	for side in [-1,1]:
		var angle: float = yaw+side*PI*.5
		for z in [-d*.26,d*.23]:
			var x: float = side*(w*.5+.05)
			box(t*Vector3(x,1.42,z),Vector3(1.13,1.25,.14),frame,false,angle)
			box(t*Vector3(x+side*.083,1.43,z),Vector3(.92,.97,.061),glazing,false,angle)
			box(t*Vector3(x+side*.13,1.43,z),Vector3(.077,.99,.043),frame,false,angle)
			box(t*Vector3(x+side*.15,.78,z),Vector3(1.24,.14,.24),frame,false,angle)
			if h>4.65:
				box(t*Vector3(x,h-1.11,z),Vector3(1.05,1.14,.11),frame,false,angle)
				box(t*Vector3(x+side*.082,h-1.11,z),Vector3(.87,.91,.065),glazing,false,angle)
		if i in [0,2]:
			var x: float = side*(w*.5+.12)
			beam(t*Vector3(x,.26,-d*.43),t*Vector3(x,h-.16,-d*.43),.075,METAL)
			box(t*Vector3(x+side*.012,.63,d*.41),Vector3(.27,.44,.17),Color("#898979"),false,angle)
	var chimney_x := w*.24 if i%2==0 else -w*.26
	var chimney_z := d*.23 if i<2 else -d*.25
	box(t*Vector3(chimney_x,h+1.15,chimney_z),Vector3(.60,1.35,.67),color.darkened(.17),false,yaw)
	box(t*Vector3(chimney_x,h+1.84,chimney_z),Vector3(.70,.17,.76),METAL,false,yaw)

func dock_warehouse(p: Vector3,w: float,depth: float,color: Color,title: String,yaw := 0.0) -> void:
	super.dock_warehouse(p,w,depth,color,title,yaw)
	if not detailed:
		return
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	for side in [-1,1]:
		var angle: float = yaw+side*PI*.5
		var x: float = side*(w*.5+.035)
		for z in [-depth*.31,depth*.29]:
			box(t*Vector3(x,4.59,z),Vector3(2.19,1.01,.115),IVORY,false,angle)
			box(t*Vector3(x+side*.077,4.59,z),Vector3(1.95,.77,.081),Color("#536972"),false,angle)
			for rib in [-.48,.48]:
				box(t*Vector3(x+side*.127,4.59,z+rib),Vector3(.073,.79,.06),METAL,false,angle)
		var drain := t*Vector3(x+side*.10,.21,-depth*.41)
		beam(drain,drain+Vector3.UP*5.96,.07,METAL)
		box(t*Vector3(x+side*.11,1.13,depth*.29),Vector3(1.07,2.18,.18),METAL.lightened(.15),false,angle)
		box(t*Vector3(x+side*.225,1.18,depth*.29-.32),Vector3(.09,.077,.10),YELLOW,false,angle)
		box(t*Vector3(x+side*.14,2.34,depth*.29),Vector3(.57,.154,.29),IVORY,false,angle)
