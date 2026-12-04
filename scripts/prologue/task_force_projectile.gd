extends Node3D
## A Task Force shot in the prologue owns its flight and impact independently.

const SPEED := 25.0
const FOCUS_SPEED := 3.1

var world: EnemyWorld
var shooter: CharacterBody3D
var intended: CharacterBody3D
var provoked := false
var direction: Vector3
var range_left := 0.0
var flown := 0.0
var sight := PhysicsRayQueryParameters3D.new()
var wake := MeshInstance3D.new()
var body := MeshInstance3D.new()

func launch(environment: EnemyWorld, source: CharacterBody3D, target: CharacterBody3D,
		origin: Vector3, heading: Vector3, reach: float, exclusions: Array[RID], hostile: bool) -> void:
	world = environment
	shooter = source
	intended = target
	provoked = hostile
	direction = heading
	range_left = reach
	sight.collision_mask = 1 | 4 | 16
	sight.collide_with_areas = true
	sight.hit_from_inside = true
	sight.exclude = exclusions
	world.add_child(self)
	add_to_group(&"task_force_projectiles")
	global_position = origin
	look_at(origin+direction)
	var round_mesh := CapsuleMesh.new()
	round_mesh.radius = .025
	round_mesh.height = .17
	round_mesh.radial_segments = 8
	round_mesh.rings = 2
	body.mesh = round_mesh
	body.rotation.x = PI*.5
	style(body,Color("#fff6c1"))
	var streak := BoxMesh.new()
	streak.size = Vector3(.031,.031,1.0)
	wake.mesh = streak
	style(wake,Color("#ffb85b"))

func style(instance: MeshInstance3D,color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func _physics_process(delta: float) -> void:
	var focus := world.actor_time_scale < .99
	var speed := FOCUS_SPEED if focus else SPEED
	var travel := minf(speed*delta,range_left)
	sight.from = global_position
	sight.to = sight.from+direction*travel
	var hit := world.get_world_3d().direct_space_state.intersect_ray(sight)
	if not hit.is_empty():
		impact(hit)
		queue_free()
		return
	global_position = sight.to
	range_left -= travel
	flown += travel
	body.scale = Vector3.ONE*(1.55 if focus else 1.0)
	var length := minf(flown,1.25 if focus else .32)
	wake.scale = Vector3(1.0 if focus else .60,1.0 if focus else .60,maxf(length,.001))
	wake.position.z = length*.5
	if range_left<=.001:
		queue_free()

func impact(hit: Dictionary) -> void:
	var area := hit.collider as Area3D
	if not area or not is_instance_valid(shooter):
		return
	var struck := area.get_meta(&"damageable",null) as CharacterBody3D
	if is_instance_valid(struck) and (world.opposed(shooter,struck) or (struck==intended and provoked)):
		struck.receive_hit(13.0,direction*2.85+Vector3.UP*.13,hit.position,world.next_event(),area.name,&"pulse",shooter)
