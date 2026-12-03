extends Node3D
## Exhaust and tire dust share one instanced billboard mesh per active plume.

enum Fume { IDLE, LOAD, OPACITY, SIZE, LIFE, TINT }

# Idle and loaded emit rates, opacity, spread scale, plume life, smoke tint.
const EXHAUST := {
	"work_pickup": [2.4,8.0,.52,1.20,.95,Color("#a1a1a2")],
	"short_4x4": [1.7,6.2,.27,1.05,.81,Color("#a8a6a4")],
	"station_wagon": [1.0,4.1,.24,.89,.73,Color("#bbbbb6")],
	"family_suv": [1.2,4.6,.24,1.02,.79,Color("#b7bab9")],
	"work_van": [3.0,9.3,.58,1.23,1.03,Color("#8d8c8f")],
	"nineties_hatch": [1.5,4.9,.27,.87,.80,Color("#b2adab")],
	"city_compact": [.6,2.4,.15,.69,.66,Color("#d3d5d3")],
	"used_sedan": [2.7,7.6,.55,1.10,1.06,Color("#989396")],
	"lowrider": [2.0,5.8,.29,1.12,.88,Color("#aaa5a4")],
	"muscle": [2.2,10.5,.49,1.21,.94,Color("#a5a09d")],
	"sport_coupe": [1.1,6.2,.24,.85,.77,Color("#b7bcbe")],
	"taxi": [1.5,5.0,.28,.97,.88,Color("#b5b3ad")],
	"delivery_van": [2.0,6.4,.33,1.07,.98,Color("#9c9b9b")],
	"minivan": [1.0,3.8,.21,1.06,.80,Color("#c1c2bd")],
	"scrambler": [1.7,5.5,.26,.81,.76,Color("#b2b1ad")],
}
const CAPACITY := 25
static var puff_mesh: QuadMesh

class Puff:
	var point: Vector3
	var velocity: Vector3
	var age: float = 0.0
	var life: float
	var size: float
	var tint: Color

var outlets: Array[Node3D] = []
var road_wheels: Array[Node3D] = []
var radius := .30
var puffs: Array[Puff] = []
var flow: Array
var plume: MultiMeshInstance3D
var accumulator := 0.0
var dust_accumulator := 0.0
var next_outlet := 0
var next_wheel := 0
var rng := RandomNumberGenerator.new()

func setup(id: String, model: Node3D, rear: Array[Node3D], wheel_radius: float) -> void:
	flow = EXHAUST[id]
	radius = wheel_radius
	road_wheels = rear
	for outlet in model.find_children("*_Exhaust*","Node3D",true,false):
		outlets.append(outlet)
	rng.seed = id.hash()

func _ready() -> void:
	set_process(not puffs.is_empty())

func step_exhaust(delta: float, speed: float, pedal: float, braking: bool, dirt: bool, on_ground: bool) -> void:
	if outlets.is_empty():
		return
	var load := absf(pedal) * (0.25 if braking else 1.0)
	accumulator += delta * (float(flow[Fume.IDLE]) + float(flow[Fume.LOAD])*load*load)
	if accumulator>=1.0:
		accumulator -= 1.0
		var outlet := outlets[next_outlet]
		next_outlet = (next_outlet+1)%outlets.size()
		var tint: Color = flow[Fume.TINT]
		tint.a = float(flow[Fume.OPACITY])*(.62+load*.38)
		# Spawn in the world so the trail stays behind when the vehicle turns.
		var speed_of_jet := .54+load*.79+absf(speed)*.043
		var jet := -outlet.global_basis.z*speed_of_jet
		var carried := global_basis.z*speed*.67
		emit_puff(outlet.global_position+jet*.038,jet+carried+Vector3.UP*.34,float(flow[Fume.SIZE]),float(flow[Fume.LIFE]),tint)
	if dirt and on_ground and absf(speed)>3.4 and not road_wheels.is_empty():
		dust_accumulator += delta * clampf(absf(speed)-3.4,0.0,12.0)*.89
		if dust_accumulator>=1.0:
			dust_accumulator -= 1.0
			var wheel := road_wheels[next_wheel]
			next_wheel = (next_wheel+1)%road_wheels.size()
			emit_puff(wheel.global_position-Vector3.UP*(radius*.79),-global_basis.z*signf(speed)*.58+Vector3.UP*.14,
				1.40,.64,Color(.69,.58,.44,.28))
	else:
		dust_accumulator = 0.0

func emit_puff(point: Vector3, direction: Vector3, size: float, lifetime: float, tint: Color) -> void:
	if plume==null:
		create_plume()
	var puff := Puff.new()
	puff.point = point
	puff.velocity = direction+Vector3(rng.randf_range(-.14,.14),rng.randf_range(-.09,.10),rng.randf_range(-.12,.12))
	puff.size = size*rng.randf_range(.80,1.22)
	puff.life = lifetime*rng.randf_range(.84,1.10)
	puff.tint = tint
	if puffs.size()==CAPACITY:
		puffs.pop_front()
	puffs.append(puff)
	set_process(true)

func _process(delta: float) -> void:
	for i in range(puffs.size()-1,-1,-1):
		var puff := puffs[i]
		puff.age += delta
		if puff.age>=puff.life:
			puffs.remove_at(i)
			continue
		puff.point += puff.velocity*delta
		puff.velocity = puff.velocity.move_toward(Vector3.UP*.36,delta*1.35)
	var instances := plume.multimesh
	for i in puffs.size():
		var puff := puffs[i]
		var phase := puff.age/puff.life
		var size := puff.size*lerpf(.105,.74,phase)
		var tint := puff.tint
		tint.a *= smoothstep(0.0,.14,phase)*(1.0-smoothstep(.22,1.0,phase))
		instances.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*size),puff.point))
		instances.set_instance_color(i,tint)
	instances.visible_instance_count = puffs.size()
	if puffs.is_empty():
		set_process(false)

func create_plume() -> void:
	if puff_mesh==null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0,.26,.56,.81,1.0])
		ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.84),Color(1,1,1,.42),
			Color(1,1,1,.11),Color(1,1,1,0)])
		var texture := GradientTexture2D.new()
		texture.width = 64
		texture.height = 64
		texture.gradient = ramp
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(.5,.5)
		texture.fill_to = Vector2(1,.5)
		var skin := StandardMaterial3D.new()
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skin.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		skin.vertex_color_use_as_albedo = true
		skin.albedo_texture = texture
		puff_mesh = QuadMesh.new()
		puff_mesh.size = Vector2.ONE
		puff_mesh.material = skin
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = puff_mesh
	instances.instance_count = CAPACITY
	instances.visible_instance_count = 0
	plume = MultiMeshInstance3D.new()
	plume.multimesh = instances
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plume)
	plume.top_level = true
	plume.global_transform = Transform3D.IDENTITY
