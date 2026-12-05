extends SceneTree

const Catalog := preload("res://scripts/civilians/catalog.gd")
const Schedule := preload("res://scripts/civilians/neighborhoods.gd")
const Population := preload("res://scripts/civilians/population.gd")
const Pedestrian := preload("res://scripts/civilians/pedestrian.gd")
const MAPS := [
	["res://scenes/hood/pine_creek_hood.tscn",&"pine",[19,22,23]],
	["res://scenes/island/unhinged.tscn",&"metro",[0,1,2]],
	["res://scenes/island/unhinged_compact.tscn",&"compact",[13,17]],
]
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func validate_roster(wards: Array[Dictionary],hour: float) -> void:
	var real_profiles := {}
	for ward in wards:
		for p in ward.people:
			real_profiles[p.id] = p
	var listed := {}
	var visits := 0
	var window := Schedule.period(hour)
	var roster := Schedule.assigned(wards,window)
	for ward in roster:
		var list: Array = roster[ward]
		for p in list:
			expect(not listed.has(p.id),"same identity scheduled twice")
			expect(p.visit_ward==ward and not p.activity.is_empty(),"profile has no local destination/activity")
			expect(p.temper==real_profiles[p.id].temper and p.wardrobe==real_profiles[p.id].wardrobe,"moving location must not change behavior/look")
			listed[p.id] = true
			visits += int(p.ward!=ward)
	expect(listed.size()==real_profiles.size(),"missing identity in schedule")
	expect(visits>0 if window==1 else visits==0,"expected distinct home/visitor structure")

func find_ward(pop: Population,key: int) -> Dictionary:
	for ward in pop.wards:
		if ward.key==key:
			return ward
	return {}

func test_window(world: Node,pop: Population,ward: Dictionary,hour: float) -> Dictionary:
	for p: Pedestrian in pop.active.values():
		p.queue_free()
	pop.active.clear()
	await frames(2)
	Population.memory.clear()
	var objective: Vector2 = ward.route[0].lerp(ward.route[1],.52)
	var y := 0.0
	if pop.terrain.has_method("ground"):
		y = float(pop.terrain.ground(objective))
	world.hero.reset_at(Vector3(objective.x,y+.12,objective.y))
	pop.warm = true
	pop.set_local_hour(hour)
	await frames(55)
	expect(pop.active.size()<=pop.maximum,"population exceeded active budget")
	expect(pop.baked.has(ward.key) if not pop.local_walks else not pop.local_walks.checked.is_empty(),"target corridor or spatial plans not built")
	var main := {}
	var seen := {}
	var nvis := 0
	for p: Pedestrian in pop.active.values():
		expect(not seen.has(p.identity.id),"duplicate active civilian")
		seen[p.identity.id] = true
		if int(p.identity.get("visit_ward",p.identity.ward))==ward.key:
			main[p.identity.id] = p
			nvis += int(p.identity.ward!=ward.key)
	expect(main.size()>=2,"target ward is empty: %d / %s" % [ward.key,hour])
	expect(pop.district_details.fixed.has(ward.key),"district lacks placed ground details: %d" % ward.key)
	print("DISTRICT_SAMPLE map=%s ward=%02d hour=%.1f local=%d active=%d cap=%d visitors=%d planned=%d" % [
		world.scene_file_path,ward.key,hour,main.size(),pop.active.size(),pop.maximum,nvis,pop.allocation.get(ward.key,-1)])
	return main

func run() -> void:
	for map_entry in MAPS:
		change_scene_to_file(map_entry[0])
		await scene_changed
		var world := current_scene
		world.settings.sound = false
		var pop: Population = world.civilians
		pop.clock_rate = 0.0
		await frames(10)
		for hour in [8.5,17.0,23.5]:
			validate_roster(pop.wards,hour)
		for key in map_entry[2]:
			var ward := find_ward(pop,key)
			var morning := await test_window(world,pop,ward,8.5)
			var late := await test_window(world,pop,ward,17.0)
			var distinct := false
			for id in late:
				distinct = distinct or not morning.has(id)
			expect(distinct,"afternoon looks identical to the morning: %d" % key)
		# A live clock change must not teleport a civilian already in view
		# or standing within thirteen metres of the player.
		var live: Pedestrian
		for p: Pedestrian in pop.active.values():
			if p.global_position.distance_to(world.hero.global_position)<11.0:
				live = p
				break
		if live:
			var id: int = live.identity.id
			var start := live.global_position
			pop.set_local_hour(23.75)
			await frames(4)
			expect(is_instance_valid(live) and pop.active.get(id)==live,"live villager replaced on the same frame")
			if is_instance_valid(live):
				expect(start.distance_to(live.global_position)<.38,"villager jumped on a schedule change")
		unload_current_scene()
		await frames(6)
		Population.memory.clear()
	print("DISTRICT_TEST failures=",failures)
	quit(1 if failures else 0)
