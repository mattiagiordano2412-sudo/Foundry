extends RefCounted
## Only installed on the unified map. Sites come from real bays and curated
## curb pockets; validate the living world, not just the generator's promises.

const Catalog := preload("res://scripts/vehicles/fleet_catalog.gd")
const Models := preload("res://assets/vehicles/geometry.gd")
var accepted := 0
var rejected := 0
var model_counts := {}
var lot_counts := {}
var occupied := PackedVector2Array()

func fit(space: PhysicsDirectSpaceState3D, slot: Dictionary) -> Dictionary:
	var p: Vector3=slot.position
	var yaw: float=slot.yaw
	var models: Array=slot.models
	var lot: String=slot.lot
	var ground:=surface(space,p,.94)
	if ground.is_empty() or absf(ground.position.y-p.y)>.39:
		rejected+=1
		return {}
	p.y=ground.position.y
	var point:=Vector2(p.x,p.z)
	for prior in occupied:
		if point.distance_squared_to(prior)<2.30*2.30:
			rejected+=1
			return {}
	var basis:=Basis(Vector3.UP,yaw)
	# Try the least-used models first, with a different tie-break at each lot.
	var order:=models.duplicate()
	var hash_offset:=posmod(lot.hash()+accepted*7919,21)
	order.sort_custom(func(a: int,b: int):
		var left := int(model_counts.get(a,0))*25+posmod(a*11+hash_offset,21)
		var right := int(model_counts.get(b,0))*25+posmod(b*11+hash_offset,21)
		return left<right)
	for index: int in order:
		var entry: Array=Catalog.ENTRIES[index]
		var dim: Dictionary=Models.SIZES[entry[0]]
		var size:=Vector3(dim.size[0],dim.size[1],dim.size[2])
		if size.x>float(slot.width)-.30 or not clear_slot(space,p,basis,size,bool(slot.curb)):
			continue
		var used:=int(model_counts.get(index,0))
		model_counts[index]=used+1
		lot_counts[lot]=int(lot_counts.get(lot,0))+1
		accepted+=1
		occupied.append(point)
		return {"point":p+Vector3.UP*.035,"yaw":yaw,"index":index,"variant":(used+index*3)%4,"lot":lot}
	rejected+=1
	return {}

func surface(space: PhysicsDirectSpaceState3D, p: Vector3, vertical: float) -> Dictionary:
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*vertical,p-Vector3.UP*vertical,1)
	var hit:=space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<.82:
		return {}
	return hit

func box_clear(space: PhysicsDirectSpaceState3D, point: Vector3, basis: Basis, size: Vector3) -> bool:
	var box:=BoxShape3D.new()
	box.size=size
	var check:=PhysicsShapeQueryParameters3D.new()
	check.shape=box
	check.transform=Transform3D(basis,point)
	check.margin=.015
	check.collision_mask=1
	return space.intersect_shape(check,1).is_empty()

func clear_slot(space: PhysicsDirectSpaceState3D,p: Vector3,basis: Basis,size: Vector3,curb: bool) -> bool:
	for side in [-1,1]:
		for end in [-1,1]:
			var sample:=p+basis*Vector3(float(side)*size.x*.37,0,float(end)*size.z*.34)
			var ground:=surface(space,sample,.42)
			if ground.is_empty() or absf(ground.position.y-p.y)>.18:
				return false
	var body:=Vector3(size.x+.13,maxf(size.y-.20,.90),size.z+.22)
	if not box_clear(space,p+Vector3.UP*(.24+body.y*.50),basis,body):
		return false
	var door_open:=false
	for side in [-1,1]:
		var place:=p+basis*Vector3(float(side)*(size.x*.50+.47),0,.20)
		var floor:=surface(space,place,.43)
		if floor.is_empty() or absf(floor.position.y-p.y)>.24:
			continue
		door_open=door_open or box_clear(space,floor.position+Vector3.UP*.92,basis,Vector3(.58,1.58,.65))
	if not door_open:
		return false
	# A usable car can get its full hull out of the bay. Curb spaces may
	# merge diagonally into the lane; regular bays must have a clear aisle.
	for sign_value in [-1.0,1.0]:
		var move:=Vector3(0,0,float(sign_value)*(size.z*.55+1.25))
		var candidates: Array[Vector3]=[move]
		if curb:
			candidates.append(move+Vector3(.96,0,0))
			candidates.append(move+Vector3(-.96,0,0))
		for target: Vector3 in candidates:
			var exit:=p+basis*target
			var floor:=surface(space,exit,.70)
			if floor.is_empty() or absf(floor.position.y-p.y)>.35:
				continue
			if box_clear(space,floor.position+Vector3.UP*(.28+body.y*.50),basis,body*.92):
				return true
	return false
