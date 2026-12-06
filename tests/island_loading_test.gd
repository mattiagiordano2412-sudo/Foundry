extends SceneTree
const Loading := preload("res://scripts/story/island_loading.gd")
const Progress := preload("res://scripts/story/prologue_progress.gd")
const Encounter := preload("res://scripts/missions/shop_robbery.gd")
var failures:=0
func _initialize() -> void: run.call_deferred()
func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures+=int(not ok)
func run() -> void:
	var market:=not "--check-skip" in OS.get_cmdline_user_args()
	var start:=Time.get_ticks_msec()
	change_scene_to_file(Progress.PROLOGUE)
	await scene_changed
	var prologue:=current_scene
	prologue.settings.sound=false
	prologue.handle("pause")
	prologue.handle("practice_market" if market else "skip_prologue")
	var cover:=Loading.current(self)
	expect(is_instance_valid(cover),"button immediately schedules one loading overlay")
	expect(not Loading.open(self),"duplicate taps cannot queue a second map build")
	var clock:=Time.get_ticks_msec()
	var previous:=clock
	var longest:=0
	var progressed:=0
	var first_progress:=0
	var stage_events:=[]
	var always:=true
	while is_instance_valid(Loading.current(self)) and Time.get_ticks_msec()-clock<130000:
		await process_frame
		var now:=Time.get_ticks_msec()
		longest=maxi(longest,now-previous)
		previous=now
		if is_instance_valid(cover) and is_instance_valid(cover.meter):
			progressed+=1
			var stage: String=cover.detail
			if stage not in stage_events: stage_events.append(stage)
			if first_progress==0: first_progress=now-clock
		if is_instance_valid(current_scene) and current_scene!=prologue and is_instance_valid(Loading.current(self)) and current_scene.scene_initializing:
			always=always and current_scene.hero.get_parent()==null
	var world:=current_scene
	expect(not has_meta(Loading.KEY) and is_instance_valid(world) and world!=prologue and world.unified_world,
		"loading completes in a single unified island")
	expect(progressed>30 and stage_events.size()>=4 and first_progress<1000,"loading cover appears quickly and receives frames at each real phase")
	expect(always,"player isn't injected into partially constructed geometry")
	expect(longest<2100,"no single map stage chokes the loop for multiple seconds")
	if is_instance_valid(world) and world!=prologue:
		expect(has_meta(&"unhinged_market_practice")==false,"request token consumed once")
		if market:
			expect(world.shop_robbery.phase==Encounter.Phase.WITNESS and world.hero.global_position.distance_to(world.shop_robbery.world_point(&"entry"))<1.0,
				"market action brings player to active robbery")
		else:
			expect(world.shop_robbery.phase==Encounter.Phase.DORMANT and Progress.launch_scene()==Progress.WORLD,
				"skip loads normal island and remembers the selection")
	print("LOADING_RESULT market=",market," startup_ms=",clock-start," transition_ms=",previous-clock," max_frame_ms=",longest," responsive_frames=",progressed," phases=",stage_events," failures=",failures)
	await process_frame
	await process_frame
	unload_current_scene()
	await process_frame
	quit(failures)
