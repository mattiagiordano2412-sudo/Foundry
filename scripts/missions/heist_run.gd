extends Node3D
const C := preload("res://scripts/ui/cemento_theme.gd")
## Reusable, opt-in mission flow. The level provides walkable start, target and return sites.
signal finished(success: bool)

enum Phase { OFFER, PICKUP, ESCAPE, COMPLETE, FAILED }
const RANGE := 2.7
const HUD_RADIUS := 24.0
const CYAN := Color("#89e4da")
const AMBER := Color("#ffcf83")
var phase := Phase.OFFER
var objective := Node3D.new()
var beacon := MeshInstance3D.new()
var crate := MeshInstance3D.new()
var signpost := Label3D.new()
var title := ""
var points := PackedVector3Array()
var names := PackedStringArray()
var limit := 75.0
var remaining := 0.0
var message := ""
var flash_time := 0.0
var warning := false

func configure(mission_title: String, sites: PackedVector3Array, site_names: PackedStringArray, escape_seconds: float) -> bool:
	if mission_title.is_empty() or sites.size()!=3 or site_names.size()!=3 or not is_finite(escape_seconds) or escape_seconds<=0.0:
		return false
	for i in sites.size():
		if not sites[i].is_finite() or site_names[i].is_empty():
			return false
		for j in i:
			if sites[i].distance_to(sites[j])<=RANGE*2.0:
				return false
	title=mission_title
	points=sites
	names=site_names
	limit=escape_seconds
	add_child(objective)
	objective.name="HeistObjective"
	var ring:=TorusMesh.new()
	ring.inner_radius=.52
	ring.outer_radius=.60
	ring.rings=24
	ring.ring_segments=12
	beacon.mesh=ring
	beacon.position.y=.12
	objective.add_child(beacon)
	var cargo:=BoxMesh.new()
	cargo.size=Vector3(.58,.42,.42)
	crate.mesh=cargo
	crate.position.y=.24
	objective.add_child(crate)
	signpost.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	signpost.pixel_size=.007
	signpost.font=C.DISPLAY
	signpost.font_size=33
	signpost.outline_size=8
	signpost.position.y=1.38
	objective.add_child(signpost)
	refresh_objective()
	return true

func distance_from(origin: Vector3) -> float:
	return origin.distance_to(objective.global_position)

func can_interact(origin: Vector3, on_foot: bool) -> bool:
	return phase!=Phase.COMPLETE and on_foot and distance_from(origin)<=RANGE

func press(origin: Vector3, on_foot: bool) -> bool:
	if not can_interact(origin,on_foot):
		return false
	match phase:
		Phase.OFFER, Phase.FAILED:
			phase=Phase.PICKUP
			message=""
		Phase.PICKUP:
			phase=Phase.ESCAPE
			remaining=limit
		Phase.ESCAPE:
			phase=Phase.COMPLETE
			message="Carico consegnato."
			flash_time=6.0
			finished.emit(true)
	refresh_objective()
	return true

func advance(delta: float) -> void:
	flash_time=maxf(0.0,flash_time-delta)
	if phase!=Phase.ESCAPE:
		return
	remaining=maxf(0.0,remaining-delta)
	if remaining<=0.0:
		fail("Carico perso. Torna al punto di partenza.")
	elif not warning and remaining<15.0:
		warning=true
		refresh_objective()

func fail(reason: String) -> void:
	if phase not in [Phase.PICKUP,Phase.ESCAPE]:
		return
	phase=Phase.FAILED
	message=reason
	flash_time=8.0
	refresh_objective()
	finished.emit(false)

func material(tint: Color, strength: float) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=tint
	mat.roughness=.54
	mat.emission_enabled=true
	mat.emission=tint
	mat.emission_energy_multiplier=strength
	return mat

func refresh_objective() -> void:
	if phase!=Phase.ESCAPE:
		warning=false
	var index:=0
	var tint:=CYAN
	match phase:
		Phase.PICKUP:
			index=1
			tint=AMBER
		Phase.ESCAPE:
			index=2
			tint=Color("#ff8559") if warning else CYAN
	objective.global_position=points[index]
	objective.visible=phase!=Phase.COMPLETE
	crate.visible=phase==Phase.PICKUP
	beacon.material_override=material(tint,.6)
	crate.material_override=material(Color("#caa66d"),.18)
	signpost.modulate=tint
	signpost.text=["INCARICO","CARICO","CONSEGNA"][index]

func map_label() -> String:
	match phase:
		Phase.PICKUP: return "CARICO"
		Phase.ESCAPE: return "CONSEGNA"
	return "INCARICO"

func brief(origin: Vector3, on_foot: bool) -> PackedStringArray:
	var meters:=ceili(distance_from(origin))
	var action:=""
	var detail:=""
	match phase:
		Phase.OFFER, Phase.FAILED:
			if meters>HUD_RADIUS and flash_time<=0.0: return []
			detail=message if flash_time>0.0 else "Un carico del Retificio è alle Vele."
			action="Riprova" if phase==Phase.FAILED else "Accetta"
		Phase.PICKUP:
			detail="%s  ·  %d m" % [names[1],meters]
			action="Prendi il carico"
		Phase.ESCAPE:
			detail="%s  ·  %d m  ·  %02d s" % [names[2],meters,ceili(remaining)]
			action="Consegna"
		Phase.COMPLETE:
			return ["Incarico completato",message,""] if flash_time>0.0 else []
	return [title,detail,action if can_interact(origin,on_foot) else ""]
