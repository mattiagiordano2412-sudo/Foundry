extends SceneTree

const RoadIndex := preload("res://scripts/prologue/pursuit_road_index.gd")

func _initialize() -> void:
	call_deferred(&"run")

func baseline(route: PackedVector2Array,q: Vector2) -> int:
	var best := 0
	var best_distance := INF
	for i in route.size():
		var d := q.distance_squared_to(route[i])
		if d<best_distance:
			best = i
			best_distance = d
	return best

func run() -> void:
	var road := PackedVector2Array()
	for i in 768:
		# Two winding stretches and a return close to their original position.
		var t := float(i)*.032
		road.append(Vector2(cos(t*.55)*112+sin(t*1.72)*17,sin(t*.55)*128+t*2.7))
	road.append(road[0])
	var index := RoadIndex.new()
	index.set_points(road)
	var hint := 0
	var examined := 0
	var exhaustive := 0
	var correct := true
	for i in 1800:
		var step := floori(float(i)*.71)%road.size()
		var p := road[step]+Vector2(sin(i*.23)*26,cos(i*.31)*19)
		hint = index.closest(p,hint)
		examined += index.last_checked_points
		exhaustive += road.size()
		if hint!=baseline(road,p):
			print("FAIL nearest road index differs at ",p)
			correct = false
	var tie := index.closest(road[0],road.size()-1)==0
	var ratio := float(examined)/maxf(1,exhaustive)
	var passed := correct and tie and ratio<.45
	print("%s road index matches exhaustive search (including tie); %d/%d point checks (%.1f%%)" %
		["PASS" if passed else "FAIL",examined,exhaustive,ratio*100])
	quit(0 if passed else 1)
