extends Node

const MAX_ACTIVE := 8
const INTERMISSION := 1.65
const FORMATION := [&"brawler",&"runner",&"brute",&"brawler",&"gunner",&"runner",&"brute",&"brawler"]
var spawner: DummySpawner
var active := false
var number := 0
var remaining_load := 0
var rest := INTERMISSION
var deployed := 0
var members: Array[SandboxDummy] = []

func start() -> void:
	if active:
		stop()
		return
	active = true
	rest = .45

func stop() -> void:
	for enemy in members:
		if is_instance_valid(enemy):
			spawner.despawn(enemy)
	members.clear()
	active = false
	number = 0
	deployed = 0
	remaining_load = 0
	rest = INTERMISSION

func alive() -> int:
	var total := 0
	for enemy in members:
		if is_instance_valid(enemy) and enemy.health > 0.0:
			total += 1
	return total

func _physics_process(delta: float) -> void:
	if not active:
		return
	if remaining_load > 0:
		rest -= delta
		if rest <= 0.0:
			fill_wave()
			rest = INTERMISSION if remaining_load==0 else .30
		return
	if alive() > 0:
		return
	rest -= delta
	if rest > 0.0:
		return
	for enemy in members:
		if is_instance_valid(enemy):
			spawner.despawn(enemy)
	members.clear()
	number += 1
	deployed = 0
	remaining_load = mini(2+2*(number-1),MAX_ACTIVE)
	fill_wave()

func fill_wave() -> void:
	var capacity := spawner.tuning.max_enemies-spawner.enemies.size()
	if capacity <= 0:
		for index in range(members.size()-1,-1,-1):
			var enemy := members[index]
			if is_instance_valid(enemy) and enemy.health<=0.0:
				spawner.despawn(enemy)
				members.remove_at(index)
				capacity += 1
	var size := mini(remaining_load,capacity)
	if size <= 0:
		return
	var center := spawner.hero.global_position
	var forward := spawner.hero.global_basis.z
	var slots := spawner.find_slots(size,center+forward*4.4,forward)
	if slots.size() < size:
		slots.append_array(spawner.find_slots(size-slots.size(),center-forward*3.4,-forward,slots))
	for point in slots:
		var offset := 0 if number==1 else (number - 1) % FORMATION.size()
		var key: StringName = FORMATION[(deployed+offset)%FORMATION.size()]
		var profile: EnemyProfile = spawner.intelligence.profiles[key]
		var heading := EnemyNavigation.planar(point-center).normalized()
		spawner.spawn_at(point,heading,profile,&"hostile")
		members.append(spawner.enemies.back())
		deployed += 1
		remaining_load -= 1
