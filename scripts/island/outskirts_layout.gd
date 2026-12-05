extends RefCounted
## Canonical placement of the preserved Pine Creek/Hood terrain in Metropoli.
## X/Z are real island coordinates. The original assets keep their scale.
const ORIGIN := Vector3(170.0,1.426,200.0)
const OFFSET := Vector2(170.0,200.0)
# Baseline survey: this parcel contains no regional roads or buildings.
const PARCEL := Rect2(-12.0,75.0,288.0,213.0)
const CONNECTOR_BOUNDS := Rect2(149.0,226.0,43.0,132.0)
const COUNTY_ROAD := [
	Vector2(170,241),Vector2(170,258),Vector2(170,278),Vector2(170,308),
	Vector2(170,329),Vector2(170,345),
]
const PINE := OFFSET+Vector2(4,7)
const HOOD := OFFSET+Vector2(-109,-69)
const BRIDGE := OFFSET+Vector2(-28.45,-70)
const PIAZZA := OFFSET+Vector2(-154.67,-46.83)
const LAKE := OFFSET+Vector2(63.3,18.55)
const FUEL := OFFSET+Vector2(12,-18.5)

static func protect_from_infill(point: Vector2, gap: float) -> bool:
	if PARCEL.grow(minf(gap,7.0)).has_point(point):
		return true
	var safe := minf(16.0,gap+3.0)
	if not CONNECTOR_BOUNDS.has_point(point):
		return false
	for i in range(1,COUNTY_ROAD.size()):
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,COUNTY_ROAD[i-1],COUNTY_ROAD[i]))<safe*safe:
			return true
	return false
