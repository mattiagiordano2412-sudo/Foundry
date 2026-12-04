extends SceneTree

const STEP := 8.0
const MAX_GRADE := .47

func _initialize() -> void:
	call_deferred(&"measure")

func measure() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	await physics_frame
	var scene := current_scene
	var world: Node = scene.island
	var bounds: Rect2 = Rect2(-232,-184,432,352) if scene.legacy_layout else world.REGION_BOUNDS
	var grid := Vector2i(bounds.size/STEP)
	var n := grid.x*grid.y
	var open := PackedByteArray()
	var floor_height := PackedFloat32Array()
	open.resize(n)
	floor_height.resize(n)
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	ray.hit_from_inside = true
	var physics: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for z in grid.y:
		for x in grid.x:
			var p := bounds.position+Vector2(x,z)*STEP
			var h: float = world.ground(p)
			var water_level: float = world.SEA_LEVEL
			if scene.legacy_layout and ((p-world.POOL_CENTER)/world.POOL_RADII).length()<1.0:
				water_level = world.POND_HEIGHT
			elif not scene.legacy_layout:
				if ((p-world.UPPER_LAKE)/Vector2(103,77)).length()<1.0:
					water_level = 30.0
				if ((p-world.LOWER_LAKE)/Vector2(138,100)).length()<1.0:
					water_level = 3.0
			ray.from = Vector3(p.x,maxf(h+.72,water_level+.04),p.y)
			ray.to = Vector3(p.x,minf(h-.16,water_level-.22),p.y)
			if not scene.legacy_layout and absf(p.x-world.canal_x(p.y))<34.0 and p.y>20.0:
				ray.from.y = maxf(ray.from.y,2.1)
			var hit := physics.intersect_ray(ray)
			if not hit.is_empty() and not hit.normal.is_zero_approx() and hit.position.y>water_level+.12:
				var index := z*grid.x+x
				open[index] = 1
				floor_height[index] = hit.position.y
	var actor: Vector3 = scene.hero.global_position
	var seed := Vector2i(((Vector2(actor.x,actor.z)-bounds.position)/STEP).round())
	var found := -1
	for d in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP]:
		var probe: Vector2i = seed+d
		var cell := probe.y*grid.x+probe.x
		if open[cell]:
			found = cell
			break
	if found<0:
		printerr("No walkable sampled cell beside spawn")
		quit(1)
		return
	var pending := PackedInt32Array([found])
	open[found] = 0
	var head := 0
	while head<pending.size():
		var here := pending[head]
		var col := here%grid.x
		for there in [here-1 if col>0 else -1,here+1 if col<grid.x-1 else -1,here-grid.x,here+grid.x]:
			if there>=0 and there<n and open[there] and absf(floor_height[there]-floor_height[here])<=MAX_GRADE*STEP:
				open[there] = 0
				pending.append(there)
		head += 1
	var public_roads := 0.0
	for route: PackedVector2Array in world.road_segments:
		for i in range(1,route.size()):
			public_roads += route[i-1].distance_to(route[i])
	print("Connected terrain, %.1f m lattice: %d cells, %.4f km²; road centrelines %.3f km" % [
		STEP,head,head*STEP*STEP/1000000.0,public_roads/1000.0])
	quit()
