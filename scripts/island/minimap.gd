extends Control

const BOUNDS := Rect2(-234,-184,428,355)
const SECTORS := [
	[Vector2(-172,-99),"Porto"],[Vector2(-84,-56),"Città ricca"],
	[Vector2(-122,65),"Città povera"],[Vector2(-17,-142),"Lido"],
	[Vector2(103,-16),"Foresta"],[Vector2(59,-75),"Aerodromo"],
	[Vector2(-15,49),"Deposito Sud"],[Vector2(92,105),"Piccola Città"],
]
var plan: Node3D
var player: Node3D
var hud: Control
var refresh := 0.0

func setup(world: Node3D, actor: Node3D, game_hud: Control) -> void:
	plan = world
	player = actor
	hud = game_hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.resized.connect(layout_map)
	layout_map()

func layout_map() -> void:
	var width := clampf(hud.size.x*.18,116,232)
	size = Vector2(width,width*.86)
	position = Vector2(hud.size.x-width-21,75)
	queue_redraw()

func _process(delta: float) -> void:
	visible = not hud.show_admin and not hud.in_pause
	refresh -= delta
	if visible and refresh<=0.0:
		refresh = .12
		queue_redraw()

func map_point(point: Vector2) -> Vector2:
	return (point-BOUNDS.position)/BOUNDS.size*(size-Vector2(12,12))+Vector2(6,6)

func trace(points: PackedVector2Array) -> PackedVector2Array:
	var mapped := PackedVector2Array()
	for point in points:
		mapped.append(map_point(point))
	return mapped

func _draw() -> void:
	if not plan:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#163d4b"))
	draw_colored_polygon(trace(plan.outline.slice(0,plan.outline.size()-1)),Color("#52755b"))
	for route in plan.road_segments:
		draw_polyline(trace(route),Color("#d4c9a7"),1.1,true)
	var font := ThemeDB.fallback_font
	for sector in SECTORS:
		var p := map_point(sector[0])
		draw_circle(p,1.9,Color("#ffe3a2"))
		var width := font.get_string_size(sector[1],HORIZONTAL_ALIGNMENT_LEFT,-1,9).x
		draw_string(font,p+Vector2(-width*.5,11),sector[1],HORIZONTAL_ALIGNMENT_LEFT,-1,9,Color("#fff6e2"))
	draw_string(font,Vector2(size.x-18,15),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12)
	var position_on_map := map_point(Vector2(player.global_position.x,player.global_position.z))
	var forward := player.global_basis.z
	var direction := Vector2(forward.x,forward.z).normalized()
	var side := direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([position_on_map+direction*6,position_on_map-direction*4+side*3.7,position_on_map-direction*4-side*3.7]),Color("#fff4d8"))
