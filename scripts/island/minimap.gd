extends Control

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
var actor_override: Node3D
var enabled := true
var hud: Control
var refresh := 0.0
var bounds := BOUNDS
var pins := SECTORS
var shoreline := PackedVector2Array()
var roads: Array[PackedVector2Array] = []
var backdrop := Control.new()

func setup(world: Node3D, actor: Node3D, game_hud: Control) -> void:
	plan = world
	if world is Region:
		bounds = world.REGION_BOUNDS
		pins = world.REGION_PINS
	player = actor
	hud = game_hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.show_behind_parent = true
	add_child(backdrop)
	backdrop.draw.connect(draw_backdrop)
	hud.resized.connect(layout_map)
	layout_map()

func layout_map() -> void:
	var width := clampf(hud.size.x*.18,116,232)
	size = Vector2(width,width*.86)
	position = Vector2(hud.size.x-width-21,75)
	backdrop.size = size
	shoreline = trace(plan.outline.slice(0,plan.outline.size()-1))
	roads.clear()
	for route in plan.road_segments:
		roads.append(trace(route))
	backdrop.queue_redraw()
	queue_redraw()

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

func draw_backdrop() -> void:
	if not plan:
		return
	backdrop.draw_rect(Rect2(Vector2.ZERO,size),Color("#163d4b"))
	backdrop.draw_colored_polygon(shoreline,Color("#52755b"))
	for route in roads:
		if route.size()<2:
			continue
		backdrop.draw_polyline(route,Color("#d4c9a7"),1.1,true)
	var font := ThemeDB.fallback_font
	for sector in pins:
		var p := map_point(sector[0])
		backdrop.draw_circle(p,1.9,Color("#ffe3a2"))
		var width := font.get_string_size(sector[1],HORIZONTAL_ALIGNMENT_LEFT,-1,9).x
		backdrop.draw_string(font,p+Vector2(-width*.5,11),sector[1],HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("#fff6e2"))
	backdrop.draw_string(font,Vector2(size.x-18,15),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12)

func _draw() -> void:
	if not plan:
		return
	var font := ThemeDB.fallback_font
	if is_instance_valid(objective):
		var marker := map_point(Vector2(objective.global_position.x,objective.global_position.z))
		draw_circle(marker,6.0,Color("#263340"))
		draw_circle(marker,4.0,Color("#ffcb73"))
		draw_string(font,marker+Vector2(7,-4),"AUTO",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#ffdc99"))
	var actor := actor_override if is_instance_valid(actor_override) else player
	if not is_instance_valid(actor):
		return
	var position_on_map := map_point(Vector2(actor.global_position.x,actor.global_position.z))
	var forward := actor.global_basis.z
	var direction := Vector2(forward.x,forward.z).normalized()
	var side := direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([position_on_map+direction*6,position_on_map-direction*4+side*3.7,position_on_map-direction*4-side*3.7]),Color("#fff4d8"))
