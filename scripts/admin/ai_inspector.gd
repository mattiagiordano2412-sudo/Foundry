class_name AIInspector
extends VBoxContainer
const C := preload("res://scripts/ui/cemento_theme.gd")

var arena: EnemyWorld
var actor_picker := OptionButton.new()
var readout := RichTextLabel.new()
var previous_roster := PackedInt32Array()
var refresh := 0.0

func build(environment: EnemyWorld) -> void:
	arena = environment
	add_child(actor_picker)
	actor_picker.item_selected.connect(func(_index: int): refresh = 0.0)
	readout.bbcode_enabled = true
	readout.fit_content = true
	readout.add_theme_font_size_override(&"normal_font_size",15)
	readout.add_theme_color_override(&"default_color",C.INK)
	add_child(readout)
	actor_picker.custom_minimum_size.y = 42

func selected_actor() -> CharacterBody3D:
	if actor_picker.selected<0:
		return null
	var id := actor_picker.get_selected_id()
	for npc in arena.enemies:
		if npc.identity==id:
			return npc
	return null

func _process(delta: float) -> void:
	if not is_visible_in_tree() or arena==null:
		return
	refresh -= delta
	if refresh>0:
		return
	refresh = .18
	var selected := actor_picker.get_selected_id() if actor_picker.selected>=0 else -1
	var roster := PackedInt32Array()
	for npc in arena.enemies:
		roster.append(npc.identity)
	if roster!=previous_roster:
		actor_picker.clear()
		for npc in arena.enemies:
			actor_picker.add_item("#%d · %s" % [npc.identity,npc.profile.label],npc.identity)
		var index := actor_picker.get_item_index(selected)
		if index>=0:
			actor_picker.select(index)
		previous_roster = roster
	var npc := selected_actor()
	arena.inspected = npc
	if npc==null:
		readout.text = "Genera un personaggio dalla scheda Spawn."
		return
	var details := "[b]%s[/b] · %s\nSalute %.0f/%.0f  ·  Equilibrio %.2f  ·  Mobilità %.2f\n" % [
		npc.profile.label,arena.character_faction(npc),npc.health,npc.max_health,
		npc.condition.stability,npc.condition.move_capacity]
	details += "Clip %s\n" % ("locomozione" if npc.graph.current==&"" else npc.graph.current)
	if not npc.condition.last.is_empty():
		var hit: Dictionary = npc.condition.last
		details += "Ultimo contatto  %s · %s · %.2f\n" % [hit.region,hit.kind,hit.intensity]
	var brain: EnemyBrain = npc.brain
	if brain==null:
		readout.text = details+"Bersaglio passivo"
		return
	var memory := brain.memory
	var target_name: String = memory.target.name if is_instance_valid(memory.target) else "—"
	details += "[b]%s[/b] ← %s\n%s\n" % [brain.state,brain.previous_state,brain.reason]
	details += "Bersaglio %s  ·  %s\n" % [target_name,"visibile" if memory.visible else "memoria"]
	details += "Ultimo punto %s\nAllerta %.2f  ·  Morale %.2f  ·  Energia %.2f\n" % [
		memory.last_position.snapped(Vector3.ONE*.1),memory.awareness,brain.morale.value,brain.morale.energy]
	details += "Attacco %.2f s  ·  Difesa %.2f s  ·  Munizioni %d\n" % [
		brain.combat.cooldown,brain.combat.defense_cooldown,brain.combat.weapon.ammo]
	details += "[b]Punteggi Utility[/b]\n"
	for key in brain.utility.scores:
		details += "%s %.2f   " % [key,brain.utility.scores[key]]
	details += "\n[b]Personalità[/b]\n"
	for key in brain.traits:
		details += "%s %.2f   " % [key,brain.traits[key]]
	readout.text = details
