extends Node3D

signal parked_vehicle_added(car: SandboxVehicle)

const ParkedSlots := preload("res://scripts/vehicles/parked_slots.gd")

const CountyLayout := preload("res://scripts/island/outskirts_layout.gd")
const Paint := preload("res://scripts/vehicles/fleet_paint.gd")
const Catalog := preload("res://scripts/vehicles/fleet_catalog.gd")
const Models := preload("res://assets/vehicles/geometry.gd")
const Surfaces := preload("res://scripts/vehicles/road_surface.gd")
const SeatTransfer := preload("res://scripts/vehicles/seat_transfer.gd")
# Keep the original story/test roster and its indexes stable. The same
# manager owns both rosters; nearest/boarding see all live vehicles.
var cars: Array[SandboxVehicle] = []
var parking_cars: Array[SandboxVehicle] = []
var parking_queue: Array[Dictionary] = []
var parking_fit := ParkedSlots.new()
var mobile_parking := false
var parking_paused := 1
var walking_collision_mask := 1 | 2
var active: SandboxVehicle
var nearby: SandboxVehicle
var hero: SandboxHero
var camera: OrbitCamera
var controls: SandboxInput
var hud: SandboxHUD
var follow_distance := 4.15
var on_foot_height := 1.13
var surface_map := Surfaces.new()
var distance_refresh := 0.0
var message_time := 0.0
var message := ""
var transfer: SeatTransfer

func install(town_map: Node3D, player: SandboxHero, view: OrbitCamera, scope: SandboxHUD, input: SandboxInput) -> void:
	var placements: Array[Vector4] = []
	for index in Catalog.ENTRIES.size():
		var point := Catalog.world_position(index,town_map.district)
		placements.append(Vector4(point.x,point.y,point.z,Catalog.ENTRIES[index][4]))
	surface_map.setup(town_map)
	install_at(placements,player,view,scope,input,true)

func install_at(placements: Array[Vector4], player: SandboxHero, view: OrbitCamera, scope: SandboxHUD, input: SandboxInput, hometown_paint := false, combined_parking := false) -> void:
	hero = player
	camera = view
	hud = scope
	controls = input
	follow_distance = camera.distance
	on_foot_height = camera.target_height
	for index in placements.size():
		var catalog_index := index%Catalog.ENTRIES.size()
		var entry: Array = Catalog.ENTRIES[catalog_index]
		var placement := placements[index]
		var car := SandboxVehicle.new()
		car.build(entry,Models.SIZES[entry[0]],surface_map,input)
		var local_parking := hometown_paint or (combined_parking and index>=Catalog.ENTRIES.size())
		var palette_position := placement
		if combined_parking and local_parking:
			var county_origin := CountyLayout.ORIGIN
			palette_position -= Vector4(county_origin.x,county_origin.y,county_origin.z,0)
		var variant := Paint.variant_for(catalog_index,palette_position,local_parking) if placements.size()>1 else 0
		car.set_meta(&"county_parking",local_parking)
		car.set_meta(&"paint_variant",variant)
		car.set_meta(&"paint_surfaces",Paint.apply(car.visual,car.vehicle_id,variant))
		car.park_at(Vector3(placement.x,placement.y+.021,placement.z),placement.w)
		add_child(car)
		cars.append(car)
	process_physics_priority = 2

func register_parked_slots(slots: Array[Dictionary], mobile: bool) -> void:
	parking_queue=slots
	mobile_parking=mobile
	parking_fit.occupied.clear()
	for car: SandboxVehicle in cars:
		var point:=car.global_position
		parking_fit.occupied.append(Vector2(point.x,point.z))

func load_parked_slots() -> void:
	if parking_queue.is_empty():
		return
	if parking_paused>0:
		parking_paused-=1 # The collision world is committed after the first physics tick.
		return
	var space:=get_world_3d().direct_space_state
	for _slot in 5 if mobile_parking else 9:
		if parking_queue.is_empty():
			break
		var slot: Dictionary=parking_queue.pop_front()
		var parking:=parking_fit.fit(space,slot)
		if parking.is_empty():
			continue
		var index: int=parking.index
		var entry: Array=Catalog.ENTRIES[index]
		var car:=SandboxVehicle.new()
		car.static_when_parked=true
		car.build(entry,Models.SIZES[entry[0]],surface_map,controls)
		car.name="Parked_%s_%02d" % [entry[0],parking_cars.size()+1]
		car.set_meta(&"parking_lot",parking.lot)
		car.set_meta(&"paint_variant",parking.variant)
		car.set_meta(&"paint_surfaces",Paint.apply(car.visual,car.vehicle_id,parking.variant))
		for part: MeshInstance3D in car.visual.find_children("*","MeshInstance3D",true,false):
			if part.visibility_range_end<=0.0:
				part.visibility_range_end=155.0 if mobile_parking else 280.0
		car.park_at(parking.point,parking.yaw)
		add_child(car)
		parking_cars.append(car)
		parked_vehicle_added.emit(car)

func _physics_process(delta: float) -> void:
	load_parked_slots()
	if transfer:
		controls.take(&"vehicle")
		controls.take(&"horn")
		discard_foot_actions()
		if transfer.into_car and (hero.health<=0.0 or not clear_entry(transfer.car,transfer.standing,transfer.side)):
			var blocked := transfer
			transfer = null
			restore_blocked_entry(blocked)
			return
		if transfer.advance(delta):
			var completed := transfer
			transfer = null
			finish_transfer(completed)
		return
	if active:
		hero.global_position = active.global_position
		hero.rotation.y = active.rotation.y
		discard_foot_actions()
	else:
		controls.take(&"horn")
	distance_refresh -= delta
	message_time -= delta
	if distance_refresh<=0.0:
		distance_refresh = .075
		nearby = nearest_car() if active==null else null
	refresh_hud()
	if controls.take(&"vehicle") and not controls.blocked:
		if active:
			try_leave()
		else:
			var choice := nearest_car()
			if choice:
				start_transfer(choice,hero.global_position,true)

func finish_transfer(completed: SeatTransfer) -> void:
	if completed.into_car:
		if hero.health>0.0 and clear_entry(completed.car,completed.standing,completed.side):
			enter(completed.car)
		else:
			restore_blocked_entry(completed)
		return
	# Do not finish at a different door than the visible exit animation.
	var landing := safe_exit(completed.standing)
	if landing.is_finite():
		leave_to(landing)
		return
	active = null
	enter(completed.car)
	warn("Non c’è spazio per scendere")

func restore_blocked_entry(completed: SeatTransfer) -> void:
	# Restore the same standing position, never route through the other door.
	hero.global_position = completed.standing
	hero.rotation.y = completed.stand_heading
	hero.graph.pose.restore_base()
	hero.collision_layer = 2
	hero.collision_mask = walking_collision_mask
	hero.set_physics_process(true)
	hero.set_camera_visibility(true)
	camera.collision.exclude.clear()
	nearby = null
	warn("Passaggio per la portiera bloccato")
	refresh_hud()

func discard_foot_actions() -> void:
	for action in [&"jump",&"claws",&"attack",&"heavy"]:
		controls.take(action)

func start_transfer(car: SandboxVehicle, point: Vector3, boarding: bool) -> void:
	transfer = SeatTransfer.new()
	if not boarding:
		car.stop()
		hero.show()
	hero.set_physics_process(false)
	hero.collision_layer = 0
	hero.collision_mask = 0
	hero.combat.clear_intent()
	hero.set_camera_visibility(true)
	hud.release_all()
	camera.target = hero
	camera.follow_heading = false
	camera.collision.exclude = [car.get_rid()]
	transfer.setup(hero,car,point,boarding)
	refresh_hud()

func cancel_transfer() -> void:
	if not transfer:
		return
	transfer = null
	hero.graph.pose.restore_base()
	hero.collision_layer = 2
	hero.collision_mask = walking_collision_mask
	hero.set_physics_process(true)
	hero.show()
	camera.collision.exclude.clear()
	refresh_hud()


func nearest_car() -> SandboxVehicle:
	if hero.health<=0.0:
		return null
	var choice: SandboxVehicle
	var closest := 1.65
	for car in cars+parking_cars:
		if hero.global_position.distance_squared_to(car.global_position)>16.0:
			continue
		for side in [-1,1]:
			var door := car.to_global(Vector3(side*(car.span.x*.5+.16),0,.22))
			var distance := hero.global_position.distance_to(door)
			if distance>=closest:
				continue
			if clear_entry(car,hero.global_position,float(side)):
				choice = car
				closest = distance
	return choice

func clear_entry(car: SandboxVehicle,standing: Vector3,side: float) -> bool:
	var door := car.to_global(Vector3(side*(car.span.x*.5+.16),0,.22))
	var space := get_world_3d().direct_space_state
	# The chest ray alone misses a waist-high rail or sill. A normal curb
	# is still low enough to step over without blocking the door prompt.
	for height in [.38,.85]:
		var lift := Vector3.UP*float(height)
		var ray := PhysicsRayQueryParameters3D.create(standing+lift,door+lift,1,[hero.get_rid(),car.get_rid()])
		ray.hit_from_inside = true
		if not space.intersect_ray(ray).is_empty():
			return false
	return true

func enter(car: SandboxVehicle) -> void:
	if active or (not cars.has(car) and not parking_cars.has(car)):
		return
	hero.graph.pose.restore_base()
	active = car
	active.sit()
	hero.set_physics_process(false)
	hero.collision_layer = 0
	hero.collision_mask = 0
	hero.hide()
	hero.combat.clear_intent()
	hud.release_all()
	camera.target = active
	camera.follow_heading = true
	camera.collision.exclude = [car.get_rid()]
	camera.yaw = car.rotation.y
	camera.distance = 4.25 if car.is_bike else 5.2+car.span.z*.24
	camera.target_height = 1.02 if car.is_bike else maxf(1.0,car.span.y*.71)
	camera.pitch = -.23
	refresh_hud()

func try_leave() -> bool:
	if active and absf(active.speed)>1.85:
		warn("Rallenta per scendere")
		return false
	var landing := safe_exit()
	if not landing.is_finite():
		warn("Non c’è spazio per scendere")
		return false
	start_transfer(active,landing,false)
	return true

func safe_exit(preferred: Vector3 = Vector3.INF) -> Vector3:
	if not active:
		return Vector3.INF
	var car := active
	var lateral := car.span.x*.5+.66
	var rear := car.span.z*.5+.68
	var world := get_world_3d().direct_space_state
	for offset in [Vector3(lateral,0,.24),Vector3(-lateral,0,.24),Vector3(lateral,0,-.8),
		Vector3(-lateral,0,-.8),Vector3(0,0,-rear),Vector3(0,0,rear)]:
		var spot: Vector3 = car.to_global(offset)
		var floor_ray := PhysicsRayQueryParameters3D.create(spot+Vector3.UP*1.1,spot-Vector3.UP*.7,1,[car.get_rid(),hero.get_rid()])
		var floor := world.intersect_ray(floor_ray)
		if floor.is_empty() or floor.normal.y<.76 or absf(floor.position.y-spot.y)>.45:
			continue
		var landing: Vector3 = floor.position+Vector3.UP*.028
		if preferred.is_finite() and landing.distance_squared_to(preferred)>.25*.25:
			continue
		var reach := PhysicsRayQueryParameters3D.create(car.global_position+Vector3.UP*.83,landing+Vector3.UP*.83,1,[car.get_rid(),hero.get_rid()])
		if not world.intersect_ray(reach).is_empty():
			continue
		var hull := CapsuleShape3D.new()
		hull.radius = .31
		hull.height = 1.69
		var check := PhysicsShapeQueryParameters3D.new()
		check.shape = hull
		check.transform.origin = landing+Vector3.UP*.86
		check.exclude = [hero.get_rid()]
		check.collision_mask = walking_collision_mask
		if world.intersect_shape(check,1).is_empty():
			return landing
	return Vector3.INF

func leave_to(point: Vector3) -> void:
	cancel_transfer()
	if not active:
		return
	active.stop()
	active = null
	hero.collision_layer = 2
	hero.collision_mask = walking_collision_mask
	hero.reset_at(point)
	hero.show()
	hero.set_physics_process(true)
	hud.release_all()
	camera.target = hero
	camera.follow_heading = false
	camera.collision.exclude.clear()
	camera.distance = follow_distance
	camera.target_height = on_foot_height
	refresh_hud()

func warn(text: String) -> void:
	message = text
	message_time = 1.65

func refresh_hud() -> void:
	var label := ""
	if transfer:
		hud.set_vehicle_ui("Salita in corso" if transfer.into_car else "Discesa in corso",false,false)
		return
	if message_time>0.0:
		label = message
	elif active:
		label = "%s   ·   %d km/h   ·   %s" % [active.display_name,roundi(absf(active.speed)*3.6),"STERRATO" if active.dirt else "ASFALTO"]
	elif nearby:
		label = "%s   ·   %s" % [nearby.display_name,"E PER SALIRE" if controls.desktop else "SALI"]
	hud.set_vehicle_ui(label,active!=null,nearby!=null)

