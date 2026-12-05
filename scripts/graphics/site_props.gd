extends Node3D
## Curated local groups. Position validated against the actual collision mesh,
## existing car hulls and roads. Props create no extra navigation blockers.

const MODELS := {
	&"produce":preload("res://assets/environment/district_props/produce_crate.glb"),
	&"stock":preload("res://assets/environment/district_props/stock_crate.glb"),
	&"tires":preload("res://assets/environment/district_props/tires.glb"),
	&"fuel":preload("res://assets/environment/district_props/fuel_can.glb"),
	&"ball":preload("res://assets/environment/district_props/basketball.glb"),
	&"seat":preload("res://assets/environment/district_props/harbor_bench.glb"),
	&"anchor":preload("res://assets/environment/district_props/anchor.glb"),
	&"bin":preload("res://assets/environment/district_props/trash_bin.glb"),
}
# Per piece: asset, target largest dimension in metres, yaw, offset from group.
const SITE := {
	19:[&"pine_fuel",Vector2(15.15,-22.20),[[&"fuel",.47,.31,Vector2(-.35,0)],[&"stock",.57,-.15,Vector2(.35,.68)],[&"bin",.66,.25,Vector2(-.59,1.08)]]],
	22:[&"hood_shops",Vector2(-73.6,-77.85),[[&"produce",.71,.15,Vector2(.50,0)],[&"produce",.63,-.44,Vector2(-.36,0)],[&"stock",.53,-.01,Vector2(-.81,.38)],[&"stock",.60,.14,Vector2(.17,.70)]]],
	23:[&"hood_court",Vector2(-80.30,-59.80),[[&"ball",.245,.1,Vector2(-.72,.05)],[&"seat",1.77,.0,Vector2(.58,-.38)],[&"bin",.64,.35,Vector2(1.94,-.35)]]],
	24:[&"hood_workshop",Vector2(-112.1,-77.40),[[&"tires",1.15,-.15,Vector2(.3,0)],[&"stock",.61,.14,Vector2(-.61,.20)],[&"fuel",.46,.65,Vector2(-.72,.87)]]],
	1:[&"metro_market",Vector2(-1411,-254.8),[[&"produce",.80,.44,Vector2(.33,-.60)],[&"produce",.66,-.41,Vector2(-.68,-.46)],[&"stock",.61,.34,Vector2(.78,.97)]]],
	2:[&"marina",Vector2(1224.0,1124.5),[[&"seat",1.80,.31,Vector2(.25,0)],[&"bin",.69,.55,Vector2(1.70,.22)],[&"anchor",1.50,-.38,Vector2(2.85,1.10)]]],
}
const ADJUST := [Vector2.ZERO,Vector2(.8,0),Vector2(-.8,0),Vector2(0,1.15),Vector2(0,-1.15),
	Vector2(1.85,0),Vector2(-1.85,0),Vector2(0,2.25),Vector2(0,-2.25),Vector2(1.9,2.1),
	Vector2(-1.9,2.1),Vector2(-1.9,-2.1),Vector2(1.9,-2.1),Vector2(0,3.8),Vector2(0,-3.8)]
var terrain: Node3D
var installed := {}
var checked := {}
var placed: Array[Dictionary] = []

func build_near(routes: RefCounted,ground: Node3D,origin: Vector3,wards: Array[Dictionary]) -> void:
	terrain = ground
	var here := Vector2(origin.x,origin.z)
	for ward in wards:
		var id: int = ward.key
		if checked.has(id) or not SITE.has(id) or here.distance_squared_to(SITE[id][1])>9500.0:
			continue
		checked[id] = true
		var site: Array = SITE[id]
		var count := 0
		for entry: Array in site[2]:
			count += int(place(routes,site,entry))
		installed[id] = count
		break

func model_bounds(root: Node3D) -> AABB:
	var total := AABB()
	var got := false
	for mesh: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:
			continue
		var relative := root.global_transform.affine_inverse()*mesh.global_transform
		var estimate := relative*mesh.get_aabb()
		total = total.merge(estimate) if got else estimate
		got = true
	return total

func place(routes: RefCounted,site: Array,entry: Array) -> bool:
	var asset: PackedScene = MODELS[entry[0]]
	var mount := Node3D.new()
	mount.name = "%s_%s_%02d" % [site[0],entry[0],placed.size()]
	add_child(mount)
	var model := asset.instantiate() as Node3D
	mount.add_child(model)
	var box := model_bounds(mount)
	if maxf(box.size.x,maxf(box.size.y,box.size.z))<.001:
		mount.queue_free()
		return false
	var factor := float(entry[1])/maxf(box.size.x,maxf(box.size.y,box.size.z))
	var yaw: float = entry[2]
	var radians := Basis(Vector3.UP,yaw)
	# Position the model's lowest point on the world rather than its authoring origin.
	model.scale *= factor
	model.position = -Vector3(box.get_center().x,box.position.y,box.get_center().z)*factor
	mount.rotation.y = yaw
	var half := Vector2(box.size.x,box.size.z)*factor*.5+Vector2.ONE*.11
	var height := maxf(.18,box.size.y*factor)
	var preferred: Vector2 = site[1]+entry[3]
	for shift: Vector2 in ADJUST:
		var p := preferred+shift
		# Keep the equipment alongside the south fence, not on the
		# painted playing surface; preserve the storefront door area.
		if site[0]==&"hood_court" and p.y>-59.45:
			continue
		if site[0]==&"hood_shops" and p.x>-72.45 and p.x<-69.75:
			continue
		var floor: Vector3 = routes.floor_at(p)
		if not floor.is_finite() or not legal_footprint(routes,p,floor.y,half,height,radians):
			continue
		if placed.any(func(it: Dictionary) -> bool: return it.position.distance_squared_to(floor)<pow(it.radius+maxf(half.x,half.y),2.0)):
			continue
		mount.global_position = floor+Vector3.UP*.047
		if entry[0]==&"anchor":
			# The anchor is an exhibit on a stone plinth, not loose debris.
			model.position.y += .156
			var base := BoxMesh.new()
			base.size = Vector3(half.x*2.15,.16,half.y*2.15)
			var stone := StandardMaterial3D.new()
			stone.albedo_color = Color("#626d73")
			stone.roughness = .89
			var pedestal := MeshInstance3D.new()
			pedestal.mesh = base
			pedestal.material_override = stone
			pedestal.position.y = .076
			pedestal.visibility_range_end = 48.0
			mount.add_child(pedestal)
		for child: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			child.visibility_range_end = 48.0
		placed.append({"position":floor,"kind":entry[0],"site":site[0],"radius":maxf(half.x,half.y),"footprint":half})
		return true
	mount.queue_free()
	return false

func legal_footprint(routes: RefCounted,point: Vector2,level: float,half: Vector2,height: float,rotation: Basis) -> bool:
	for corner: Vector2 in [Vector2.ZERO,Vector2(half.x,half.y),Vector2(-half.x,half.y),Vector2(half.x,-half.y),Vector2(-half.x,-half.y)]:
		var offset := rotation*Vector3(corner.x,0,corner.y)
		var p := point+Vector2(offset.x,offset.z)
		if on_road(terrain,p):
			return false
		var under: Vector3 = routes.floor_at(p,level)
		if not under.is_finite() or absf(under.y-level)>.12:
			return false
	var shape := BoxShape3D.new()
	shape.size = Vector3(half.x*2,height,half.y*2)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(rotation,Vector3(point.x,level+height*.5+.106,point.y))
	query.collision_mask = 1 | 2
	return routes.physics.intersect_shape(query,1).is_empty()

static func on_road(ground: Node3D,p: Vector2) -> bool:
	if ground.has_method("is_prop_road"):
		return ground.is_prop_road(p,.20)
	return ground.has_method("is_road_lane") and ground.is_road_lane(p,.23)
