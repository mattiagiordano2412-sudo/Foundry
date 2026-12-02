class_name LocalCondition
extends RefCounted

var last := {}
var regions := {}
var recent: Array[Dictionary] = []
var stability := 1.0
var disorientation := 0.0
var combat_capacity := 1.0
var move_capacity := 1.0
var intensity := 0.0
var guard_time := 0.0

func register(zone: StringName, point: Vector3, impulse: Vector3, type: StringName,
		source: Node3D, state: int, animation: StringName, effective: float) -> void:
	zone = BodyRegions.region(zone)
	intensity = clampf(effective/5.4,0,1.3)
	last = {"region":zone,"point":point,"direction":impulse.normalized(),"kind":type,
		"intensity":intensity,"force":effective,"state":state,"animation":animation,"source":source}
	if recent.size()>=8:
		recent.pop_front()
	recent.append(last)
	var sharp := 1.22 if type==&"claw" else .85 if type==&"pulse" else 1.0
	var burden := smoothstep(1.0,5.2,effective)*sharp
	regions[zone] = minf(1.35,float(regions.get(zone,0.0))+burden)
	stability = maxf(0,stability-burden*(.41 if String(zone).begins_with("leg") else .26))
	if zone==&"head":
		disorientation = maxf(disorientation,.22+burden*.96)
	guard_time = (.85+burden*1.95) if zone!=&"head" and not String(zone).begins_with("leg") else .0

func tick(delta: float) -> void:
	guard_time = maxf(0,guard_time-delta)
	disorientation = maxf(0,disorientation-delta)
	intensity = maxf(0,intensity-delta*.76)
	stability = minf(1,stability+delta*.14)
	var lower := 0.0
	var upper := 0.0
	for key in regions.keys():
		var strain := maxf(0,float(regions[key])-delta*.14)
		if strain<=0:
			regions.erase(key)
		else:
			regions[key] = strain
			if String(key).begins_with("leg"):
				lower += strain
			else:
				upper += strain
	move_capacity = clampf(1.0-lower*.36-upper*.08,.37,1.0)
	combat_capacity = clampf(1.0-upper*.25-disorientation*.35,.27,1.0)

func reset() -> void:
	regions.clear()
	recent.clear()
	last.clear()
	stability = 1.0
	disorientation = 0.0
	move_capacity = 1.0
	combat_capacity = 1.0
	intensity = 0.0
	guard_time = 0.0
