extends SceneTree

const Catalog := preload("res://scripts/civilians/catalog.gd")
const Cast := preload("res://scripts/civilians/district_cast.gd")
const Pedestrian := preload("res://scripts/civilians/pedestrian.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var ids := {}
	var groups := {}
	var hooks := {}
	var silhouettes := {}
	var styles := {}
	var names := {}
	var wardrobe := {}
	var responses := {}
	var waits := {}
	for zone in Catalog.ZONES.size():
		var people := Catalog.people_at(zone)
		expect(people.size() == 16,"zone slot count changed")
		for i in people.size():
			var p := people[i]
			var id := zone*8+i%8+(200 if i>=8 else 0)
			expect(p.id==id and p.slot == i and p.ward==zone,"persistent identity changed")
			ids[p.id] = true
			names[p.name] = true
			silhouettes[[p.frame,p.height,p.face,p.hair,p.wardrobe,p.cut,p.prop]] = true
			if not p.has("district_style"):
				expect(not Cast.PROFILES.has(id),"missing planned profile")
				continue
			var group: StringName = p.district_style
			groups[group] = groups.get(group,0)+1
			hooks[p.personality] = true
			styles[p.wardrobe] = true
			wardrobe[[p.wardrobe,p.fabric,p.trouser_tone,p.prop]] = true
			expect((group==&"uptown" and zone in [0,2]) or (group==&"street" and zone in [22,23,24]),"style does not fit its authored context")
			var npc := Pedestrian.new()
			npc.setup(p,PackedVector3Array([Vector3.ZERO,Vector3.BACK*3.0]),{"wait":0.0})
			root.add_child(npc)
			npc.set_physics_process(false)
			npc.position = npc.way[1]
			npc.walk(1.0/60.0)
			expect(is_equal_approx(npc.waiting,float(p.routine_pause)),"profile pause did not affect pedestrian routine")
			waits[p.routine_pause] = true
			npc.notify(&"bump",Vector3.FORWARD,true)
			expect(is_equal_approx(npc.thinking,float(p.lag)),"profile reaction timing was not used")
			if not responses.has(group):
				responses[group] = {}
			responses[group][npc.pending] = true
			var shader := npc.appearance.body.get_surface_override_material(0) as ShaderMaterial
			expect(shader.get_shader_parameter("outfit")==p.wardrobe,"shader did not receive tailored look")
			npc.free()
	expect(ids.size()==400 and names.size()==400 and silhouettes.size()==400,"preserve the full, distinct roster")
	expect(groups=={&"uptown":20,&"street":20} and hooks.size()==40 and wardrobe.size()==40 and styles.size()==10,"expected forty distinct authored profiles")
	expect(waits.size()==40 and responses[&"uptown"].size()==2 and responses[&"street"].size()==2,"both groups must have multiple behaviors")
	print("CAST_TEST roster=%d authored=%d outfit_families=%d pauses=%d responses=%s failures=%d" % [ids.size(),hooks.size(),styles.size(),waits.size(),responses,failures])
	quit(1 if failures else 0)
