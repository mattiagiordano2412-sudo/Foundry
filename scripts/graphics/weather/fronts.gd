extends RefCounted

enum State { CLEAR, SCATTERED, OVERCAST, MIST, DRIZZLE, RAIN, THUNDER, GUSTS, COLD, CLEARING }
const NAMES := ["Sereno","Nubi sparse","Coperto","Nebbia","Pioviggine","Pioggia","Temporale","Raffiche","Fronte freddo","Schiarite"]
# Cloud, water input, suspended haze, wind, cold anomalies, thunder.
const PRESETS := [
	[.07,0.,.03,.12,0.,0.],
	[.36,0.,.09,.24,.05,0.],
	[.88,0.,.23,.33,.15,0.],
	[.73,.02,.91,.12,.19,0.],
	[.86,.34,.52,.28,.22,0.],
	[.94,.69,.45,.51,.36,.0],
	[1.,.98,.65,.82,.39,.88],
	[.46,.06,.17,.94,.33,0.],
	[.94,.64,.41,.69,1.,.11],
	[.38,.03,.17,.32,.20,0.],
]
# Seconds spent at the crest, and blend seconds up to the following state.
# A front has an arrival and a retreat, not teleports between weather presets.
const TIMING := [[42.,22.],[35.,24.],[33.,22.],[42.,26.],[31.,22.],
	[48.,25.],[48.,27.],[35.,24.],[52.,27.],[32.,29.]]
const FRONTS := [
	[State.SCATTERED,State.OVERCAST,State.DRIZZLE,State.RAIN,State.CLEARING,State.CLEAR],
	[State.GUSTS,State.SCATTERED,State.OVERCAST,State.RAIN,State.THUNDER,State.RAIN,State.CLEARING,State.CLEAR],
	[State.SCATTERED,State.MIST,State.OVERCAST,State.CLEARING,State.CLEAR],
	[State.SCATTERED,State.GUSTS,State.COLD,State.CLEARING,State.CLEAR],
]

var state: int=State.CLEAR
var following: int=State.SCATTERED
var elapsed := 0.
var amplitude := 1.
var heading := .7
var next_heading := 1.18
var queue: Array = []
var unused: Array = [0,1,2,3]
var rng := RandomNumberGenerator.new()
var sample := PackedFloat32Array(PRESETS[State.CLEAR])
var blend := 0.

func _init(seed_value := 980613) -> void:
	rng.seed=seed_value
	# Let the new system show actual weather on an ordinary first free roam.
	queue.assign(FRONTS[0])
	queue.pop_front()
	unused.erase(0)

func step(dt: float) -> void:
	elapsed+=maxf(0.,dt)
	while elapsed>TIMING[state][0]*amplitude+TIMING[state][1]:
		elapsed-=TIMING[state][0]*amplitude+TIMING[state][1]
		state=following
		heading=next_heading
		next_heading+=rng.randf_range(-.52,.68)
		amplitude=rng.randf_range(.85,1.35)
		if queue.is_empty():
			if unused.is_empty():
				unused.assign([0,1,2,3])
			var use:=rng.randi_range(0,unused.size()-1)
			queue.assign(FRONTS[unused.pop_at(use)])
		following=int(queue.pop_front())
	var hold: float = TIMING[state][0]*amplitude
	blend=smoothstep(hold,hold+float(TIMING[state][1]),elapsed)
	for i in sample.size():
		sample[i]=lerpf(PRESETS[state][i],PRESETS[following][i],blend)

func wind_direction() -> Vector2:
	return Vector2.from_angle(lerpf(heading,next_heading,blend))

func preview(state_index: int) -> void:
	state=clampi(state_index,0,PRESETS.size()-1)
	following=State.CLEARING if state!=State.CLEARING else State.CLEAR
	elapsed=0.0
	amplitude=1.
	step(0.)
