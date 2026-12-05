extends SceneTree

const Street := preload("res://scenes/hood/hood.tscn")
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, caption: String) -> void:
	print(("PASS " if ok else "FAIL "),caption)
	failed+=int(not ok)

func run() -> void:
	var hood:=Street.instantiate()
	root.add_child(hood)
	await process_frame
	var atelier: Node3D=hood.get_node("Hood_District_Atelier")
	expect(atelier.get_meta("atelier_landmarks")["Hood working rooflines"]==5,
		"working roofline design resolves five specific buildings instead of cloned caps")
	var wrong := 0
	var min_gap := 100.0
	var repairs := 0
	for overlays: MeshInstance3D in atelier.find_children("Paving_*","MeshInstance3D",false,false):
		for k in overlays.mesh.get_surface_count():
			for v: Vector3 in overlays.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				if not is_equal_approx(v.y,.136):
					continue
				repairs+=1
				wrong+=int(not atelier.hood_has_curb(v.z,.05))
				min_gap=minf(min_gap,absf(v.x)-4.78)
	expect(repairs>=120 and wrong==0 and min_gap>.23,"no detached plaques hover in road cutouts; repairs stay on curb top")
	var pitches := 0
	for model: MeshInstance3D in atelier.find_children("*","MeshInstance3D",false,false):
		if not (String(model.name).begins_with("Bakery loft") or String(model.name).begins_with("Club raised hall")
				or String(model.name).begins_with("Cycle shop skylight")):
			continue
		pitches+=1
		var b:=model.get_aabb()
		expect(b.position.y>6.2 and b.size.y>.75 and absf(b.get_center().x)>7.1,
			"distinct sloping roof has a grounded setback on "+String(model.name))
	expect(pitches==4,"bakery, clubhouse and twin shop skylights render as modeled roof shapes")
	print("HOOD_STREET_IDENTITY failures=",failed)
	quit(failed)
