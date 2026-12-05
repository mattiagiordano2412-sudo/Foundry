extends RefCounted

const TreeArt := preload("res://scripts/forest_town/pine_scene_art.gd")

const LAKE_WATER := preload("res://assets/environment/map_rework/pine_lake.gdshader")

const TRAIL := [Vector2(3.35,-7.4),Vector2(17,-7.0),Vector2(25,-5.7),Vector2(35,-5.1),
	Vector2(46,-4.8),Vector2(53,-3.3),Vector2(63,-1.7),Vector2(72,.3),Vector2(76,6.1),
	Vector2(76,16.3),Vector2(71,23.2),Vector2(63,27.0),Vector2(52,26.8),Vector2(42,24.5),
	Vector2(28,24.2),Vector2(16,25.6),Vector2(3.45,25.6)]

static func build(town: Node3D) -> void:
	var trail: PackedVector2Array = town.cornered(TRAIL)
	if not town.embedded_in_island:
		town.collision_box("East Preserve floor",Vector3(59.3,-.25,11.3),Vector3(44,.5,45))
	town.pad("East Preserve meadow",Vector2(64,12),Vector2(48,58),-.012,town.palette.grass)
	town.strip("Pine Lake trail shoulder",trail,3.8,.019,town.palette.shoulder)
	town.strip("Pine Lake trail",trail,2.95,.024,town.palette.path)
	town.strip("Shelter spur",town.cornered([Vector2(50,26.4),Vector2(50,21),Vector2(52,16.9)]),2.4,.026,town.palette.path)
	town.strip("Overlook path",town.cornered([Vector2(75.9,17.3),Vector2(70.9,18.3),Vector2(68.9,15.2)]),2.3,.026,town.palette.path)
	for z in [-9.9,32.4]:
		town.collision_box("Preserve banks",Vector3(59.6,1.52,z),Vector3(42.4,3.04,.63))
		for x in [46.0,59.0,72.0]:
			town.embankment(Vector3(x,-.64,z+signf(z)*2.1),.13,Vector3(1.09,1.35,1.1))
	town.collision_box("East Preserve ridge",Vector3(79.4,1.55,11.1),Vector3(.68,3.1,43.0))
	for z in [-4.6,10.4,25.9]:
		town.embankment(Vector3(81.4,-.54,z),PI*.5,Vector3(1.1,1.45,1.05))
	var center := Vector2(62.1,11.75)
	var lake := PackedVector2Array()
	var pebbles := PackedVector2Array()
	for index in 32:
		var angle := TAU*index/32.0
		var irregularity := 1.0+.064*sin(3*angle)+.038*cos(5*angle)
		var edge := Vector2(cos(angle),sin(angle))*Vector2(8.15,5.75)*irregularity
		lake.append(center+edge)
		pebbles.append(center+edge*1.14)
	town.landmark("water",lake)
	water(town,pebbles,.029,town.palette.gravel)
	var lagoon := ShaderMaterial.new()
	lagoon.shader = LAKE_WATER
	lagoon.set_shader_parameter("lake_center",center)
	water(town,lake,.034,lagoon)
	for index in range(0,lake.size(),2):
		var start := lake[index]
		var end := lake[(index+2)%lake.size()]
		var mid := (start+end)*.5
		var heading := end-start
		if mid.x>68.45 and absf(mid.y-12.25)<1.95:
			continue
		town.collision_box("Lake edge",Vector3(mid.x,.58,mid.y),Vector3(heading.length()+.28,1.16,.33),-heading.angle())
		if index%4==0:
			var stone:=mid
			if stone.x<55.55 and stone.y>8.34 and stone.y<12.70:
				stone=Vector2(54.65,7.26)
			town.item("rock",Vector3(stone.x,.018,stone.y),heading.angle(),Vector3(1.38,.49,.79))
	var shelter := Vector3(49.55,0,17.2)
	town.model("picnic_shelter",shelter,0)
	for x in [-1.84,1.84]:
		for z in [-1.38,1.38]:
			town.collision_box("Shelter post",shelter+Vector3(x,1.4,z),Vector3(.24,2.8,.24))
	town.map_footprint(shelter,Vector3(4.35,3.61,3.73),0)
	town.item("picnic_table",Vector3(49.53,0,17.28),PI*.5,Vector3(1.64,.86,1.96))
	town.item("picnic_table",Vector3(47.3,0,20.5),.31,Vector3(1.64,.86,1.96))
	town.model("overlook_deck",Vector3(70.36,0,12.25),PI*.5)
	town.item("bench",Vector3(71.12,0,13.43),-PI*.5,Vector3(1.70,.96,.53))
	town.collision_box("Overlook front rail",Vector3(68.59,.51,12.25),Vector3(.16,1.02,2.95))
	for offset in [-1.39,1.39]:
		town.collision_box("Overlook side rail",Vector3(69.95,.51,12.25+offset),Vector3(2.89,1.02,.16))
	town.road_sign(Vector3(36.8,0,-3.2),PI*.5,"SENTIERO DEL LAGO","PINE CREEK")
	town.road_sign(Vector3(72.82,0,19.5),-PI*.5,"BELVEDERE","ANELLO EST")
	plant(town,trail,lake)

static func water(town: Node3D, outline: PackedVector2Array, height: float, surface: Material) -> void:
	var triangulated := Geometry2D.triangulate_polygon(outline)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for triangle in range(0,triangulated.size(),3):
		for offset in [0,1,2]:
			var point := outline[triangulated[triangle+offset]]
			tool.set_normal(Vector3.UP)
			tool.set_uv(point)
			tool.add_vertex(Vector3(point.x,height,point.y))
	town.add_surface("Lake shore" if height < .033 else "Pine Lake",tool,surface)

static func plant(town: Node3D, trail: PackedVector2Array, lake: PackedVector2Array) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 92341
	for col in 10:
		for row in 11:
			var point := Vector2(39.8+col*4.6+random.randf_range(-1.35,1.35),-11.2+row*4.7+random.randf_range(-1.15,1.15))
			# Retain the same pines but move the ones that would grow
			# inside the cliff face or across the falling water.
			if Rect2(44.0,4.0,11.9,10.6).has_point(point):
				point=Vector2(41.55+(row%3)*1.24,2.1+float(col%3)*.65+row*.74)
			if Geometry2D.is_point_in_polygon(point,lake) or Rect2(46.3,14,9,10).has_point(point) or Rect2(67.6,9,6.0,10.5).has_point(point):
				continue
			var distance := INF
			for index in range(1,trail.size()):
				distance = minf(distance,Geometry2D.get_closest_point_to_segment(point,trail[index-1],trail[index]).distance_to(point))
			if distance < 2.45:
				continue
			var scale := random.randf_range(.68,1.22)
			var tree: String = ["pine_a","pine_b","pine_c"][random.randi_range(0,2)]
			var yaw:=random.randf_range(0,TAU)
			if point.x<78.0 and point.y>-.75 and point.y<26.0:
				TreeArt.foliage(town,tree,Vector3(point.x,0,point.y),yaw,Vector3.ONE*scale)
			else:
				town.batch(tree,Vector3(point.x,0,point.y),yaw,Vector3.ONE*scale)
			town.shape(town.terrain_collision,Vector3(point.x,1.04,point.y),Vector3(.44,2.07,.44)*scale)
			if col%3==0:
				town.map_tree(point,scale*2.7)
