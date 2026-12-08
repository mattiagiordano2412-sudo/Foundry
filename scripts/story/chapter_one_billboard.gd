extends Node3D
## The story uses the same Joanne portrait on the photograph and the board.
## Only the VAN/CRASH sequence owns this prop; nothing is added to free roam.
const Portrait := preload("res://assets/prologue/joanne_memory.jpg")
const Supports := Color("#403f43")
const Back := Color("#1b2832")
const Type := Color("#eff1e4")

var panel: Node3D
var reveal: Marker3D
var damaged := false

func dress(at: Vector3, from: Vector3) -> void:
	global_position = at
	var direction := Vector3(from.x - at.x, 0, from.z - at.z)
	if direction.length_squared() > .1:
		look_at(at + direction, Vector3.UP, true)
	for x in [-2.4, 2.4]:
		box(self, Vector3(x, 1.57, 0), Vector3(.21, 3.14, .25), Supports)
		box(self, Vector3(x, .12, 0), Vector3(.55, .24, .65), Supports)
	panel = Node3D.new()
	panel.position = Vector3(0, 3.92, 0)
	add_child(panel)
	box(panel, Vector3.ZERO, Vector3(6.45, 2.95, .19), Supports)
	box(panel, Vector3(0, 0, .107), Vector3(6.27, 2.76, .045), Back)
	box(panel, Vector3(.80, -.93, .139), Vector3(4.44, .06, .021), Color("#ac3d47"))
	var image_mesh := QuadMesh.new()
	image_mesh.size = Vector2(1.70, 2.51)
	var poster := MeshInstance3D.new()
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = Portrait
	paper.roughness = .86
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	poster.mesh = image_mesh
	poster.material_override = paper
	poster.position = Vector3(-2.10, -.01, .145)
	panel.add_child(poster)
	printing("MAXICORP", Vector3(.81, .61, .15), 71, .012)
	printing("JOANNE  /  CEO", Vector3(.81, -.12, .15), 42, .010)
	printing("RICERCA E SVILUPPO", Vector3(.81, -.56, .15), 27, .009)
	reveal = Marker3D.new()
	reveal.position = Vector3(0, .05, 4)
	add_child(reveal)

func impact() -> void:
	if not is_instance_valid(panel) or damaged:
		return
	damaged = true
	var crumple := Node3D.new()
	crumple.position = Vector3(0, 1.06, .14)
	add_child(crumple)
	box(crumple, Vector3.ZERO, Vector3(1.02, .22, .09), Color("#241f21"))
	for side: int in [-1, 1]:
		var torn := Node3D.new()
		torn.position = Vector3(side * .32, -.045, .045)
		torn.rotation = Vector3(-.24, side * .24, side * .41)
		crumple.add_child(torn)
		box(torn, Vector3.ZERO, Vector3(.69, .14, .07), Color("#6a645e"))
		box(torn, Vector3(-side * .14, .027, .043), Vector3(.27, .046, .016), Color("#cab49b"))
	# The lower trim peels away from the face. Keep the portrait and
	# headline readable when the player walks up to identify Joanne.
	var torn_edge := Node3D.new()
	torn_edge.position = Vector3(2.22, -1.26, .14)
	torn_edge.rotation = Vector3(.28, -.24, -.22)
	panel.add_child(torn_edge)
	box(torn_edge, Vector3.ZERO, Vector3(1.65, .25, .085), Supports)
	box(torn_edge, Vector3(.08, .11, .049), Vector3(1.45, .036, .015), Color("#b2a292"))
	box(torn_edge, Vector3(.66, -.23, 0), Vector3(.13, .57, .079), Supports)
	var settled_rotation := Vector3(-.09, .035, -.144)
	var settled_position := Vector3(0, 3.60, -.16)
	# Recreated boards restore the damage without replaying the live collision.
	var van := get_parent().get_node_or_null("ChapterOneTaskForceVan") as AnimatableBody3D
	if not is_instance_valid(van):
		panel.rotation = settled_rotation
		panel.position = settled_position
		return
	var shake := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	shake.tween_property(panel, "rotation", Vector3(-.285, .11, -.23), .105).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	shake.parallel().tween_property(panel, "position", Vector3(.10, 3.58, -.41), .105)
	shake.tween_property(panel, "rotation", Vector3(.085, -.05, -.062), .205).set_trans(Tween.TRANS_SINE)
	shake.parallel().tween_property(panel, "position", Vector3(-.08, 3.75, .02), .205)
	shake.tween_property(panel, "rotation", settled_rotation, .47).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	shake.parallel().tween_property(panel, "position", settled_position, .47)

func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var model := MeshInstance3D.new()
	var crate := BoxMesh.new()
	crate.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = .8
	crate.material = paint
	model.mesh = crate
	model.position = at
	parent.add_child(model)

func printing(copy: String, at: Vector3, point_size: int, pixel: float) -> void:
	var label := Label3D.new()
	label.text = copy
	label.position = at
	label.font_size = point_size
	label.pixel_size = pixel
	label.modulate = Type
	label.outline_size = 0
	label.double_sided = false
	panel.add_child(label)
