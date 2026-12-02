class_name EnemyMorale
extends RefCounted

var value := 1.0
var energy := 1.0

func update(traits: Dictionary, friends: int, near_danger: bool, delta: float) -> void:
	var recovery := .053+float(traits.resilience)*.084+minf(friends,5)*.021
	if near_danger:
		recovery *= .39
	value = minf(1.0,value+recovery*delta)
	energy = minf(1.0,energy+(.10 if near_danger else .23)*delta)

func shock(power: float, traits: Dictionary) -> void:
	value = clampf(value-power*(1.38-float(traits.resilience)*.58),0,1)

func fear(traits: Dictionary, friends: int) -> float:
	var uncertain := (1.0-value)*(.92+float(traits.flight)*.56)
	return clampf(uncertain+(1.0-float(traits.courage))*.17-minf(friends,4)*.048,0,1)
