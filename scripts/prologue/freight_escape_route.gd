extends Node3D
## Road geometry and readable in-world wayfinding for the prologue only.
const VAN := preload("res://assets/vehicles/work_van.glb")
const PARKING := Vector2(1026,-251)
const STATION := Vector2(1042,-260)
const FORK := Vector2(910,-380)
const TURN := Vector2(974,-234)
const INK := Color("#ebefda")
const AMBER := Color("#efb470")
var road := PackedVector2Array()
var gate_points: Array[Vector2] = []
var gates: Node3D
var lights: Array[MeshInstance3D] = []
var island: Node3D
var arrival: Node3D
var station_pin: Node3D

func plan(land: Node3D) -> PackedVector2Array:
	island = land
	var arterial: PackedVector2Array = island.road_segments[5]
	var fork := closest(arterial,FORK)
	var turn := closest(arterial,TURN)
	road.clear()
	for i in range(arterial.size()-1,turn-1,-1):
		road.append(arterial[i])
	# The freight entrance uses the outer yard loop. The short approach
	# from TURN is signed but no longer creates a drivable spur.
	var raw := [arterial[turn],Vector2(978,-227),Vector2(986,-218),
		Vector2(1000,-215),Vector2(1020,-218),Vector2(1037,-225),
		Vector2(1045,-234),Vector2(1043,-242),Vector2(1036,-247),PARKING]
	var spur: PackedVector2Array = island.smooth_route(raw,false)
	for i in range(1,spur.size()):
		road.append(spur[i])
	island.add_regional_road(spur,8.35)
	var apron := PackedVector2Array([Vector2(1011,-249),Vector2(1022,-253),Vector2(1031,-250)])
	island.regional_strip(apron,10.4,.109,Color("#8b8370"),true)
	gate_points = [arterial[closest(arterial,Vector2(1053,-400))],
		island.road_segments[0][closest(island.road_segments[0],Vector2(862,-392))],
		arterial[closest(arterial,Vector2(988,-205))]]
	return road

func build_guidance() -> void:
	name = "FreightEscapeWayfinding"
	arrival = Node3D.new()
	arrival.name = "GravelArrival"
	arrival.position = island.at(PARKING)
	add_child(arrival)
	station_pin = Node3D.new()
	station_pin.name = "FreightStationMarker"
	station_pin.position = island.at(STATION)
	add_child(station_pin)
	signpost(Vector2(921,-381),Vector2(-1,0),"SCALO MERCI","SVOLTA A SINISTRA")
	signpost(Vector2(968,-228),Vector2(-.37,-.93),"SCALO MERCI","ACCESSO AI BINARI")
	signpost(Vector2(1033,-243.6),Vector2(.89,.46),"FERMATI QUI","PROSEGUI A PIEDI")
	signpost(Vector2(1005,-209.5),Vector2(-1,0),"SCALO MERCI","SEGUI L’ANELLO ESTERNO")
	for i in range(4):
		var q := PARKING+Vector2(-12.0+float(i)*4.0,3.8)
		var base: Vector3 = island.at(q)
		box(self,base+Vector3.UP*.38,Vector3(.16,.76,.16),Color("#584e42"))
		box(self,base+Vector3.UP*.65,Vector3(.21,.08,.21),AMBER,true)
		var lamp := OmniLight3D.new()
		lamp.position=base+Vector3(0,.82,-.10)
		lamp.light_color=Color("#ffa25d")
		lamp.light_energy=.45
		lamp.omni_range=3.1
		lamp.shadow_enabled=false
		add_child(lamp)

func signpost(q: Vector2,viewer: Vector2,title: String,subheading: String) -> void:
	var position_on_ground: Vector3 = island.at(q)
	var support := Node3D.new()
	add_child(support)
	support.global_position = position_on_ground
	support.rotation.y = atan2(viewer.x,viewer.y)
	for width in [-.96,.96]:
		box(support,Vector3(width,1.17,0),Vector3(.09,2.34,.12),Color("#333d3c"))
	box(support,Vector3(0,2.12,0),Vector3(2.84,.77,.13),Color("#263b43"))
	box(support,Vector3(0,2.51,.013),Vector3(2.87,.052,.15),AMBER,true)
	box(support,Vector3(0,1.74,.013),Vector3(2.87,.052,.15),AMBER,true)
	for row in [[title,2.29,30],[subheading,1.96,15]]:
		var label := Label3D.new()
		label.text = row[0]
		label.font_size = int(row[2])
		label.pixel_size = .012
		label.modulate = INK
		label.outline_size=4
		label.shaded = false
		label.position = Vector3(0,row[1],.083)
		support.add_child(label)

func set_roadblocks(enabled: bool) -> void:
	if not enabled:
		if is_instance_valid(gates):
			remove_child(gates)
			gates.queue_free()
		gates=null
		lights.clear()
		return
	if is_instance_valid(gates):
		return
	gates=Node3D.new()
	gates.name="TaskForceClosedRoads"
	add_child(gates)
	for i in gate_points.size():
		var p := gate_points[i]
		var line: PackedVector2Array = island.road_segments[0 if i==1 else 5]
		var index := closest(line,p)
		var forward := line[maxi(0,index-2)].direction_to(line[mini(line.size()-1,index+2)])
		var arm := forward.orthogonal()
		for lane in [-1,1]:
			var q := p+arm*(float(lane)*2.63)+forward*.18*float(lane)
			var body := StaticBody3D.new()
			body.name = "TaskForceVan"
			body.collision_layer = 1
			body.collision_mask = 0
			gates.add_child(body,true)
			body.position = island.at(q)
			body.rotation.y = atan2(arm.x,arm.y)+.11*float(lane)
			var shape := CollisionShape3D.new()
			var hull := BoxShape3D.new()
			hull.size=Vector3(1.95,1.74,4.48)
			shape.shape=hull
			shape.position.y=.99
			body.add_child(shape)
			var visual := VAN.instantiate() as Node3D
			body.add_child(visual)
			for mesh_node: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
				for index2 in mesh_node.mesh.get_surface_count():
					var base := mesh_node.get_active_material(index2) as StandardMaterial3D
					if not base:
						continue
					var label_name := base.resource_name.to_lower()
					if label_name.contains("paint") or label_name.contains("body") or label_name.contains("coat"):
						var paint := base.duplicate() as StandardMaterial3D
						paint.albedo_color=Color("#26333d")
						mesh_node.set_surface_override_material(index2,paint)
			for t in [-1,1]:
				box(body,Vector3(float(t)*.98,1.31,-.42),Vector3(.028,.16,2.24),Color("#d38951"))
				var badge := Label3D.new()
				badge.text="TASK FORCE"
				badge.font_size=29
				badge.pixel_size=.007
				badge.position=Vector3(float(t)*1.01,1.49,-.43)
				badge.rotation.y=PI*.5*float(t)
				badge.modulate=Color("#f1e4c3")
				body.add_child(badge)
			var led := box(body,Vector3(float(lane)*.42,2.35,.17),Vector3(.52,.093,.23),
				Color("#ff4f51") if lane<0 else Color("#459dff"),true)
			lights.append(led)
		# A marked, narrow central stand leaves the shoulder walkable.
		var barrier := StaticBody3D.new()
		barrier.name="TaskForceBarrier"
		barrier.position = island.at(p)
		barrier.rotation.y = atan2(arm.x,arm.y)
		gates.add_child(barrier)
		var clash:=CollisionShape3D.new()
		var base:=BoxShape3D.new()
		base.size=Vector3(.34,.75,1.4)
		clash.shape=base
		clash.position.y=.39
		barrier.add_child(clash)
		box(barrier,Vector3(0,.57,0),Vector3(.22,.38,1.4),Color("#bd6c44"))
		box(barrier,Vector3(.13,.62,0),Vector3(.045,.065,1.36),AMBER,true)

func watch_posts() -> Array:
	var result: Array=[]
	for i in gate_points.size():
		var p := gate_points[i]
		var line: PackedVector2Array = island.road_segments[0 if i==1 else 5]
		var index:=closest(line,p)
		var heading:=line[maxi(0,index-2)].direction_to(line[mini(line.size()-1,index+2)])
		var arm:=heading.orthogonal()
		var approaching:=p.direction_to(road[closest(road,p)])
		if approaching.length_squared()<.1:
			approaching=-heading
		for side in [-1,1]:
			result.append([p+arm*float(side)*3.49+approaching*(3.25+float(side)*.30),
				arm*float(side),approaching])
	# Live silhouettes along the actual chase route as well as closed forks.
	# Stage them outside the lane so the chase is not a forced traffic jam.
	for point in [Vector2(921,-390),Vector2(940,-295),Vector2(990,-233),Vector2(1011,-249)]:
		var i:=closest(road,point)
		var p:=road[i]
		var forward:=road[maxi(0,i-2)].direction_to(road[mini(road.size()-1,i+2)])
		var side:=forward.orthogonal()
		result.append([p-side*4.77,-side,-forward])
		result.append([p+side*5.40-forward*2.8,side,-forward])
	return result

func tick_lights(time: float) -> void:
	for i in lights.size():
		lights[i].visible = (int(time*4.2)+i)%4<2

static func closest(points: PackedVector2Array, target: Vector2) -> int:
	var found := 0
	var distance := INF
	for i in points.size():
		var d := points[i].distance_squared_to(target)
		if d<distance:
			distance=d
			found=i
	return found

func box(parent: Node3D, origin: Vector3, dimensions: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness=.67
	material.emission_enabled=glow
	material.emission=color
	material.emission_energy_multiplier=1.1 if glow else 0.0
	shape.material=material
	display.mesh=shape
	display.position=origin
	display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(display)
	return display
