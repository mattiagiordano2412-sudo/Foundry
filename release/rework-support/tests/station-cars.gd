extends SceneTree
const Progress := preload("res://scripts/story/prologue_progress.gd")
func _initialize() -> void: run.call_deferred()
func pair(a: Vector3,b: Vector3) -> float: return a.distance_to(b)
func run() -> void:
	if Progress.unlock_island() != OK:
		quit(1)
		return
	var world: Node = load(Progress.WORLD).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for k in 6:
		await physics_frame
	var chapter: Node3D = world.chapter
	if not is_instance_valid(chapter):
		quit(2)
		return
	var origin: Vector3 = chapter.arrival.global_position
	print("STATION arrival=",origin," boarding=",chapter.platform.boarding_position()," motel=",chapter.motel)
	for k in 330:
		await physics_frame
	for i in world.fleet.cars.size():
		var car: Node3D = world.fleet.cars[i]
		var point := car.global_position
		if point.distance_to(origin) < 70.0:
			print("STATION CAR fleet_index=",i," catalogs=",car.vehicle_id," ",car.name," pos=",point," yaw=",car.rotation.y," paint=",car.get_meta(&"paint_variant",-1))
	for car: Node3D in world.fleet.parking_cars:
		var point := car.global_position
		if point.distance_to(origin) < 70.0:
			print("STATION CAR lot=",car.get_meta(&"parking_lot",&"")," catalogs=",car.vehicle_id," ",car.name," pos=",point," yaw=",car.rotation.y," paint=",car.get_meta(&"paint_variant",-1))
	quit(0)
