extends Node3D
## A visual prop next to a supplied doorway. The chapter owns input and saves.
const Cemento := preload("res://scripts/ui/cemento_theme.gd")
const AMBER := Color("#ebba59")
const GREEN := Color("#89e5a5")
const WARM := Color("#ffc183")

var swan := false
var engaged := false
var light: StandardMaterial3D
var sign_pivot: Node3D
var response: Tween

func install(entry: Vector3, outward: Vector3, faction: StringName) -> void:
	swan = faction == &"swan"
	var facing := outward.slide(Vector3.UP).normalized()
	var side := Vector3.UP.cross(facing)
	global_position = entry + side * (1.32 if swan else -1.32) + facing * .40
	if not facing.is_zero_approx():
		look_at(global_position + facing, Vector3.UP, true)
	if swan:
		box(self, Vector3(0, .51, 0), Vector3(.20, 1.02, .22), Color("#26383e"))
		box(self, Vector3(0, 1.04, .025), Vector3(.39, .21, .29), Color("#33474e"))
		var strip := box(self, Vector3(0, 1.055, .174), Vector3(.25, .055, .025), AMBER)
		light = strip.mesh.material
		label(self, "CONTROLLO", Vector3(0, .98, .179), .0036, Color("#e6ebe2"))
	else:
		box(self, Vector3(0, .23, 0), Vector3(.48, .46, .40), Color("#594133"))
		for y in [.12, .29]:
			box(self, Vector3(0, y, .207), Vector3(.49, .022, .02), Color("#957356"))
		box(self, Vector3(.16, .48, .05), Vector3(.14, .04, .13), Color("#58443b"))
		var lantern := box(self, Vector3(.16, .555, .05), Vector3(.105, .13, .10), WARM)
		light = lantern.mesh.material
		box(self, Vector3(.16, .634, .05), Vector3(.144, .03, .14), Color("#58443b"))
		sign_pivot = Node3D.new()
		sign_pivot.position = Vector3(-.06, .63, .18)
		sign_pivot.rotation.z = -.12
		add_child(sign_pivot)
		box(sign_pivot, Vector3(0, .06, 0), Vector3(.48, .24, .047), Color("#75503d"))
		label(sign_pivot, "ENTRA", Vector3(0, .06, .03), .006, Color("#ffe4aa"))
	light.emission_enabled = true
	set_engaged(false)

func set_engaged(value: bool) -> void:
	if response and response.is_running():
		response.kill()
	engaged = value
	if swan:
		light.emission = GREEN if engaged else AMBER
		light.albedo_color = light.emission
		light.emission_energy_multiplier = .82 if engaged else .36
		return
	light.emission = WARM
	light.emission_energy_multiplier = .80 if engaged else .30
	if value:
		response = create_tween()
		response.tween_property(sign_pivot, "rotation:z", .14, .14)
		response.tween_property(sign_pivot, "rotation:z", -.12, .42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		sign_pivot.rotation.z = -.12

func face_contact(contact: Node3D, visitor: Vector3) -> void:
	var direction := (visitor - contact.global_position).slide(Vector3.UP)
	if direction.length_squared() > .02:
		contact.look_at(contact.global_position + direction, Vector3.UP, true)

func box(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = .88
	mesh.material = material
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.position = at
	parent.add_child(model)
	return model

func label(parent: Node3D, copy: String, at: Vector3, pixels: float, ink: Color) -> void:
	var sign := Label3D.new()
	sign.text = copy
	sign.font = Cemento.DISPLAY
	sign.font_size = 28
	sign.pixel_size = pixels
	sign.modulate = ink
	sign.outline_size = 0
	sign.double_sided = false
	sign.position = at
	parent.add_child(sign)
