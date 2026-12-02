extends SceneTree

var arena: Node3D
var rendered := false
var collecting := false
var last_frame := 0
var frame_lengths: Array[float] = []

func _initialize() -> void:
	rendered = DisplayServer.get_name()!="headless"
	process_frame.connect(sample_frame)
	call_deferred(&"run")

func sample_frame() -> void:
	if not collecting:
		return
	var now := Time.get_ticks_usec()
	if last_frame>0:
		frame_lengths.append(float(now-last_frame)/1000.0)
	last_frame = now

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func measure(population: int, sample_steps: int) -> bool:
	arena.handle("reset")
	var quantity: int
	if population>1:
		quantity = arena.spawner.rivals(population)
	else:
		quantity = arena.spawner.spawn(1,&"brawler",&"hostile")
	if quantity!=population:
		push_error("Unexpected sample population")
		return false
	await frames(120)
	var physics: Array[float] = []
	frame_lengths.clear()
	last_frame = 0
	collecting = true
	var start := Time.get_ticks_usec()
	var begin_process := Engine.get_process_frames()
	for i in sample_steps:
		await physics_frame
		physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
	collecting = false
	var elapsed := float(Time.get_ticks_usec()-start)/1000000.0
	var rate := (Engine.get_process_frames()-begin_process)/maxf(elapsed,.001)
	physics.sort()
	frame_lengths.sort()
	print("%d,%s,%.2f,%.3f,%.3f,%.3f" % [population,"rendered" if rendered else "headless",rate,
		percentile(frame_lengths,.50),percentile(frame_lengths,.95),percentile(physics,.95)])
	return true

func percentile(values: Array[float], part: float) -> float:
	return 0.0 if values.is_empty() else values[clampi(ceili(values.size()*part)-1,0,values.size()-1)]

func run() -> void:
	arena = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	arena.settings.sound = false
	await frames(12)
	print("npc,mode,process_hz,frame_p50_ms,frame_p95_ms,physics_p95_ms")
	for count in [1,5,10,20]:
		if not await measure(count,260):
			quit(1)
			return
	quit()
