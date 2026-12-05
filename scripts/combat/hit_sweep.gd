class_name HitSweep
extends RefCounted

const WORLD := 1
const HURTBOX := 4
const CIVILIAN_HURTBOX := 64
const NORMAL_HIT_QUERY := 16
const PACKED_HIT_QUERY := 96
var shape := CapsuleShape3D.new()
var sphere := SphereShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()
var wall_query := PhysicsShapeQueryParameters3D.new()
var attachment_ray := PhysicsRayQueryParameters3D.new()

func _init() -> void:
	query.shape = shape
	query.collision_mask = HURTBOX
	query.collide_with_areas = true
	query.collide_with_bodies = false
	wall_query.shape = sphere
	wall_query.collision_mask = WORLD
	attachment_ray.collision_mask = WORLD

func strike(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, radius: float, attachment := Vector3.INF) -> Dictionary:
	# A fast windup may cross a wall before the active window opens. Check
	# that the first sample is reachable from the body before sweeping it.
	if attachment.is_finite():
		attachment_ray.from = attachment
		attachment_ray.to = from
		var occlusion := space.intersect_ray(attachment_ray)
		if not occlusion.is_empty():
			return {"wall":true,"stop":0.0,"endpoint":occlusion.position,"origin":from,"areas":[]}
	sphere.radius = radius
	wall_query.transform.origin = from
	wall_query.motion = to-from
	var ends := space.cast_motion(wall_query)
	wall_query.motion = Vector3.ZERO
	var trapped := not space.intersect_shape(wall_query,1).is_empty()
	var stop := 0.0 if trapped else (ends[0] if ends.size()>0 else 1.0)
	var endpoint := from.lerp(to,stop)
	var areas: Array[Dictionary] = []
	if not trapped:
		var segment := endpoint-from
		var orientation := Basis.IDENTITY
		if segment.length_squared()>.000001:
			orientation = Basis(Quaternion(Vector3.UP,segment.normalized()))
		shape.radius = radius
		shape.height = maxf(radius*2,segment.length()+radius*2)
		query.transform = Transform3D(orientation,(from+endpoint)*.5)
		var nearby := space.intersect_shape(query,NORMAL_HIT_QUERY)
		# Physics returns candidates in no useful contact order. In a crowd,
		# expand only saturated queries so a closer enemy isn't discarded.
		if nearby.size()==NORMAL_HIT_QUERY:
			nearby = space.intersect_shape(query,PACKED_HIT_QUERY)
		for result in nearby:
			var area: Area3D = result.collider
			var shape_node := area.get_child(0) as CollisionShape3D
			var capsule := shape_node.shape as CapsuleShape3D
			var axis := shape_node.global_basis.y.normalized()
			var half := maxf(0.0,capsule.height*.5-capsule.radius)
			var center := shape_node.global_position
			var relative := from-center
			var fraction := capsule_entry(relative,segment,axis,half,capsule.radius+radius)
			if fraction>1.0:
				continue
			var entry := relative+segment*fraction
			var nearest := axis*clampf(entry.dot(axis),-half,half)
			var normal := (entry-nearest).normalized()
			if normal.is_zero_approx():
				normal = -segment.normalized()
			var point := center+nearest+normal*capsule.radius
			areas.append({"collider":area,"time":fraction*stop,"point":point})
	return {"wall":stop<.999,"stop":stop,"endpoint":endpoint,"origin":from,"areas":areas}


static func capsule_entry(origin: Vector3, motion: Vector3, axis: Vector3, half: float, radius: float) -> float:
	var height := origin.dot(axis)
	var nearest := axis*clampf(height,-half,half)
	if origin.distance_squared_to(nearest)<=radius*radius:
		return 0.0
	var vertical := motion.dot(axis)
	var side := origin-axis*height
	var travel := motion-axis*vertical
	var cylinder := sphere_entry(side,travel,radius)
	if cylinder<=1.0 and absf(height+vertical*cylinder)<=half:
		return cylinder
	return minf(sphere_entry(origin-axis*half,motion,radius),sphere_entry(origin+axis*half,motion,radius))

static func sphere_entry(origin: Vector3, motion: Vector3, radius: float) -> float:
	var a := motion.length_squared()
	var b := origin.dot(motion)
	var c := origin.length_squared()-radius*radius
	var discriminant := b*b-a*c
	if a<.0000000001 or discriminant<0.0:
		return INF
	var entry := (-b-sqrt(discriminant))/a
	return entry if entry>=0.0 else INF
