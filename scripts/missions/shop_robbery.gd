extends Node3D
## Story encounter: the player witnesses and interrupts the robbery.
signal resolved(lethal: bool)
enum Phase { DORMANT, WITNESS, INTERVENE, GRAPPLE, RESOLVED, ESCAPED }
const Actor := preload("res://scripts/missions/shop_robbery_actor.gd")
const Suspect := preload("res://scripts/missions/shop_robbery_suspect.gd")
const GRAPPLE_TAPS := 6
const GRAPPLE_TIME := 2.8
const GRAPPLE_TAP_INTERVAL := .075
const TITLE := "Rapina al Mercato del Ponte"

var phase := Phase.DORMANT
var elapsed := 0.0
var preview := false
var lethal := false
var grapple_taps := 0
var grapple_last_tap := -1.0
var grapple_lockout := 0.0
var points: Dictionary = {}
var route := PackedVector3Array()
var route_index := 0
var clerk: Node3D
var witness: Node3D
var suspect: CharacterBody3D
var objective: Node3D
var packet: MeshInstance3D

func install(frame: Transform3D, preview_enabled: bool) -> void:
	global_transform=frame
	preview=preview_enabled
	points={
		&"counter":Vector3(-3.4,.15,-.71),
		&"entry":Vector3(.15,.16,6.85),
		&"clerk":Vector3(-3.4,.055,-2.91),
		&"witness":Vector3(.95,.055,.7),
		&"packet":Vector3(-3.4,1.114,-1.72),
	}
	for q: Vector3 in [Vector3(.15,.15,-.65),Vector3(.15,.12,3.8),points.entry]:
		route.append(to_global(q))
	objective=Node3D.new()
	objective.name="RobberyObjective"
	add_child(objective)
	objective.position=points.entry

func world_point(key: StringName) -> Vector3:
	return to_global(points[key])

## Call from the end of the preceding vehicle cinematic.
## Returns false instead of spawning a duplicate encounter.
func begin_after_van_crash() -> bool:
	if phase!=Phase.DORMANT and phase!=Phase.ESCAPED:
		return false
	if is_instance_valid(clerk): clerk.queue_free()
	if is_instance_valid(witness): witness.queue_free()
	if is_instance_valid(suspect): suspect.queue_free()
	if is_instance_valid(packet): packet.queue_free()
	phase=Phase.WITNESS
	elapsed=0.0
	lethal=false
	grapple_lockout=0.0
	route_index=0
	clerk=cast(&"clerk",&"clerk")
	witness=cast(&"customer",&"witness")
	suspect=Suspect.new()
	add_child(suspect)
	suspect.position=points.counter
	suspect.setup()
	suspect.stopped.connect(finish)
	suspect.turn_to(world_point(&"clerk"))
	face(clerk,suspect.global_position)
	face(witness,suspect.global_position)
	clerk.play_role(&"startle")
	witness.play_role(&"duck")
	packet=MeshInstance3D.new()
	packet.name="StorePouch"
	var shape:=BoxMesh.new()
	shape.size=Vector3(.32,.095,.21)
	packet.mesh=shape
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("#dca447")
	material.roughness=.85
	packet.material_override=material
	add_child(packet)
	packet.position=points.packet
	packet.hide()
	objective.position=points.entry
	return true

## Debug replay can restart a completed encounter without opening story gates.
func restart_practice() -> bool:
	phase=Phase.DORMANT
	preview=true
	return begin_after_van_crash()

func cast(role: StringName, mark: StringName) -> Node3D:
	var actor:=Actor.new()
	add_child(actor)
	actor.position=points[mark]
	actor.configure(role)
	return actor

func face(actor: Node3D, target: Vector3) -> void:
	var direction:=target-actor.global_position
	if Vector2(direction.x,direction.z).length()>.01:
		actor.global_rotation.y=atan2(direction.x,direction.z)

func set_frozen(frozen: bool) -> void:
	var mode:=Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
	for actor in [clerk,witness,suspect]:
		if is_instance_valid(actor) and actor.process_mode!=mode:
			actor.process_mode=mode

func is_engaged() -> bool:
	return phase in [Phase.WITNESS,Phase.INTERVENE,Phase.GRAPPLE]

func uses_hud(origin: Vector3) -> bool:
	if phase==Phase.DORMANT or phase==Phase.ESCAPED:
		return preview and origin.distance_to(world_point(&"entry"))<7.0
	return is_engaged() or (phase==Phase.RESOLVED and elapsed<8.0)

func can_stop(origin: Vector3, on_foot: bool, claws_out: bool) -> bool:
	return phase==Phase.INTERVENE and grapple_lockout<=0.0 and on_foot and not claws_out and origin.distance_to(suspect.global_position)<1.70

func press(origin: Vector3, on_foot: bool, claws_out: bool) -> bool:
	if phase in [Phase.DORMANT,Phase.ESCAPED] and preview and on_foot and origin.distance_to(world_point(&"entry"))<2.8:
		return begin_after_van_crash()
	if phase==Phase.GRAPPLE:
		if not on_foot or claws_out or elapsed>=GRAPPLE_TIME or origin.distance_to(suspect.global_position)>2.0:
			return false
		if elapsed-grapple_last_tap<GRAPPLE_TAP_INTERVAL:
			return false
		grapple_last_tap=elapsed
		grapple_taps+=1
		if grapple_taps>=GRAPPLE_TAPS:
			suspect.stop(false)
		return true
	if can_stop(origin,on_foot,claws_out):
		phase=Phase.GRAPPLE
		elapsed=0.0
		grapple_taps=0
		grapple_last_tap=0.0
		suspect.start_grapple()
		return true
	return false

func advance(delta: float, origin: Vector3, on_foot:=true, claws_out:=false) -> void:
	elapsed+=delta
	grapple_lockout=maxf(0.0,grapple_lockout-delta)
	match phase:
		Phase.WITNESS:
			if origin.distance_to(world_point(&"counter"))<5.4:
				suspect.turn_to(origin)
				if elapsed>=1.15:
					phase=Phase.INTERVENE
					elapsed=0.0
					suspect.active=true
					suspect.react()
					clerk.play_role(&"recover")
					witness.play_role(&"film")
					packet.show()
			else:
				elapsed=0.0
		Phase.INTERVENE:
			objective.global_position=suspect.global_position
			if elapsed>3.0 and route_index<route.size():
				var target:=route[route_index]
				if Vector2(target.x-suspect.global_position.x,target.z-suspect.global_position.z).length()<.25:
					route_index+=1
				else:
					suspect.run_to(target)
			if route_index>=route.size():
				suspect.velocity=Vector3.ZERO
				suspect.hide()
				suspect.active=false
				phase=Phase.ESCAPED
				elapsed=0.0
				clerk.play_role(&"recover")
				witness.play_role(&"recover")
		Phase.GRAPPLE:
			if elapsed>=GRAPPLE_TIME or not on_foot or claws_out or origin.distance_to(suspect.global_position)>2.0:
				break_grapple()
		Phase.RESOLVED:
			if is_instance_valid(witness):
				face(witness,origin)

func break_grapple() -> void:
	phase=Phase.INTERVENE
	elapsed=3.0
	grapple_lockout=1.15
	suspect.end_grapple()

func grapple_display() -> Vector2:
	if phase!=Phase.GRAPPLE: return Vector2(-1.0,-1.0)
	return Vector2(float(grapple_taps)/GRAPPLE_TAPS,clampf(1.0-elapsed/GRAPPLE_TIME,0.0,1.0))

func finish(result: bool) -> void:
	if phase not in [Phase.INTERVENE,Phase.GRAPPLE]:
		return
	lethal=result
	phase=Phase.RESOLVED
	elapsed=0.0
	witness.play_role(&"film")
	clerk.play_role(&"recover")
	# The store keeps its cash. Both outcomes emit the same story transition.
	resolved.emit(result)

func cancel() -> void:
	if is_engaged():
		suspect.velocity=Vector3.ZERO
		suspect.active=false
		suspect.hide()
		phase=Phase.ESCAPED
		witness.play_role(&"recover")
		clerk.play_role(&"recover")

func map_label() -> String:
	return "RAPINATORE" if phase in [Phase.INTERVENE,Phase.GRAPPLE] else "MERCATO"

func brief(origin: Vector3, on_foot: bool, claws_out: bool) -> PackedStringArray:
	match phase:
		Phase.DORMANT, Phase.ESCAPED:
			if not uses_hud(origin): return []
			var action:="Avvia prova" if phase==Phase.DORMANT else "Riprova"
			return [TITLE,"Prova della scena dopo lo schianto.",action if on_foot and origin.distance_to(world_point(&"entry"))<2.8 else ""]
		Phase.WITNESS: return [TITLE,"Qualcuno sta rapinando il banco. Avvicinati.",""]
		Phase.INTERVENE:
			var prompt:="Si è liberato! Raggiungilo." if grapple_lockout>0.0 else "Ferma il rapinatore."
			return [TITLE,prompt,"Blocca" if can_stop(origin,on_foot,claws_out) else ""]
		Phase.GRAPPLE:
			return [TITLE,"Presa  %d/%d  ·  %.1f s" % [grapple_taps,GRAPPLE_TAPS,maxf(0.0,GRAPPLE_TIME-elapsed)],
				"Premi rapidamente"]
		Phase.RESOLVED:
			if elapsed<8.0: return [TITLE,"Rapinatore fermato. Un testimone ti sta riprendendo.",""]
	return []
