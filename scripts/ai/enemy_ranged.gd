class_name EnemyRanged
extends RefCounted

const Flight := preload("res://scripts/prologue/task_force_projectile.gd")
const TASK_PISTOL: PackedScene = preload("res://assets/characters/task_force_pistol.glb")

var weapon: Node3D
var warning: Label3D
var actor: CharacterBody3D
var world: EnemyWorld
var motion: MotionGraph
var profile: EnemyProfile
var ammo := 0
var drawn := false
var lost := false
var shots := 0
var reloads := 0
var hand := 0
var ray := PhysicsRayQueryParameters3D.new()

func setup(owner: CharacterBody3D, environment: EnemyWorld, graph: MotionGraph, data: EnemyProfile) -> void:
	actor = owner
	world = environment
	motion = graph
	profile = data
	ammo = data.magazine
	if not data.armed:
		return
	var model := TASK_PISTOL if data.is_task_force() else preload("res://assets/characters/arcade_blaster.glb")
	weapon = model.instantiate() as Node3D
	weapon.name = "TaskForcePistol" if data.is_task_force() else "ArcadeBlaster"
	actor.add_child(weapon)
	weapon.hide()
	if data.is_task_force():
		warning = Label3D.new()
		warning.name = "ShotWarning"
		warning.text = "!"
		warning.font_size = 56
		warning.outline_size = 12
		warning.modulate = Color("#ffc477")
		warning.outline_modulate = Color("#32201b")
		warning.pixel_size = .006
		warning.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		warning.position.y = 2.03 * data.size
		warning.hide()
		actor.add_child(warning)
	hand = graph.skeleton.find_bone(&"Hand_R")
	ray.collision_mask = 1 | 4 | 16
	ray.collide_with_areas = true

func exclude_self(areas: Array[Area3D]) -> void:
	var exclude: Array[RID] = [actor.get_rid()]
	for area in areas:
		exclude.append(area.get_rid())
	ray.exclude = exclude

func sync(show := true) -> void:
	if not is_instance_valid(weapon):
		return
	weapon.visible = show and drawn and not lost and world.weapons_enabled
	if weapon.visible:
		var rig := motion.skeleton
		var grasp := rig.global_transform*rig.get_bone_global_pose(hand)
		var forward := grasp.basis.y.normalized()
		var up := Vector3.UP if absf(forward.dot(Vector3.UP))<.96 else actor.global_basis.z
		weapon.global_transform = Transform3D(Basis.looking_at(forward,up,true),grasp.origin+forward*.064)

func match_wrist(point: Vector3, influence: float) -> void:
	if not drawn or lost or not is_instance_valid(weapon):
		return
	var rig := motion.skeleton
	var local_point := rig.to_local(point)
	var wrist := rig.get_bone_global_pose(hand)
	motion.pose.align_axis(hand,local_point-wrist.origin,influence)

func warn(active: bool) -> void:
	if warning != null:
		warning.visible = active

func reload() -> void:
	ammo = profile.magazine
	reloads += 1

func pulse(target: CharacterBody3D, reaction: float, provoked: bool) -> bool:
	if not drawn or lost or ammo==0 or not world.weapons_enabled or not is_instance_valid(target):
		return false
	sync()
	var muzzle_z := .26 if profile.is_task_force() else .25
	var from := weapon.to_global(Vector3(0,.055,muzzle_z))
	var center := target.global_position+Vector3.UP*1.10
	if from.distance_to(center)>profile.range_m+0.38 or not world.clear_sight(from,center):
		return false
	ammo -= 1
	shots += 1
	var spread := (.21+reaction*.12)*(1.0-profile.accuracy)
	var direction := (center-from).normalized().rotated(Vector3.UP,sin(float(shots*83+actor.get_instance_id()%71))*spread)
	if profile.is_task_force() and world.physical_task_force_shots:
		var shot := Flight.new()
		shot.launch(world,actor,target,from,direction,profile.range_m+0.38,ray.exclude,provoked)
		world.sound(&"shot",from,12.0,actor)
		world.fired.emit(from,from,false)
		return true
	ray.from = from
	ray.to = from+direction*profile.range_m
	var collision := actor.get_world_3d().direct_space_state.intersect_ray(ray)
	var end := ray.to
	var valid_hit := false
	if not collision.is_empty():
		end = collision.position
		if collision.collider is Area3D:
			var area: Area3D = collision.collider
			var struck := area.get_meta(&"damageable",null) as CharacterBody3D
			if is_instance_valid(struck) and (world.opposed(actor,struck) or (struck==target and provoked)):
				valid_hit = struck.receive_hit(13.0,direction*2.85+Vector3.UP*.13,end,world.next_event(),area.name,&"pulse",actor)
	world.sound(&"shot",from,12.0,actor)
	world.fired.emit(from,end,valid_hit)
	return true

func drop(vector: Vector3) -> void:
	if not drawn or lost or not is_instance_valid(weapon):
		return
	lost = true
	drawn = false
	weapon.hide()
	world.sound(&"drop",weapon.global_position,4.0,actor)
	if world.dropped.size()>=5:
		return
	var object := RigidBody3D.new()
	object.name = "DroppedArcadeBlaster"
	object.collision_layer = 0
	object.collision_mask = 1
	object.mass = .45
	object.linear_damp = 1.8
	object.angular_damp = 2.4
	var collider := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(.14,.20,.31)
	collider.shape = hull
	object.add_child(collider)
	var visual := weapon.duplicate() as Node3D
	visual.transform = Transform3D.IDENTITY
	visual.show()
	object.add_child(visual)
	world.add_child(object)
	object.global_transform = weapon.global_transform
	object.linear_velocity = (vector*.28+Vector3.UP*.58).limit_length(2.1)
	object.angular_velocity = Vector3(1.7,-.9,1.3)
	object.set_meta(&"dropped_at",world.simulation_time)
	world.dropped.append(object)
