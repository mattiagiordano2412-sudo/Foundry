extends SceneTree
const Minimap := preload("res://scripts/island/minimap.gd")
class FakeHUD extends Control:
	signal safe_area_changed
	var safe_margin := Vector4.ZERO
	var show_admin := false
	var in_pause := false
class FakeLand extends Node3D:
	var outline := PackedVector2Array([Vector2(-1,-1),Vector2(-1,1),Vector2(1,1),Vector2(1,-1),Vector2(-1,-1)])
	var road_segments := [PackedVector2Array([Vector2(-120,-60),Vector2(120,50)])]
var total := {"static":0,"dynamic":0}
func _initialize() -> void:
	call_deferred(&"run")
func run() -> void:
	var land := FakeLand.new()
	var hud := FakeHUD.new()
	var actor := Node3D.new()
	root.add_child(land)
	root.add_child(actor)
	root.add_child(hud)
	hud.size = Vector2(1024,600)
	var map := Minimap.new()
	hud.add_child(map)
	map.setup(land,actor,hud)
	map.draw.connect(func(): total.dynamic+=1)
	map.backdrop.draw.connect(func(): total.static+=1)
	for i in 45:
		actor.position.x += .25
		await process_frame
	var first := int(total.static)
	var motion := int(total.dynamic)
	hud.size = Vector2(1152,648)
	for i in 10:
		await process_frame
	var passed: bool = first==1 and motion>=4 and total.static==2
	print(("PASS " if passed else "FAIL ")+"static backdrop redraw only on layout; counts "+str([first,motion,total.static]))
	quit(0 if passed else 1)
