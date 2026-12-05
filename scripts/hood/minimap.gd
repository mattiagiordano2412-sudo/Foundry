extends Control

const HoodLayout := preload("res://assets/environment/hood/layout.gd")
const BASE := Color("#193237")
const LAND := Color("#263e3a")
const TREES := Color("#496548")
const WATER := Color("#225c64")
const URBAN := Color("#343c40")
const ROAD := Color("#dfcfba")
const PATH := Color("#ae9b7a")
const BUILDING := Color("#96958c")
const COURT := Color("#559581")
const EDGE := Color("#131c24")
const FONT_SIZE := 14
const MAP_SPAN := 195.0
const ATLAS_BOUNDS := Rect2(-193,-65,294,185)
const ATLAS_SCALE := 3.0
const LAYER_ORDER := ["land","urban","trees","green","water","paving","paths","roads","buildings","courts"]

const DESTINATIONS := [
	[Vector2(12,-18.5),"PINE FUEL",Color("#e2ba76")],
	[Vector2(63.3,18.55),"LAGO",Color("#91d6d3")],
	[Vector2(-28.45,-70),"PONTE DEL PINO",Color("#c1cb9f")],
	[Vector2(-77.35,-52.25),"CAMPETTO",Color("#9ad5b2")],
	[Vector2(-154.67,-46.83),"PIAZZETTA 17",Color("#dec586")],
]

var hero: Node3D
var hud: Control
var frame: Control
var layers: Dictionary = {}
var atlas: SubViewport
var atlas_art: Node2D
var last_position := Vector2(INF, INF)
var last_heading := INF
var redraw_time := 0.0

func install(player: Node3D, game_hud: Control, town_map: Node3D) -> void:
	hero = player
	hud = game_hud
	for kind in LAYER_ORDER:
		layers[kind] = []
	for area in [Rect2(-41,-46,82,92),Rect2(37.4,-10,42,42.4)]:
		layers.land.append({"outline":rectangle(area.get_center(),area.size)})
	for feature in town_map.map_features:
		layers[feature.kind].append(feature)
	var district: Node3D = town_map.district
	var geometry: Dictionary = HoodLayout.GEOMETRY
	for kind in geometry:
		for entry in geometry[kind]:
			if kind in ["roads","paths"]:
				var points := PackedVector2Array()
				for p in entry[1]:
					points.append(district_point(district,Vector2(p[0],p[1])))
				layers[kind].append({"points":points,"width":entry[0]})
			else:
				var outline := PackedVector2Array()
				for p in rectangle(Vector2(entry[0],entry[1]),Vector2(entry[2],entry[3])):
					outline.append(district_point(district,p))
				var target: String = "urban" if kind=="green" and entry[2]>45.0 else kind
				layers[target].append({"outline":outline})
	frame = Control.new()
	frame.name = "MinimapFrame"
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(frame)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(self)
	create_atlas()
	hud.resized.connect(layout_map)
	hud.safe_area_changed.connect(layout_map)
	layout_map()

func rectangle(center: Vector2, dimensions: Vector2) -> PackedVector2Array:
	var half := dimensions*.5
	return PackedVector2Array([center-half,center+Vector2(half.x,-half.y),center+half,center+Vector2(-half.x,half.y)])

func district_point(district: Node3D, local: Vector2) -> Vector2:
	var world := district.to_global(Vector3(local.x,0,-local.y))
	return Vector2(world.x,world.z)

func layout_map() -> void:
	if hud.at.is_empty():
		return
	var pause: Rect2 = hud.at[&"pause"]
	var edge := clampf(minf(hud.size.x*.25,hud.size.y*.263),100.0,183.0)
	frame.size = Vector2.ONE*edge
	frame.position = Vector2(pause.end.x-edge,pause.end.y+9)
	size = frame.size
	queue_redraw()

func _process(delta: float) -> void:
	frame.visible = not hud.show_admin and not hud.in_pause
	if not frame.visible:
		return
	redraw_time -= delta
	if redraw_time > 0.0:
		return
	redraw_time = .055
	var p := Vector2(hero.global_position.x,hero.global_position.z)
	var direction := heading_vector()
	var heading := direction.angle()
	if p.distance_squared_to(last_position)>.08 or absf(angle_difference(heading,last_heading))>.022:
		last_position = p
		last_heading = heading
		queue_redraw()

func heading_vector() -> Vector2:
	var forward := hero.global_basis.z
	return Vector2(forward.x,-forward.z).normalized()

func to_map(world: Vector2) -> Vector2:
	return size*.5+Vector2(world.x-last_position.x,last_position.y-world.y)*(size.x/MAP_SPAN)

func create_atlas() -> void:
	# The landscape is static. Bake its vector layers once and sample the result
	# as the player moves, keeping the minimap to a handful of HUD draw calls.
	atlas = SubViewport.new()
	atlas.name = "StaticMapAtlas"
	atlas.disable_3d = true
	atlas.transparent_bg = false
	atlas.size = Vector2i(ATLAS_BOUNDS.size*ATLAS_SCALE)
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(atlas)
	atlas_art = Node2D.new()
	atlas.add_child(atlas_art)
	atlas_art.draw.connect(draw_atlas)
	atlas_art.queue_redraw()

func atlas_point(world: Vector2) -> Vector2:
	return (Vector2(world.x,-world.y)-ATLAS_BOUNDS.position)*ATLAS_SCALE

func atlas_points(points: PackedVector2Array) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for point in points:
		projected.append(atlas_point(point))
	return projected

func draw_atlas() -> void:
	var palette := {"land":LAND,"urban":URBAN,"trees":TREES,"green":TREES,"water":WATER,
		"paving":Color("#77776f"),"paths":PATH,"roads":ROAD,"buildings":BUILDING,"courts":COURT}
	atlas_art.draw_rect(Rect2(Vector2.ZERO,Vector2(atlas.size)),BASE)
	for kind in LAYER_ORDER:
		for feature in layers[kind]:
			var color: Color = palette[kind]
			if feature.has("outline"):
				var polygon := atlas_points(feature.outline)
				atlas_art.draw_colored_polygon(polygon,color)
				if kind=="courts":
					atlas_art.draw_polyline(polygon+PackedVector2Array([polygon[0]]),Color("#d9e8d0"),3.0,true)
			elif feature.has("points"):
				var points := atlas_points(feature.points)
				var width := float(feature.width)*ATLAS_SCALE
				if kind=="roads":
					atlas_art.draw_polyline(points,Color("#666361"),width+5.0,true)
				atlas_art.draw_polyline(points,color,width,true)
			else:
				atlas_art.draw_circle(atlas_point(feature.position),float(feature.radius)*ATLAS_SCALE,color,true,-1,true)

func _draw() -> void:
	if hero == null or atlas == null or size.x<=0.0:
		return
	if not last_position.is_finite():
		last_position = Vector2(hero.global_position.x,hero.global_position.z)
	draw_rect(Rect2(Vector2.ZERO,size),BASE)
	var sample_size := Vector2.ONE*MAP_SPAN*ATLAS_SCALE
	var sample := Rect2(atlas_point(last_position)-sample_size*.5,sample_size)
	var visible := sample.intersection(Rect2(Vector2.ZERO,Vector2(atlas.size)))
	if visible.has_area():
		var factor := size.x/sample_size.x
		var destination := Rect2((visible.position-sample.position)*factor,visible.size*factor)
		draw_texture_rect_region(atlas.get_texture(),destination,visible)
	var font := ThemeDB.fallback_font
	for item in [[Vector2(1,10),"PINE CREEK"],[Vector2(-114,-49),"HOOD"]]:
		var point := to_map(item[0])
		var label: String = item[1]
		point.x -= font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x*.5
		draw_string_outline(font,point,label,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,3,EDGE)
		draw_string(font,point,label,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,Color("#ecede2"))
	var center := size*.5
	var text := ""
	var nearest := 36.0*36.0
	for pin in DESTINATIONS:
		var location: Vector2 = pin[0]
		var point := to_map(location)
		if Rect2(Vector2(7,22),size-Vector2(14,32)).has_point(point):
			var t: Color = pin[2]
			draw_colored_polygon(PackedVector2Array([point+Vector2(0,-3.3),point+Vector2(3.3,0),
				point+Vector2(0,3.3),point+Vector2(-3.3,0)]),t)
			draw_arc(point,3.6,0.0,TAU,10,EDGE,1.1,true)
		var distance := last_position.distance_squared_to(location)
		if distance<nearest:
			nearest = distance
			text = pin[1]
	if text!="":
		var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x
		draw_rect(Rect2(Vector2(size.x*.5-width*.5-5,size.y-17),Vector2(width+10,14)),Color("#233139df"))
		draw_string(font,Vector2(size.x*.5-width*.5,size.y-6),text,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#f1e4c9"))
	var forward := heading_vector()
	var cross := Vector2(-forward.y,forward.x)
	var arrow := PackedVector2Array([center+forward*11,center-forward*6+cross*6,
		center-forward*3.3,center-forward*6-cross*6])
	draw_colored_polygon(arrow,Color.WHITE)
	draw_polyline(arrow+PackedVector2Array([arrow[0]]),EDGE,1.35,true)
	draw_rect(Rect2(Vector2(1.0,1.0),size-Vector2(2,2)),EDGE,false,3)
	draw_rect(Rect2(Vector2(3.0,3.0),size-Vector2(6,6)),Color("#a6b0a7"),false,1)
	draw_circle(Vector2(size.x*.5,12),9,EDGE)
	draw_string(font,Vector2(size.x*.5-4.25,16.3),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)
