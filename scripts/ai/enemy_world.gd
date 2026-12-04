class_name EnemyWorld
extends Node3D

signal fired(from: Vector3, to: Vector3, contact: bool)
signal impacted(point: Vector3, strength: float)
const FACTIONS := [&"player",&"neutral",&"hostile",&"guard",&"civilian",&"task_force",&"red",&"blue"]
var relations := {
	&"player": {&"hostile":-1,&"task_force":-1},
	&"task_force": {&"player":-1},
	&"hostile": {&"player":-1,&"guard":-1,&"civilian":-1},
	&"guard": {&"hostile":-1},
	&"civilian": {&"hostile":-1},
	&"red": {&"blue":-1},
	&"blue": {&"red":-1},
}
var coordinator := CombatCoordinator.new()
var hero: CharacterBody3D
var enemies: Array[CharacterBody3D] = []
var profiles := {}
var noises: Array[Dictionary] = []
var sound_id := 0
var event_id := 1000000
var simulation_time := 0.0
var actor_time_scale := 1.0
var physical_task_force_shots := false
var region: NavigationRegion3D
var navigation_ready := false
var playable_bounds := Rect2(-23.4,-23.4,46.8,46.8)
var enabled := true
var navigation_only := false
var attacks_enabled := true
var weapons_enabled := true
var fear_enabled := true
var variation_enabled := true
var difficulty := 2
var dropped: Array[RigidBody3D] = []
var inspected: CharacterBody3D
var ray := PhysicsRayQueryParameters3D.new()

func setup(player: CharacterBody3D, arena: Node3D) -> void:
	hero = player
	ray.collision_mask = 1
	ray.hit_from_inside = true
	for key in EnemyProfile.LIBRARY.data.profiles:
		profiles[StringName(key)] = EnemyProfile.make(StringName(key))
	make_navigation(arena)

func make_navigation(arena: Node3D) -> void:
	var keep_ground := arena.has_meta(&"ground_navigation_only")
	var async_bake := arena.has_meta(&"async_navigation_bake")
	var mesh := NavigationMesh.new()
	mesh.cell_size = .25
	mesh.cell_height = NavigationServer3D.map_get_cell_height(get_world_3d().navigation_map) if async_bake else .20
	mesh.agent_height = 1.60
	mesh.agent_radius = .50
	mesh.agent_max_climb = .40
	mesh.agent_max_slope = 42.0
	var source := NavigationMeshSourceGeometryData3D.new()
	var window: Rect2 = arena.get_meta(&"navigation_bake_bounds",Rect2())
	var ground_source: Callable = arena.get_meta(&"navigation_ground_source",Callable())
	if ground_source.is_valid():
		source.add_faces(ground_source.call(window),Transform3D.IDENTITY)
	for body in arena.find_children("*","StaticBody3D",true,false):
		if body is StaticBody3D and (body as StaticBody3D).collision_layer==1:
			for collider in body.get_children():
				if not collider is CollisionShape3D or not collider.shape is BoxShape3D:
					continue
				var local: Vector3 = arena.to_local(collider.global_position)
				if window.has_area() and not window.has_point(Vector2(local.x,local.z)):
					continue
				var block := BoxMesh.new()
				block.size = (collider.shape as BoxShape3D).size
				source.add_mesh_array(block.get_mesh_arrays(),global_transform.affine_inverse()*collider.global_transform)
	if async_bake:
		NavigationServer3D.bake_from_source_geometry_data_async(mesh,source,finish_navigation.bind(mesh,keep_ground))
		return
	NavigationServer3D.bake_from_source_geometry_data(mesh,source)
	finish_navigation(mesh,keep_ground)

func finish_navigation(mesh: NavigationMesh,keep_ground: bool) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if keep_ground:
		var vertices := mesh.get_vertices()
		var floor_polygons: Array[PackedInt32Array] = []
		for index in mesh.get_polygon_count():
			var polygon := mesh.get_polygon(index)
			var highest := -INF
			for vertex in polygon:
				highest = maxf(highest,vertices[vertex].y)
			if highest <= mesh.cell_height*2.0:
				floor_polygons.append(polygon)
		mesh.clear_polygons()
		for polygon in floor_polygons:
			mesh.add_polygon(polygon)
	region = NavigationRegion3D.new()
	region.name = "WalkableGround"
	region.navigation_mesh = mesh
	add_child(region)
	navigation_ready = mesh.get_polygon_count()>0

func _physics_process(delta: float) -> void:
	simulation_time += delta
	while not noises.is_empty() and simulation_time-float(noises[0].at)>2.7:
		noises.pop_front()
	for i in range(dropped.size()-1,-1,-1):
		var object := dropped[i]
		if not is_instance_valid(object) or simulation_time-float(object.get_meta(&"dropped_at"))>11:
			if is_instance_valid(object):
				object.queue_free()
			dropped.remove_at(i)

func character_faction(actor: CharacterBody3D) -> StringName:
	return actor.get_meta(&"faction",&"neutral")

func relation(a: StringName, b: StringName) -> int:
	if a==b:
		return 1
	return int(relations.get(a,{}).get(b,0))

func opposed(a: CharacterBody3D, b: CharacterBody3D) -> bool:
	return is_instance_valid(b) and a!=b and relation(character_faction(a),character_faction(b))<0

func sound(kind: StringName, point: Vector3, radius: float, actor: CharacterBody3D = null) -> void:
	sound_id += 1
	noises.append({"id":sound_id,"kind":kind,"point":point,"radius":radius,"source":actor,"at":simulation_time})
	if noises.size()>48:
		noises.pop_front()

func clear_sight(from: Vector3, to: Vector3) -> bool:
	ray.from = from
	ray.to = to
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var map := get_world_3d().navigation_map
	if not navigation_ready or NavigationServer3D.map_get_iteration_id(map)==0:
		return PackedVector3Array([from,to]) if clear_sight(from+Vector3.UP*.65,to+Vector3.UP*.65) else PackedVector3Array()
	return NavigationServer3D.map_get_path(map,from,to,true)

func constrain(point: Vector3) -> Vector3:
	var border := playable_bounds.grow(-.56)
	return Vector3(clampf(point.x,border.position.x,border.end.x),point.y,
		clampf(point.z,border.position.y,border.end.y))

func next_event() -> int:
	event_id += 1
	return event_id

func remove(actor: CharacterBody3D) -> void:
	enemies.erase(actor)
	coordinator.release(actor,true)

func reset_events() -> void:
	noises.clear()
	for child in get_children():
		if child.is_in_group(&"task_force_projectiles"):
			child.set_physics_process(false)
			child.queue_free()
	for object in dropped:
		if is_instance_valid(object):
			object.queue_free()
	dropped.clear()

func ragdoll_budget() -> bool:
	var active := 0
	for actor in enemies:
		if actor.ragdoll.running and active<12:
			active += 1
	return active<12
