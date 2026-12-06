extends CanvasLayer
## Persistent cover while the single connected world is constructed. Keep input
## moving through the event loop, but never into a partially built stage.
const C := preload("res://scripts/ui/cemento_theme.gd")
const BACKDROP := preload("res://assets/ui/cemento/title_backdrop.webp")
const KEY := &"unhinged_island_loader"
const ISLAND := "res://scenes/island/unhinged.tscn"
const Progress := preload("res://scripts/story/prologue_progress.gd")
var status: Label
var meter: ProgressBar
var detail := ""
var dots := 0.0
var resume_paused := false
var unlock_on_success := false

static func open(tree: SceneTree, market := false, save_island := false) -> bool:
	if tree.has_meta(KEY):
		return false
	var cover:=new()
	cover.resume_paused=tree.paused
	cover.unlock_on_success=save_island
	tree.set_meta(KEY,cover)
	tree.root.add_child.call_deferred(cover)
	cover.load_island.call_deferred(market)
	return true

static func current(tree: SceneTree) -> Node:
	return tree.get_meta(KEY) if tree.has_meta(KEY) else null

func _ready() -> void:
	layer=150
	process_mode=Node.PROCESS_MODE_ALWAYS
	var shade:=ColorRect.new()
	shade.color=C.BACK
	shade.theme=C.build()
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art:=TextureRect.new()
	art.texture=BACKDROP
	art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate.a=.32
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	shade.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column:=VBoxContainer.new()
	column.custom_minimum_size.x=260
	column.add_theme_constant_override(&"separation",12)
	center.add_child(column)
	var title:=Label.new()
	title.text="UNHINGED"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override(&"font",C.DISPLAY)
	title.add_theme_font_size_override(&"font_size",62)
	column.add_child(title)
	status=Label.new()
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_override(&"font",C.BODY)
	column.add_child(status)
	meter=ProgressBar.new()
	meter.show_percentage=false
	meter.custom_minimum_size.y=7
	column.add_child(meter)
	stage("Caricamento dell’isola",4)

func stage(caption: String, value: float) -> void:
	detail=caption
	status.text=caption+"…"
	meter.value=maxf(meter.value,value)

func _process(delta: float) -> void:
	if is_instance_valid(status):
		dots=fposmod(dots+delta*3.0,3.0)
		status.text=detail+".".repeat(1+int(dots))

func load_island(market: bool) -> void:
	# Leave one full frame for the cover to appear even on a warm cache.
	await get_tree().process_frame
	await get_tree().process_frame
	var request:=ResourceLoader.load_threaded_request(ISLAND,"PackedScene")
	if request!=OK:
		fail()
		return
	var state:=ResourceLoader.load_threaded_get_status(ISLAND)
	while state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		state=ResourceLoader.load_threaded_get_status(ISLAND)
	if state!=ResourceLoader.THREAD_LOAD_LOADED:
		fail()
		return
	var packed:=ResourceLoader.load_threaded_get(ISLAND) as PackedScene
	if packed==null:
		fail()
		return
	if market:
		get_tree().set_meta(&"unhinged_market_practice",true)
	get_tree().paused=false
	Engine.time_scale=1.0
	if get_tree().change_scene_to_packed(packed)!=OK:
		fail()

func fail() -> void:
	var tree:=get_tree()
	if tree.has_meta(&"unhinged_market_practice"):
		tree.remove_meta(&"unhinged_market_practice")
	tree.paused=resume_paused
	stage("Impossibile caricare l’isola",100)
	await tree.create_timer(1.25,true,false,true).timeout
	complete(false)

func complete(success := true) -> void:
	var tree:=get_tree()
	if success and unlock_on_success:
		var result:=Progress.unlock_island()
		if result!=OK: push_warning("Impossibile salvare lo sblocco dell’isola")
	if tree.has_meta(KEY):
		tree.remove_meta(KEY)
	queue_free()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventKey or event is InputEventMouse:
		get_viewport().set_input_as_handled()
