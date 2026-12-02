class_name HitSweep
extends RefCounted

const WORLD := 1
const HURTBOX := 4
var shape := CapsuleShape3D.new()
var sphere := SphereShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()
var wall_query := PhysicsShapeQueryParameters3D.new()

func _init() -> void:
	query.shape = shape
	query.collision_mask = HURTBOX
	query.collide_with_areas = true
	query.collide_with_bodies = false
	wall_query.shape = sphere
	wall_query.collision_mask = WORLD

func strike(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, radius: float) -> Dictionary:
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
		for result in space.intersect_shape(query,16):
			var area: Area3D = result.collider
			var shape_node := area.get_child(0) as CollisionShape3D
			var center := shape_node.global_position
			var point := Geometry3D.get_closest_point_to_segment(center,from,endpoint)
			var time := from.distance_to(point)/maxf(from.distance_to(to),.001)
			areas.append({"collider":area,"time":time,"point":point})
	return {"wall":stop<.999,"stop":stop,"endpoint":endpoint,"origin":from,"areas":areas}
