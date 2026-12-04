extends RefCounted

const Batch := preload("res://scripts/island/infill_models.gd")

# Local +Z points toward the highway. Keep assets behind the bays or
# alongside the sign so the painted access lane stays entirely open.
const PALETTES := [
	[
		[&"night_bench",Vector2(-4.0,-5.6),Vector3(2,.94,.71),PI,Color("#d3cdbe")],
		[&"night_bench",Vector2(3.2,-5.6),Vector3(2,.94,.71),PI,Color("#d3cdbe")],
		[&"night_planter_bushes",Vector2(7.0,2.4),Vector3(2.1,1.0,.74),0.0,Color("#a6aa89")],
	],
	[
		[&"night_bench",Vector2(-3.0,-5.6),Vector3(2,.94,.71),0.0,Color("#c8c0ab")],
		[&"night_fence_piece",Vector2(-3.4,-8.2),Vector3(3.05,1.06,.22),0.0,Color("#b8aa96")],
		[&"night_mailbox",Vector2(7.0,5.5),Vector3(.48,1.08,.44),0.0,Color("#b0b4a1")],
	],
	[
		[&"night_bus_stop",Vector2(3.8,-4.6),Vector3(4.05,2.78,2.25),0.0,Color("#aeb6b4")],
		[&"night_dumpster",Vector2(-5.3,-6.3),Vector3(1.7,1.22,.91),0.0,Color("#a2aca1")],
		[&"night_box",Vector2(-2.9,-6.5),Vector3(.85,.68,.77),.19,Color("#c6ae88")],
		[&"night_power_box",Vector2(7.0,5.5),Vector3(.58,1.15,.55),0.0,Color("#b4b1a6")],
	],
]

# A canopy has an open center: don't give it a solid wall-sized box.
const SOLID_HEIGHTS := {
	&"night_dumpster":1.0, &"night_box":.65, &"night_bench":.52,
	&"night_mailbox":1.02, &"night_fence_piece":.82,
	&"night_power_box":1.09, &"night_planter_bushes":.53,
}

func dress(map: Node3D, sites: Array[Dictionary]) -> int:
	var batch := Batch.new()
	var solid := StaticBody3D.new()
	solid.name = "ConnectorPropCollision"
	solid.collision_layer = 1
	solid.collision_mask = 0
	map.add_child(solid)
	var count := 0
	for site in sites:
		var yaw: float = site.yaw
		var center: Vector2 = site.center
		var style: int = site.kind
		for item in PALETTES[style]:
			var offset: Vector2 = item[1]*site.prop_scale
			var p := center+offset.rotated(-yaw)
			var surface: Vector3 = map.at(p)+Vector3.UP*.16
			if batch.place(item[0],surface,item[2],yaw+float(item[3]),item[4],false):
				count += 1
				if SOLID_HEIGHTS.has(item[0]):
					var size: Vector3 = item[2]
					var height: float = SOLID_HEIGHTS[item[0]]
					var box := BoxShape3D.new()
					box.size = Vector3(size.x*.94,height,size.z*.94)
					var shape := CollisionShape3D.new()
					shape.shape = box
					shape.position = surface+Vector3.UP*(height*.5-.025)
					shape.rotation.y = yaw+float(item[3])
					solid.add_child(shape)
	batch.finish(map,map.lean_rendering)
	return count
