extends "res://tests/civilian_population_test.gd"
## Runs the same walking and driving replay against both revisions. CPU-only
## physics cost on the current Godot runner, not GPU frame time or iPhone FPS.

var benchmarks := {}
func run() -> void:
	await super.run()
	report()

func telemetry() -> void:
	super.telemetry()
	if not route_telemetry or not is_instance_valid(scene) or not is_instance_valid(scene.civilians) or not is_instance_valid(scene.fleet):
		return
	var moving := scene.fleet.active!=null or scene.control.stick.length_squared()>.16
	if not moving:
		return
	var mode: String = "drive" if scene.fleet.active else "walk"
	if not benchmarks.has(mode):
		benchmarks[mode] = []
	benchmarks[mode].append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)

func report() -> void:
	for mode in ["walk","drive"]:
		var samples: Array = benchmarks.get(mode,[]).duplicate()
		if samples.is_empty():
			continue
		samples.sort()
		print("DISTRICT_BENCH mode=%s ticks=%d physics_p50=%.3fms physics_p95=%.3fms" % [
			mode,samples.size(),samples[floori(samples.size()*.50)],samples[floori(samples.size()*.95)]])
