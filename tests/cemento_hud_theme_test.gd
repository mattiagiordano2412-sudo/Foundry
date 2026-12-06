extends SceneTree

const Cemento := preload("res://scripts/ui/cemento_theme.gd")
const IslandMini := preload("res://scripts/island/minimap.gd")
const County := preload("res://scripts/island/region.gd")
const CountyLayout := preload("res://scripts/island/outskirts_layout.gd")

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, title: String) -> void:
	print(("PASS " if value else "FAIL ")+title)
	if not value:
		failures += 1

func run() -> void:
	var controls := SandboxInput.new()
	root.add_child(controls)
	controls.desktop = false
	var hud := SandboxHUD.new()
	root.add_child(hud)
	hud.size = Vector2(1024,576)
	hud.setup(controls,false,true,null,20)
	hud.update_display_geometry(Rect2i(44,0,878,576),Vector2i(940,576),1)
	var map := IslandMini.new()
	map.pins = County.REGION_PINS.duplicate()
	map.pins.append([CountyLayout.BRIDGE,"Pine / Hood"])
	map.bounds = County.REGION_BOUNDS
	var labels_fit := true
	for width in [116.0,116.4,118.0,126.0,150.0,181.0,191.0,204.0,226.8,232.0]:
		var chart := Vector2(width,width*.86)
		var entries := map.layout_labels(Cemento.BODY,chart)
		var occupied: Array[Rect2] = []
		labels_fit = labels_fit and entries.size()==map.pins.size()
		for entry in entries:
			var bounds: Rect2 = entry.rect
			labels_fit = labels_fit and Rect2(Vector2.ZERO,chart).encloses(bounds)
			for earlier in occupied:
				labels_fit = labels_fit and not bounds.intersects(earlier)
			occupied.append(bounds)
	expect(labels_fit,"Cemento text fits all minimap region pins at the 116–232 px viewport range")
	var texture_count := 0
	for icon: Texture2D in hud.ICONS.values():
		if icon.get_width() >= 24 and icon.get_height() >= 24 and icon.resource_path.ends_with(".png"):
			texture_count += 1
	expect(texture_count==17,"Every existing gameplay command has a round-family icon texture")
	for k in hud.buttons:
		expect(hud.button_at(hud.buttons[k][0])==k,"Gameplay touch center: "+String(k))
	hud.set_vehicle_ui("Auto",true,false)
	expect(hud.button_at(hud.buttons[&"vehicle"][0])==&"vehicle","Exit touch remains mapped while driving")
	hud.set_vehicle_ui("",false,false)
	hud.set_mission_brief(PackedStringArray(["MERCATO DEL PONTE","Presa  3/6  ·  1,4 s","Premi rapidamente"]))
	hud.set_mission_grapple(Vector2(.5,.5))
	await process_frame
	await process_frame
	expect(hud.header_at(hud.mission_button().get_center())==&"mission","Red QTE touch action stays reachable")
	expect(hud.header_active.bg_color==Cemento.RED,"QTE uses Cemento Vivo selection red")
	hud.show_panels(false,true)
	await process_frame
	expect(hud.pause_menu.visible and not hud.menu.visible,"Pause panel remains available without exposing admin")
	expect(hud.pause_menu.get_theme_stylebox(&"panel").bg_color==Cemento.PANEL,"Pause panel uses Cemento Vivo surface")
	var commands: Array[String] = []
	hud.command.connect(func(action: String): commands.append(action))
	for button in hud.pause_menu.find_children("*","Button",true,false):
		if button.text=="Menu principale":
			button.pressed.emit()
	expect(commands.has("main_menu"),"Pause menu can return to main menu without altering input bindings")
	map.backdrop.free()
	map.free()
	quit(0 if failures==0 else 1)
