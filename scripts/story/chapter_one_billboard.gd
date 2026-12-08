extends Node3D
## The story uses the same Joanne portrait on the photograph and the board.
## Only the VAN/CRASH sequence owns this prop; nothing is added to free roam.
const Portrait := preload("res://assets/prologue/joanne_memory.jpg")
const Supports := Color("#403f43")
const Back := Color("#1b2832")
const Type := Color("#eff1e4")

var panel: Node3D
var reveal: Marker3D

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
	if not is_instance_valid(panel):
		return
	panel.rotation.z = -.112
	panel.rotation.x = .064
	panel.position.y -= .35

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
