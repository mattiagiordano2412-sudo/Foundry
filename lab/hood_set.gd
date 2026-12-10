extends Node3D

const BASE_SPAWN := Vector3(0, .04, 7.7)
const CONTACT := Vector3(2.15, .02, 4.65)
const FRONT := Vector3(2.8, .03, -11.5)
const ROOF := Vector3(1.0, 2.74, -15.0)
const LATCH := Vector3(1.0, 2.84, -16.5)
const GATE := Vector3(7.18, .04, -22.1)
const SIDE := Vector3(8.35, .04, -22.1)
const BAG := Vector3(2.8, .04, -21.15)
const YARD := Vector3(3.35, .04, -21.65)

const CONCRETE := Color("#807c71")
const WALL := Color("#676763")
const SAGE := Color("#536f60")
const METAL := Color("#44515b")
const DARK := Color("#303737")
const GOLD := Color("#ffbb71")

var shutter: Node3D
var latch: Node3D
var gate: Node3D
var bag: Node3D
var fitter: Node3D
var lookout: Node3D
var bag_label: Label3D
var _materials: Dictionary = {}


func assemble() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("#405871")
	atmosphere.sky_horizon_color = Color("#a39991")
	atmosphere.ground_horizon_color = Color("#908275")
	atmosphere.ground_bottom_color = Color("#4c4f52")
	sky.sky_material = atmosphere
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d3dbf2")
	environment.ambient_light_energy = .66
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("#a59f9f")
	environment.fog_density = .012
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35,-38,0)
	sun.light_color = Color("#ffc18e")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 36
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	box(Vector3(0,-.30,-10),Vector3(35,.60,53),Color("#58585a"))
	box(Vector3(-.5,.008,5),Vector3(13,.016,11),CONCRETE,false)
	box(Vector3(3,.009,-22),Vector3(8.4,.018,10),Color("#747b72"),false)
	for x in [-17.2,17.2]:
		box(Vector3(x,1,-10),Vector3(.4,2,53),Color("#5e676a"))
	for z in [-36.3,16.3]:
		box(Vector3(0,1,z),Vector3(35,2,.4),Color("#5e676a"))
	make_base()
	make_workshop()
	make_streets()


func make_base() -> void:
	var clay := Color("#8b6656")
	box(Vector3(-5.4,1.35,6.35),Vector3(.48,2.7,10.65),clay)
	box(Vector3(.1,1.35,11.58),Vector3(11.45,2.7,.45),clay)
	box(Vector3(5.75,1.0,6.7),Vector3(.40,2.0,9.5),Color("#525b55"))
	box(Vector3(-3.9,.45,8.0),Vector3(1.05,.9,1.1),Color("#5a5850"))
	box(Vector3(-3.9,.46,9.32),Vector3(.95,.92,1.08),Color("#706759"))
	box(Vector3(-3,1.2,10.65),Vector3(3.8,.24,1.25),SAGE)
	box(Vector3(-3.8,1.66,10.75),Vector3(.35,.68,.26),METAL,false)
	box(Vector3(-2.95,1.46,10.73),Vector3(.60,.21,.38),METAL,false)
	box(Vector3(2.50,.72,3.8),Vector3(2.2,.19,.68),Color("#4b4c42"))
	box(Vector3(2.5,.39,3.8),Vector3(1.85,.78,.62),Color("#6a6454"))
	box(Vector3(2.30,.865,3.9),Vector3(.62,.10,.29),Color("#a49882"),false)
	box(Vector3(2.85,.87,3.85),Vector3(.30,.12,.3),Color("#9a5c3d"),false)
	holder("Base di Duke",Vector3(.05,2.12,11.22),false)
	fitter = figure(CONTACT,Color("#4f694d"),Color("#bc9276"))
	fitter.name = "WorkshopContact"
	fitter.rotation.y = PI
	lookout = figure(Vector3(-3.15,.02,3.04),Color("#6b596b"),Color("#9a7863"))
	lookout.name = "BaseLookout"
	lookout.rotation.y = .76
	lamp(Vector3(2.52,2.35,3.55),Color("#ffb772"),5.9)


func make_workshop() -> void:
	box(Vector3(3.0,1.35,-14.7),Vector3(8.18,2.7,4.28),WALL)
	box(Vector3(2.97,2.682,-14.75),Vector3(8.30,.08,4.25),Color("#7b836e"),false)
	box(Vector3(.0,1.0,-12.48),Vector3(1.62,2.0,.22),Color("#58615b"),false)
	box(Vector3(6.03,1.08,-12.48),Vector3(1.35,2.16,.22),Color("#58615b"),false)
	box(Vector3(3.02,1.08,-12.45),Vector3(3.88,2.16,.095),DARK,false)
	shutter = Node3D.new()
	shutter.position = Vector3(3.02,.52,-12.37)
	add_child(shutter)
	for i in 12:
		box(Vector3(0,.085 + i*.176,0),Vector3(3.84,.163,.07),METAL,false,shutter)
	box(Vector3(0,.015,.013),Vector3(3.92,.08,.102),Color("#ad8052"),false,shutter)
	holder("OFFICINA",Vector3(3.04,2.38,-12.42),false)
	lamp(Vector3(4.87,2.38,-11.94),GOLD,6)
	# Walkable collision under the exterior stair treads.
	box(Vector3(-2.86,1.26,-11.20),Vector3(1.72,.24,6.06),DARK,true,null,deg_to_rad(25))
	for i in 14:
		box(Vector3(-2.86,.13+i*.18,-8.60-i*.39),Vector3(1.77,.095,.34),METAL,false)
	box(Vector3(-2.86,2.41,-15.08),Vector3(1.75,.24,2.40),METAL)
	for i in 6:
		box(Vector3(-3.72,.61+i*.38,-8.77-i*.85),Vector3(.055,.9,.055),METAL,false)
	box(Vector3(-3.72,2.36,-11.2),Vector3(.06,.07,6.05),METAL,false,null,deg_to_rad(25))
	holder("Scala esterna",Vector3(-3.16,1.62,-8.34),true)
	for entry in [[Vector3(-.34,3.12,-16.73),Vector3(1.53,.84,.115)],
			[Vector3(4.34,3.12,-16.73),Vector3(5.53,.84,.115)]]:
		box(entry[0],entry[1],SAGE)
	latch = box(Vector3(1.0,3.12,-16.73),Vector3(1.15,.84,.13),METAL)
	box(Vector3(0,-.18,.12),Vector3(.28,.11,.08),GOLD,false,latch)
	box(Vector3(-1.24,1.16,-21.42),Vector3(.24,2.32,9.35),WALL)
	box(Vector3(3.01,1.16,-26.0),Vector3(8.68,2.32,.27),WALL)
	box(Vector3(7.15,1.03,-19.02),Vector3(.26,2.06,4.31),WALL)
	box(Vector3(7.15,1.03,-24.51),Vector3(.26,2.06,3.00),WALL)
	gate = box(Vector3(7.15,1.04,-22.11),Vector3(.15,2.08,1.86),METAL)
	box(Vector3(.091,-.08,0),Vector3(.04,.23,.30),GOLD,false,gate)
	holder("Ingresso di servizio",Vector3(7.45,2.42,-22.1),true)
	box(Vector3(.27,.40,-24.21),Vector3(1.02,.8,1.28),Color("#947b58"))
	box(Vector3(5.0,.45,-24.41),Vector3(1.53,.90,.88),Color("#5e6f67"))
	box(Vector3(2.77,.33,-21.16),Vector3(1.16,.66,.85),Color("#8b7854"))
	bag = Node3D.new()
	bag.position = BAG + Vector3.UP * .68
	add_child(bag)
	box(Vector3.ZERO,Vector3(.62,.33,.32),Color("#b96c57"),false,bag)
	box(Vector3(0,.15,0),Vector3(.34,.17,.12),DARK,false,bag)
	box(Vector3(0,.03,.175),Vector3(.52,.05,.024),GOLD,false,bag)
	bag_label = holder("Borsa",BAG+Vector3.UP*1.52,true)
	lamp(Vector3(2.75,3.04,-23.05),Color("#ffb16e"),7.0)


func make_streets() -> void:
	box(Vector3(9.8,.015,-10.78),Vector3(1.45,.03,28.0),CONCRETE,false)
	box(Vector3(3,.016,-7.4),Vector3(7.8,.032,2.35),CONCRETE,false)
	box(Vector3(9.5,.72,-16.84),Vector3(1.4,1.44,6.56),Color("#7b685b"))
	box(Vector3(9.28,.6,-21.0),Vector3(.84,1.2,1.78),SAGE)
	for x in [-12.4,13.2]:
		for z in [6.8,-3.9,-12.8,-27.9]:
			var tone := Color("#6a665b") if int(z) % 2 == 0 else Color("#675b57")
			box(Vector3(x,1.62,z),Vector3(4.3,3.24,5.75),tone)
			for center in [-1.12,1.12]:
				box(Vector3(x + center,1.95,z+2.89),Vector3(.88,.81,.045),Color("#405460"),false)
			box(Vector3(x,.54,z+2.9),Vector3(1.18,1.08,.055),SAGE,false)
	for z in range(-1,-30,-4):
		box(Vector3(11.6,.02,z),Vector3(.09,.021,1.6),Color("#b4a773"),false)
	for at in [Vector3(6.34,0,-5.27),Vector3(-6.42,0,-5),Vector3(11.6,0,-24.2)]:
		box(at+Vector3.UP*1.65,Vector3(.07,3.3,.07),METAL,false)
		box(at+Vector3.UP*3.35,Vector3(.49,.12,.31),METAL,false)
		lamp(at+Vector3.UP*3.22,Color("#f8c284"),6.0)


func box(at: Vector3, dimensions: Vector3, color: Color, solid := true, parent: Node3D = null,
		tilt := 0.0) -> Node3D:
	var prop: Node3D
	if solid:
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		hit.shape = shape
		body.add_child(hit)
		prop = body
	else:
		prop = Node3D.new()
	prop.position = at
	prop.rotation.x = tilt
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = surface(color)
	instance.mesh = mesh
	prop.add_child(instance)
	(parent if parent != null else self).add_child(prop)
	return prop


func surface(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = .81
		_materials[color] = mat
	return _materials[color]


func holder(caption: String, at: Vector3, billboard: bool) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = caption
	label.font_size = 34
	label.outline_size = 8
	label.modulate = Color("#f3ddab")
	label.pixel_size = .006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	add_child(label)
	return label


func lamp(at: Vector3, shade: Color, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = shade
	light.light_energy = 1.45
	light.omni_range = reach
	add_child(light)


func figure(at: Vector3, coat: Color, skin: Color) -> Node3D:
	var actor := Node3D.new()
	actor.position = at
	add_child(actor)
	ellipsoid(actor,Vector3(0,1.01,0),Vector3(.34,.43,.22),coat)
	ellipsoid(actor,Vector3(0,1.52,0),Vector3(.279,.31,.26),skin)
	ellipsoid(actor,Vector3(0,1.69,-.02),Vector3(.283,.20,.27),DARK)
	for side in [-1,1]:
		var arm := ellipsoid(actor,Vector3(side*.31,.96,.04),Vector3(.110,.29,.12),coat)
		arm.name = "ArmL" if side < 0 else "ArmR"
		ellipsoid(arm,Vector3(0,-.53,.20),Vector3(.94,.38,.72),skin)
		var leg := ellipsoid(actor,Vector3(side*.155,.45,0),Vector3(.126,.40,.137),DARK)
		leg.name = "LegL" if side < 0 else "LegR"
		ellipsoid(actor,Vector3(side*.15,.12,.049),Vector3(.15,.102,.22),Color("#2b3437"))
		ellipsoid(actor,Vector3(side*.11,1.54,.236),Vector3(.058,.027,.025),Color("#343838"))
	return actor


func ellipsoid(parent: Node3D, at: Vector3, radius: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 14
	mesh.rings = 7
	mesh.material = surface(color)
	node.mesh = mesh
	node.position = at
	node.scale = radius
	parent.add_child(node)
	return node
