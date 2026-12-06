extends RefCounted
## Signed wheel contacts on the steep freight road. The visual pose follows
## the actual road collider; the character body's handling stays unchanged.

var contact := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ZERO,1)
var support_hits := 0

func fit(car: SandboxVehicle, land: Node3D, others: Array[RID] = []) -> bool:
	if not is_instance_valid(car.visual) or car.wheel_mounts.size()!=4:
		return false
	var world := car.get_world_3d().direct_space_state
	var base := car.global_position
	var own_bearing := car.global_basis.orthonormalized()
	contact.exclude = others.duplicate()
	contact.exclude.append(car.get_rid())
	var elevations := PackedFloat32Array()
	var front := Vector2.ZERO
	var rear := Vector2.ZERO
	var right := Vector2.ZERO
	var left := Vector2.ZERO
	support_hits=0
	for w in car.wheel_mounts:
		var point := base+own_bearing*Vector3(w.x,0,w.z)
		var y := wheel_surface(world,land,point)
		elevations.append(y)
		var sample_pair := Vector2(y,1)
		if w.z>0.: front+=sample_pair
		else: rear+=sample_pair
		if w.x>0.: right+=sample_pair
		else: left+=sample_pair
	if support_hits<3 or minf(front.y,rear.y)<1. or minf(left.y,right.y)<1.:
		return false
	var axle := 0.1
	for mount in car.wheel_mounts: axle=maxf(axle,absf(mount.x)*2.0)
	var slope_z := clampf((front.x/front.y-rear.x/rear.y)/maxf(car.wheelbase,.3),-1.6,1.6)
	var slope_x := clampf((right.x/right.y-left.x/left.y)/axle,-1.6,1.6)
	var normal := Vector3(-slope_x,1.0,-slope_z).normalized()
	var along := Vector3(0,slope_z,1).normalized()
	var sideways := normal.cross(along).normalized()
	var grade := Basis(sideways,normal,along)
	var mean := 0.
	for y in elevations: mean+=y/4.
	car.visual.basis=grade
	car.visual.position.y=mean-base.y
	car.terrain_pose=Vector3(car.visual.rotation.x,car.visual.position.y,car.visual.rotation.z)
	car.parked_ground_pending=false
	# Recheck at the rotated tyre bottoms: wheel positions move sideways as the
	# vehicle rolls, so the first axle samples alone would leave visible gaps.
	for i in car.wheel_mounts.size():
		var wheel := car.wheels[i]
		var mount := car.wheel_mounts[i]
		wheel.position.y=mount.y
		var bottom := car.visual.to_global(mount-Vector3.UP*car.radius)
		var surface := wheel_surface(world,land,bottom)
		wheel.position.y=mount.y+clampf((surface-bottom.y+.012)/maxf(.40,grade.y.y),-.40,.40)
	return true

func wheel_surface(world: PhysicsDirectSpaceState3D, land: Node3D, point: Vector3) -> float:
	var q:=Vector2(point.x,point.z)
	var h:float=land.ground(q)
	# Heightfield triangles and the asphalt can be up to 11 cm apart.
	# Raycast around that band to reject the roof of a passing vehicle or a prop.
	contact.from=Vector3(point.x,h+.39,point.z)
	contact.to=Vector3(point.x,h-.32,point.z)
	var hit:=world.intersect_ray(contact)
	if not hit.is_empty():
		support_hits+=1
		return hit.position.y
	return h
