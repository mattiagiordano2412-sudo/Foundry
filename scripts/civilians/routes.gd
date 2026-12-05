extends RefCounted

const FLOOR_MASK := 1
const STEP := 3.15

var physics: PhysicsDirectSpaceState3D
var landscape: Node3D
var exclusions: Array[RID] = []

func setup(space: PhysicsDirectSpaceState3D, ground_source: Node3D, parked: Array[RID]) -> void:
	physics = space
	landscape = ground_source
	exclusions = parked

func floor_at(point: Vector2, height := INF) -> Vector3:
	var guess := height
	if is_inf(guess):
		guess = landscape.ground(point) if landscape.has_method("ground") else 0.0
	var from := Vector3(point.x,guess+1.55,point.y)
	var to := Vector3(point.x,guess-1.10,point.y)
	var hit := cast(from,to)
	if hit.is_empty() or hit.normal.y<.68 or hit.position.y<guess-1.06:
		return Vector3.INF
	if landscape.has_method("ground") and hit.position.y<-.42:
		return Vector3.INF
	var actual: Vector3 = hit.position
	# A waist-high crate is a collider, even though its top has a flat normal.
	if actual.y>guess+.84:
		return Vector3.INF
	return actual

func cast(from: Vector3,to: Vector3, omit: RID = RID(), include_parked := false) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,FLOOR_MASK)
	query.hit_from_inside = true
	if omit.is_valid():
		query.exclude = [omit]
	elif not include_parked:
		query.exclude = exclusions
	return physics.intersect_ray(query)

func usable(a: Vector3,b: Vector3, include_parked := false) -> bool:
	if not a.is_finite() or not b.is_finite():
		return false
	var span := a.distance_to(b)
	if span<.02 or absf(a.y-b.y)>maxf(.42,span*.57):
		return false
	if not cast(a+Vector3.UP*.43,b+Vector3.UP*.43,RID(),include_parked).is_empty():
		return false
	if not cast(a+Vector3.UP*1.10,b+Vector3.UP*1.10,RID(),include_parked).is_empty():
		return false
	var middle := a.lerp(b,.5)
	var below := floor_at(Vector2(middle.x,middle.z),middle.y)
	return below.is_finite() and absf(below.y-middle.y)<.64

func build(zone: Dictionary) -> Dictionary:
	var graph := AStar3D.new()
	var path: PackedVector2Array = zone.route
	var axis := path[0].direction_to(path[1])
	var length := path[0].distance_to(path[1])
	var rows := maxi(5,ceili(length/STEP))
	var lane_count := 5 if zone.width>4.5 else 3
	var local := PackedInt32Array()
	local.resize((rows+1)*lane_count)
	local.fill(-1)
	var walking := {}
	for row in rows+1:
		for lane in lane_count:
			var fraction := float(lane)/(lane_count-1)-.5
			var point := path[0]+axis*length*(float(row)/rows)+axis.orthogonal()*fraction*float(zone.width)*2.0
			var hit := floor_at(point)
			if not hit.is_finite():
				continue
			var crowded := false
			# Keep the torso away from columns and fence posts on the sides.
			for direction in [axis,axis.orthogonal()]:
				var offset := Vector3(direction.x,0,direction.y)*.32
				if not cast(hit+Vector3.UP*.7-offset,hit+Vector3.UP*.7+offset).is_empty():
					crowded = true
					break
			if crowded:
				continue
			var node := row*lane_count+lane
			graph.add_point(node,hit)
			local[node] = node
			walking[node] = landscape.has_method("is_road_lane") and landscape.is_road_lane(point,.05)
	for row in rows+1:
		for lane in lane_count:
			var id := row*lane_count+lane
			if local[id]<0:
				continue
			for offset in [Vector2i(1,0),Vector2i(0,1),Vector2i(1,-1),Vector2i(1,1)]:
				var next_row: int = row+offset.x
				var next_lane: int = lane+offset.y
				if next_row>rows or next_lane<0 or next_lane>=lane_count:
					continue
				var next := next_row*lane_count+next_lane
				if local[next]>=0 and usable(graph.get_point_position(id),graph.get_point_position(next)):
					graph.connect_points(id,next)
	var options := {}
	var identities: Array = zone.people
	var node_ids := graph.get_point_ids()
	for person: Dictionary in identities:
		var best := PackedVector3Array()
		var best_score := -INF
		if node_ids.size()>2:
			var index: int = person.slot
			for attempt in 45:
				var a: int = node_ids[(index*7+attempt*13)%node_ids.size()]
				var b: int = node_ids[(index*11+attempt*19+attempt/7+node_ids.size()/2)%node_ids.size()]
				if a==b or walking[a] or walking[b]:
					continue
				var stretch := graph.get_point_position(a).distance_to(graph.get_point_position(b))
				if stretch<float(zone.get("minimum_span",6.0)):
					continue
				var proposal := graph.get_point_path(a,b)
				if proposal.size()<3:
					continue
				var crossing := false
				for point in graph.get_id_path(a,b):
					crossing = crossing or walking[point]
				if crossing and not zone.crossing:
					continue
				var score := 30.0-absf(stretch-(float(zone.get("preferred_span",13.0))+(index%8)*2.7))-proposal.size()*.14
				if crossing and index%3==0:
					score += 5.0
				if score>best_score:
					best_score = score
					best = proposal
		if not best.is_empty():
			options[person.id] = best
	return options
