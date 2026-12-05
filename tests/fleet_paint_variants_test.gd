extends SceneTree

const Catalog := preload("res://scripts/vehicles/fleet_catalog.gd")
const Paint := preload("res://scripts/vehicles/fleet_paint.gd")
const MAPS := [
	"res://scenes/hood/pine_creek_hood.tscn",
	"res://scenes/island/unhinged_compact.tscn",
	"res://scenes/island/unhinged.tscn",
]
var failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func expect(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ")+label)
	failures += int(not value)

func run() -> void:
	var seen: Array[Dictionary] = []
	for path in MAPS:
		var change := change_scene_to_file(path)
		if change!=OK:
			expect(false,"load playable paint map "+path)
			quit(1)
			return
		await scene_changed
		await physics_frame
		var level := current_scene
		level.settings.sound = false
		var garage: Node = level.fleet
		var ids := {}
		var painted := 0
		var county_coats := {}
		var count := 30 if path==MAPS[2] else 15
		for i in garage.cars.size():
			var car: SandboxVehicle = garage.cars[i]
			var variant: int = car.get_meta(&"paint_variant",-1)
			if i>=Catalog.ENTRIES.size():
				county_coats[car.vehicle_id]=variant
			else:
				ids[car.vehicle_id] = variant
			painted += int(variant>0)
			expect(car.vehicle_id==Catalog.ENTRIES[i%Catalog.ENTRIES.size()][0] and variant>=0,"unchanged vehicle identity "+car.vehicle_id)
			expect(car.position.is_equal_approx(car.spawn_pose.origin),"paint keeps the existing parking transform "+car.vehicle_id)
			expect(check_finishes(car,variant),"approved texture and protected surfaces "+car.vehicle_id)
		expect(garage.cars.size()==count and ids.size()==15 and painted>=9,"distinct drivables with local colors "+path)
		if path==MAPS[2]:
			for example in ["work_pickup","sport_coupe"]:
				expect(county_coats.get(example)!=ids.get(example),"county and downtown retain distinct livery "+example)
		seen.append(ids)
	expect(seen[0].get("work_pickup")!=seen[2].get("work_pickup"),"Pine Creek and city pickups have different coats")
	expect(seen[0].get("sport_coupe")!=seen[2].get("sport_coupe"),"Hood and city coupes have different coats")
	expect(seen[1].get("taxi")!=seen[2].get("taxi"),"both island taxis have their own yellow paint")
	quit(1 if failures else 0)

func check_finishes(car: SandboxVehicle, variant: int) -> bool:
	var count := 0
	for part: MeshInstance3D in car.visual.find_children("*","MeshInstance3D",true,false):
		if not part.mesh:
			continue
		for i in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not original:
				continue
			var applied := part.get_active_material(i) as ShaderMaterial
			if variant>0 and original.albedo_texture and Paint.is_paint(original.resource_name,car.vehicle_id):
				if not applied or applied.shader!=Paint.COAT:
					return false
				if applied.get_shader_parameter("coat_texture")!=original.albedo_texture:
					return false
				var actual: Color = applied.get_shader_parameter("target_pigment")
				var expected: Color = Paint.SWATCHES[car.vehicle_id][variant]
				if not actual.is_equal_approx(expected):
					return false
				count += 1
			elif applied and applied.shader==Paint.COAT:
				return false
	return count==int(car.get_meta(&"paint_surfaces",-1)) and (variant==0 or count>0)
