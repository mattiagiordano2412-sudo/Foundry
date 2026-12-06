extends Control

const Cemento := preload("res://scripts/ui/cemento_theme.gd")
const MAP_PIN := preload("res://assets/ui/cemento/icons/pin.png")
const WATER := Color("#20272b")
const LAND := Color("#424541")
const ROAD := Color("#bcb7ab")
const KEYLINE := Color("#8d8982")
const LABEL_BG := Color("#202124eb")

const CountyLayout := preload("res://scripts/island/outskirts_layout.gd")
const Region := preload("res://scripts/island/region.gd")
const BOUNDS := Rect2(-234,-184,428,355)
const SECTORS := [
	[Vector2(-172,-99),"Porto"],[Vector2(-84,-56),"Città ricca"],
	[Vector2(-122,65),"Città povera"],[Vector2(-17,-142),"Lido"],
	[Vector2(103,-16),"Foresta"],[Vector2(59,-75),"Aerodromo"],
	[Vector2(-15,49),"Deposito Sud"],[Vector2(92,105),"Piccola Città"],
]
var plan: Node3D
var player: Node3D
var objective: Node3D
var objective_label := "AUTO"
var actor_override: Node3D
var enabled := true
var hud: Control
var refresh := 0.0
var bounds := BOUNDS
var pins := SECTORS
var shoreline := PackedVector2Array()
var roads: Array[PackedVector2Array] = []
var backdrop := Control.new()
var local_venues: Array[Dictionary] = []
const SHORT_NAME := {
	"MARINA CLUB":"MARINA CLUB","CAFFE DEL MOLO":"CAFFE DEL MOLO",
	"NOLEGGIO TAVOLE":"NOLEGGIO TAVOLE","Piazza Canal Union":"CANAL UNION",
	"Ingresso studi della Valle":"VALLE / STUDI", "GIARDINI DELLA MAREA":"GIARDINI MAREA",
	"PINE CREEK":"PINE CREEK","HOOD":"HOOD","PONTE DEL PINO":"PONTE DEL PINO",
	"PIAZZETTA 17":"PIAZZETTA 17","LAGO DI PINE CREEK":"LAGO","PINE FUEL":"PINE FUEL",
	"SCALO MERCI":"SCALO MERCI",
}

func setup(world: Node3D, actor: Node3D, game_hud: Control) -> void:
	plan = world
	if world is Region:
		bounds = world.REGION_BOUNDS
		pins = world.REGION_PINS.duplicate()
		if world.has_meta(&"outskirts_connected"):
			# A single overview dot keeps labels legible at iPhone width;
			# the context line identifies all six exact local places.
			pins.append([CountyLayout.BRIDGE,"Pine / Hood"])
		for entry: Dictionary in world.inventory:
			if SHORT_NAME.has(entry.name):
				local_venues.append({"point":Vector2(entry.position.x,entry.position.z),"label":SHORT_NAME[entry.name]})
	player = actor
	hud = game_hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.show_behind_parent = true
	add_child(backdrop)
	backdrop.draw.connect(draw_backdrop)
	hud.resized.connect(layout_map)
	hud.safe_area_changed.connect(reposition)
	layout_map()

func layout_map() -> void:
	var width := clampf(hud.size.x*.18,116,232)
	size = Vector2(width,width*.86)
	reposition()
	backdrop.size = size
	shoreline = trace(plan.outline.slice(0,plan.outline.size()-1))
	roads.clear()
	for route in plan.road_segments:
		roads.append(trace(route))
	backdrop.queue_redraw()
	queue_redraw()

func reposition() -> void:
	position = Vector2(hud.size.x-size.x-maxf(21,hud.safe_margin.z),maxf(75,hud.safe_margin.y+52))

func _process(delta: float) -> void:
	visible = enabled and not hud.show_admin and not hud.in_pause
	refresh -= delta
	if visible and refresh<=0.0:
		refresh = .12
		queue_redraw()

func map_point(point: Vector2) -> Vector2:
	return (point-bounds.position)/bounds.size*(size-Vector2(12,12))+Vector2(6,6)

func trace(points: PackedVector2Array) -> PackedVector2Array:
	var mapped := PackedVector2Array()
	for point in points:
		var projected := map_point(point)
		if mapped.is_empty() or mapped[-1].distance_squared_to(projected)>=.64:
			mapped.append(projected)
	return mapped

func layout_labels(font: Font, map_size: Vector2) -> Array[Dictionary]:
	var labels := place_labels(font,map_size,9,2.0)
	if labels.size()!=pins.size():
		labels = place_labels(font,map_size,8,1.0)
	if labels.size()!=pins.size():
		labels = place_labels(font,map_size,8,1.0,.25,2)
	if labels.size()!=pins.size():
		labels = place_labels(font,map_size,8,0.0,0.0,1)
	return labels

func place_labels(font: Font, map_size: Vector2, text_size: int, padding: float, spacing := 1.0, scan_step := 4) -> Array[Dictionary]:
	var occupied: Array[Rect2] = []
	var entries: Array[Dictionary] = []
	var chart := Rect2(Vector2(2,2),map_size-Vector2(4,4))
	occupied.append(Rect2(Vector2(map_size.x-20,2),Vector2(17,17)))
	for sector in pins:
		var world_pos: Vector2 = sector[0]
		var point := (world_pos-bounds.position)/bounds.size*(map_size-Vector2(12,12))+Vector2(6,6)
		occupied.append(Rect2(point-Vector2(2.5,2.5),Vector2(5,5)))
		var caption: String = sector[1]
		var width := ceilf(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x)
		entries.append({"caption":caption,"point":point,"width":width})
	entries.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return float(a.width)>float(b.width) or (a.width==b.width and String(a.caption)<String(b.caption)))
	var placed: Array[Dictionary] = []
	var height := ceilf(font.get_height(text_size))+2.0
	for entry in entries:
		var point: Vector2 = entry.point
		var extent := Vector2(float(entry.width)+padding*2.0,height)
		var options := [
			Vector2(-extent.x*.5,4), Vector2(-extent.x*.5,-height-4),
			Vector2(4,-height*.5), Vector2(-extent.x-4,-height*.5),
			Vector2(4,4), Vector2(-extent.x-4,4),
			Vector2(4,-height-4), Vector2(-extent.x-4,-height-4),
			Vector2(-extent.x*.5,height+7), Vector2(-extent.x*.5,-height*2.0-7),
			Vector2(4,height+7), Vector2(-extent.x-4,height+7),
			Vector2(4,-height*2.0-7), Vector2(-extent.x-4,-height*2.0-7),
		]
		var best := Rect2()
		var best_distance := INF
		for offset: Vector2 in options:
			var start := (point+offset).clamp(chart.position,chart.end-extent).floor()
			var rect := Rect2(start,extent)
			if label_slot_free(rect,occupied,spacing):
				best = rect
				break
		# Tight layouts need an occasional offset beyond the usual 8 compass slots.
		# This is called only when the static backdrop is laid out, not per marker update.
		if not best.has_area():
			for y in range(int(chart.position.y),floori(chart.end.y-extent.y)+1,scan_step):
				for x in range(int(chart.position.x),floori(chart.end.x-extent.x)+1,scan_step):
					var rect := Rect2(Vector2(x,y),extent)
					var distance := rect.get_center().distance_squared_to(point)
					if distance<best_distance and label_slot_free(rect,occupied,spacing):
						best_distance = distance
						best = rect
		if best.has_area():
			placed.append({"caption":entry.caption,"point":point,"rect":best,"text_size":text_size,"padding":padding})
			occupied.append(best)
	return placed

static func label_slot_free(rect: Rect2, occupied: Array[Rect2], spacing: float) -> bool:
	var gutter := rect.grow(spacing)
	for used in occupied:
		if used.intersects(gutter):
			return false
	return true

func draw_backdrop() -> void:
	if not plan:
		return
	backdrop.draw_rect(Rect2(Vector2.ZERO,size),WATER)
	backdrop.draw_colored_polygon(shoreline,LAND)
	for route in roads:
		if route.size()<2:
			continue
		backdrop.draw_polyline(route,ROAD,1.1,true)
	var font := Cemento.BODY
	for sector in pins:
		backdrop.draw_circle(map_point(sector[0]),1.9,Cemento.MUTED)
	var labels := layout_labels(font,size)
	if labels.size()==pins.size():
		for entry in labels:
			var rect: Rect2 = entry.rect
			var point: Vector2 = entry.point
			var edge := point.clamp(rect.position,rect.end)
			if point.distance_squared_to(edge)>42.0:
				backdrop.draw_line(point,edge,KEYLINE,1.0,true)
		for entry in labels:
			var rect: Rect2 = entry.rect
			var text_size: int = entry.text_size
			var baseline := rect.position+Vector2(float(entry.padding),1.0+font.get_ascent(text_size))
			backdrop.draw_rect(rect,LABEL_BG)
			backdrop.draw_string(font,baseline,entry.caption,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,Cemento.INK)
	else:
		# Preserve every label if a future map has more pins than can fit.
		for sector in pins:
			var p := map_point(sector[0])
			var width := font.get_string_size(sector[1],HORIZONTAL_ALIGNMENT_LEFT,-1,9).x
			backdrop.draw_string(font,p+Vector2(-width*.5,11),sector[1],HORIZONTAL_ALIGNMENT_LEFT,-1,9,Cemento.INK)
	backdrop.draw_rect(Rect2(Vector2(.5,.5),size-Vector2.ONE),KEYLINE,false,1)
	var north := Vector2(size.x-12,11)
	backdrop.draw_circle(north,8,LABEL_BG,true,-1,true)
	backdrop.draw_string(font,north+Vector2(-3.85,4),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Cemento.INK)

func _draw() -> void:
	if not plan:
		return
	var font := Cemento.BODY
	if is_instance_valid(objective):
		var marker := map_point(Vector2(objective.global_position.x,objective.global_position.z))
		draw_circle(marker,7.0,LABEL_BG,true,-1,true)
		draw_texture_rect(MAP_PIN,Rect2(marker-Vector2(8,8),Vector2(16,16)),false,Cemento.ACCENT)
		var width := font.get_string_size(objective_label,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x
		var text_x := marker.x+8.0 if marker.x+width+12.0<size.x else marker.x-width-8.0
		var baseline := Vector2(maxf(3.0,text_x),maxf(11.0,marker.y-4.0))
		draw_rect(Rect2(baseline-Vector2(2,10),Vector2(width+4.0,13)),LABEL_BG)
		draw_string(font,baseline,objective_label,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Cemento.INK)
	var actor := actor_override if is_instance_valid(actor_override) else player
	if not is_instance_valid(actor):
		return
	var world_pos := Vector2(actor.global_position.x,actor.global_position.z)
	var venue := {}
	var nearest := 92.0*92.0
	for item: Dictionary in local_venues:
		var distance := world_pos.distance_squared_to(item.point)
		if distance<nearest:
			nearest = distance
			venue = item
	if not venue.is_empty() and not is_instance_valid(objective):
		var marker := map_point(venue.point)
		draw_arc(marker,4.0,0.0,TAU,12,Cemento.FOCUS,1.1,true)
		var caption: String = venue.label
		var width := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x
		draw_rect(Rect2(Vector2(size.x*.5-width*.5-5,size.y-18),Vector2(width+10,15)),LABEL_BG)
		draw_string(font,Vector2(size.x*.5-width*.5,size.y-6),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Cemento.INK)
	var position_on_map := map_point(world_pos)
	var forward := actor.global_basis.z
	var direction := Vector2(forward.x,forward.z).normalized()
	var side := direction.orthogonal()
	var chevron := PackedVector2Array([position_on_map+direction*6,position_on_map-direction*4+side*3.7,position_on_map-direction*4-side*3.7])
	draw_colored_polygon(chevron,Cemento.INK)
	draw_polyline(chevron+PackedVector2Array([chevron[0]]),LABEL_BG,1.15,true)
