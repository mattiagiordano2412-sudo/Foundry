extends "res://scripts/sandbox.gd"

const ChapterOne := preload("res://scripts/story/chapter_one.gd")
const StoryProgress := preload("res://scripts/story/prologue_progress.gd")
const LocationArt:= preload("res://scripts/ui/location_backdrop.gd")
const ArcParking:= preload("res://scripts/vehicles/arcipelago_parking.gd")
const ArcStreetEdges:= preload("res://scripts/island/arcipelago_street_edges.gd")
const ArcMainland:= preload("res://scripts/island/arcipelago_mainland.gd")
const ArcipelagoLinks:= preload("res://scripts/island/arcipelago_links.gd")
const IslandLoading:= preload("res://scripts/story/island_loading.gd")
const MARKET_PRACTICE_TRANSFER:= &"unhinged_market_practice"
const ShopRobbery:= preload("res://scripts/missions/shop_robbery.gd")
const ShopClaws:= preload("res://scripts/combat/claws.gd")
const HeistRun:= preload("res://scripts/missions/heist_run.gd")
const CivicSquareFinish:= preload("res://scripts/island/civic_square_finish.gd")
const Workfronts:= preload("res://scripts/island/workfronts.gd")
const WharfApproach:= preload("res://scripts/island/wharf_approach.gd")
const DistrictArrivals80:= preload("res://scripts/island/district_arrivals80.gd")
const ValleLink68:= preload("res://scripts/island/valle_link_68.gd")
const CivicMarketLink:= preload("res://scripts/island/civic_market_link.gd")
const LidoCitywall81:= preload("res://scripts/island/lido_citywall81.gd")
const LidoDistrict:= preload("res://scripts/island/lido_district.gd")
const MarinaLinks:= preload("res://scripts/island/marina_links.gd")
const MarinaArtEdge:= preload("res://scripts/island/marina_art_edge.gd")
const MarinaInland:= preload("res://scripts/island/marina_inland.gd")
const WestHillsArt:= preload("res://scripts/island/west_hills_art.gd")
const ValleySequence:= preload("res://scripts/island/valley_sequence.gd")
const ValleyConcrete:= preload("res://scripts/island/valley_concrete.gd")
const DepotFrontages:= preload("res://scripts/island/depot_frontages.gd")
const PortCourts78:= preload("res://scripts/island/port_courts78.gd")
const PortInland:= preload("res://scripts/island/port_inland.gd")
const PineThreshold:= preload("res://scripts/island/pine_threshold.gd")
const BoroughLanes:= preload("res://scripts/island/borough_lanes.gd")
const BoroughBlocks:= preload("res://scripts/island/borough_blocks.gd")
const MarinaCordai:= preload("res://scripts/island/marina_cordai.gd")
const AuditGroundFix:= preload("res://scripts/island/audit_ground_fix.gd")
const ConnectedBlocks78:= preload("res://scripts/island/connected_blocks78.gd")
const UrbanFabric76:= preload("res://scripts/graphics/urban_fabric76.gd")
const MarinaTransition77:= preload("res://scripts/island/marina_transition77.gd")
const MarinaPromenade79:= preload("res://scripts/island/marina_promenade79.gd")
const MarinaBasin82:= preload("res://scripts/island/marina_basin82.gd")
const CivicCenter86:= preload("res://scripts/island/civic_center86.gd")
const MarinaPlanarReflection:= preload("res://scripts/graphics/marina_planar_reflection.gd")
const MarinaWestQuarter:= preload("res://scripts/island/marina_west_quarter.gd")
const StreetArtNight:= preload("res://scripts/island/street_art_night.gd")
const MarketCourtArt:= preload("res://scripts/island/market_court_art.gd")
const ValleyEast:= preload("res://scripts/island/valley_east.gd")
const WeatherSystem:= preload("res://scripts/graphics/weather/weather.gd")
const SurfaceDressing:= preload("res://scripts/island/surface_dressing.gd")
const ForestSet:= preload("res://scripts/prologue/forest_set.gd")
const FreightStationArt:= preload("res://scripts/prologue/freight_set.gd")
const FreightStationRoad:= preload("res://scripts/prologue/freight_escape_route.gd")
const Outskirts:= preload("res://scripts/island/outskirts.gd")
const OutskirtsLayout:= preload("res://scripts/island/outskirts_layout.gd")
const MetroAtelier:= preload("res://scripts/island/metro_atelier.gd")
const Region:= preload("res://scripts/island/region.gd")
const DetailedRegion:= preload("res://scripts/island/street_finish.gd")
const ArtRegion:= preload("res://scripts/island/world_art_region.gd")
const Districts:= preload("res://scripts/island/districts.gd")
const Streetscape:= preload("res://scripts/island/streetscape.gd")
const Garage:= preload("res://scripts/vehicles/fleet.gd")
const IslandMap:= preload("res://scripts/island/minimap.gd")
const DayNight:= preload("res://scripts/graphics/day_night.gd")
const Population:= preload("res://scripts/civilians/population.gd")


const PARKING: Array[Vector4] =[
 Vector4(75, 0.0, 114, 0), Vector4(53, 0.08, -54, - 0.54),
 Vector4(100, 0.107, 116, PI), Vector4(-27, 0.08, 34, PI * 0.5),
 Vector4(-116.9, 0.08, 62.2, 0.28), Vector4(-141, 0, 96, 0),
 Vector4(-68, 0.09, -57.7, PI * 0.5), Vector4(-83, 0, 60, PI),
 Vector4(-89, 0, 80, 0), Vector4(-11, 0.08, 61, PI * 0.5),
 Vector4(-104, 0, -34, PI), Vector4(-95, 0, -85, 0),
 Vector4(-175.55, 0.215, -95.7, PI), Vector4(-18, 0, -114, PI * 0.5),
 Vector4(71, 0.0, 13, PI * 0.5),
]

const REGION_PARKING: Array[Vector4] =[
 Region.START_PARKING, Vector4(-1136, 1.56, -295, PI * 0.5),
 Vector4(-1074, 1.56, -215, - PI * 0.5), Vector4(1045, 1.56, 625, - PI * 0.5),
 Vector4(1260, 1.56, 708, PI * 0.5), Vector4(1387, 1.56, 885, PI * 0.5),
 Vector4(-1458, 9.0, 226, 0), Vector4(-922, 1.56, 797, PI * 0.5),
 Vector4(166, 1.56, 602, PI), Vector4(-321, 1.56, 583, 0),
 Vector4(-1145, 1.56, -450, PI * 0.5), Vector4(-1244, 1.56, -532, - PI * 0.5),
 Vector4(-1655.55, 1.615, -895.7, PI), Vector4(658, 38.17, -455, PI * 0.5),
 Vector4(822, 1.56, 300, PI * 0.5),
]

@export var legacy_layout:= false
var island: Districts
var dawn_set: Node3D
var surface_detail: Node3D
var fleet: Garage
var heist: HeistRun
var shop_robbery: ShopRobbery
var chapter: ChapterOne
var freight_platform: Node3D
var freight_arrival: Node3D
var market_camera_lock:= false
var location_sample_time:= 0.0
var minimap: Control
var civilians: Population
var day_night: DayNight
var weather: WeatherSystem
var outskirts: Outskirts
var unified_world:= false
var mobile_profile:= false
var battery_saver:= false
var previous_fps: int
var previous_scale: float
var previous_msaa: Viewport.MSAA
var previous_lod_threshold: float

func _ready() -> void:
 legacy_layout = wants_legacy_layout()
 unified_world = not legacy_layout and scene_file_path != "res://scenes/prologue/prologue.tscn"
 mobile_profile = OS.has_feature("mobile") or "--island-mobile" in OS.get_cmdline_user_args()
 previous_fps = Engine.max_fps
 previous_scale = get_viewport().scaling_3d_scale
 previous_msaa = get_viewport().msaa_3d
 previous_lod_threshold = get_viewport().mesh_lod_threshold
 if mobile_profile:
  settings = settings.duplicate()
  settings.low_power = true
 home = Vector3(-106.3, 0.1, -33.5) if legacy_layout else Region.START
 home_yaw = PI
 initial_training = 0
 spawn_limit = Rect2(-133, -98, 103, 114) if legacy_layout else Region.CITY_GRID.grow(10)
 alternative_scene = "res://scenes/hood/pine_creek_hood.tscn"
 hud.map_heading = "UNHINGED"
 hud.alternate_map_title = "" if unified_world or scene_file_path == "res://scenes/prologue/prologue.tscn" else "Vai a Metropoli"
 if legacy_layout:
  alternative_scene = "res://scenes/island/unhinged.tscn"
 if unified_world:
  hud.map_heading = "UNHINGED / MONDO APERTO"
 await super._ready()
 if unified_world and get_scene_file_path() != "res://scenes/prologue/prologue.tscn":
  MarinaPlanarReflection.install_on.call_deferred(stage, island, mobile_profile or settings.low_power)
 apply_power_mode()
 if is_instance_valid(surface_detail):
  surface_detail.mount(island, hero, mobile_profile or settings.low_power)
 fleet = Garage.new()
 fleet.name = "Fleet"
 stage.add_child(fleet)
 fleet.surface_map.record_features(island.map_features)
 fleet.install_at(fleet_placements(), hero, camera, hud, control, false, unified_world)
 if unified_world and get_scene_file_path() != "res://scenes/prologue/prologue.tscn" and not fleet.cars.is_empty():
  fleet.cars[0].enable_damage_trial()
 if unified_world and is_instance_valid(outskirts):
  fleet.register_parked_slots(free_parking_slots(), mobile_profile or settings.low_power)
 if get_scene_file_path() != "res://scenes/prologue/prologue.tscn" and "--empty" not in OS.get_cmdline_user_args():
  civilians = Population.new()
  stage.add_child(civilians)
  civilians.install(&"unified" if unified_world else(&"compact" if legacy_layout else &"metro"), hero, fleet, island, mobile_profile or settings.low_power)
  hud.civilian_horn = true
 if get_scene_file_path() != "res://scenes/prologue/prologue.tscn":
  day_night = DayNight.new()
  stage.add_child(day_night)
  day_night.install(island, main_light, hero, civilians, mobile_profile or settings.low_power)
  if unified_world and day_night.installed:
   weather = WeatherSystem.new()
   stage.add_child(weather)
   weather.install(day_night, hero, fleet, hud, settings, mobile_profile or settings.low_power)
   hud.add_weather_controls()
 minimap = IslandMap.new()
 hud.add_child(minimap)
 minimap.setup(island, hero, hud)
 if unified_world:
  install_port_heist()
  install_shop_robbery()
  if wants_chapter() and is_instance_valid(freight_platform) and is_instance_valid(freight_arrival):
   chapter = ChapterOne.new()
   stage.add_child(chapter)
   chapter.install(self, freight_platform, freight_arrival)
  if admin_enabled and is_instance_valid(shop_robbery):
   hud.add_market_shortcut()
   if get_tree().has_meta(MARKET_PRACTICE_TRANSFER):
    get_tree().remove_meta(MARKET_PRACTICE_TRANSFER)
    open_market_practice()
 hud.subheading.text = "Isola in pausa"
 var cover:= IslandLoading.current(get_tree())
 if unified_world and is_instance_valid(cover):
  cover.stage("Ultimi preparativi", 100)

  await get_tree().physics_frame
  await get_tree().process_frame
  cover.complete()

func wants_chapter() -> bool:
 if not unified_world or get_tree().has_meta(MARKET_PRACTICE_TRANSFER) or "--story-robbery-preview" in OS.get_cmdline_user_args():
  return false
 var cover := IslandLoading.current(get_tree())
 return StoryProgress.launch_scene() == StoryProgress.WORLD or (is_instance_valid(cover) and cover.unlock_on_success)

func free_parking_slots() -> Array[Dictionary]:
 var slots: Array[Dictionary] = island.parking_candidates.duplicate()
 slots.append_array(outskirts.extra_parking())
 slots.append_array(island.metropolis_curb_parking())
 slots.append_array(ArcParking.collect(island, slots, fleet.cars))
 return slots

func install_port_heist() -> void:
 var courts:= island.get_node_or_null("PortCourts78")
 if courts == null:
  return
 var sites: Array = courts.get_meta("port_courts78",[])
 var retificio: Dictionary = {}
 var deposito: Dictionary = {}
 for site: Dictionary in sites:
  if site.name == "RETIFICIO DEL GOLFO":
   retificio = site
  elif site.name == "DEPOSITO DELLE VELE":
   deposito = site
 if retificio.is_empty() or deposito.is_empty():
  return

 var offer:=(retificio.walk as Vector2).lerp(retificio.front, 0.06)
 var pickup:=(deposito.front as Vector2).lerp(deposito.walk, 0.22)
 var exit:=(retificio.walk as Vector2) + Vector2(-5.0, 2.4)
 var locations:= PackedVector3Array()
 for site: Vector2 in[offer, pickup, exit]:
  locations.append(island.at(site) + Vector3.UP * 0.15)
 start_port_heist(locations)

func start_port_heist(locations: PackedVector3Array, escape_seconds:= 75.0) -> void:
 heist = HeistRun.new()
 heist.name = "PortHeist"
 stage.add_child(heist)
 if not heist.configure("Il carico delle Vele", locations,["Retificio del Golfo", "Deposito delle Vele", "Varco del Retificio"], escape_seconds):
  heist.queue_free()
  heist = null
  return
 minimap.objective = heist.objective
 minimap.objective_label = heist.map_label()

func install_shop_robbery() -> void:
 if not is_instance_valid(outskirts) or not is_instance_valid(outskirts.town):
  return
 shop_robbery = ShopRobbery.new()
 shop_robbery.name = "FuelShopRobbery"
 stage.add_child(shop_robbery)
 var preview: bool = "--story-robbery-preview" in OS.get_cmdline_user_args()
 shop_robbery.install(outskirts.town.global_transform * outskirts.town.fuel_store_frame(), preview)
 if preview:
  home = shop_robbery.world_point(&"entry") + Vector3.UP * 0.15
  home_yaw = robbery_entry_yaw()
  hero.reset_at(home)
  camera.reset_shot(home + Vector3.UP * camera.target_height, home_yaw, - 0.21)

func robbery_entry_yaw() -> float:
 var inward:= - shop_robbery.global_basis.z
 return atan2(inward.x, inward.z)

func open_market_practice() -> void:
 if not admin_enabled or not is_instance_valid(shop_robbery):
  return
 if wave_state != 0:
  stop_waves()
 if is_instance_valid(heist):
  heist.fail("Incarico interrotto per la prova.")
 var entry:= shop_robbery.world_point(&"entry") + Vector3.UP * 0.15
 if is_instance_valid(fleet):
  fleet.leave_to(entry)
 admin = false
 paused = false
 get_tree().paused = false
 Engine.time_scale = 1.0
 hero.reset_at(entry)
 var facing:= robbery_entry_yaw()
 hero.rotation.y = facing
 hero.show()
 hero.set_physics_process(true)
 hud.release_all()
 control.discard_transient()
 control.touch_running = false
 control.blocked = false
 control.focus()
 hud.show_panels(false, false)
 camera.reset_shot(entry + Vector3.UP * camera.target_height, facing, - 0.21)
 if is_instance_valid(chapter):
  chapter.enter_debug_rehearsal()
 shop_robbery.restart_practice()

func begin_robbery_after_van_crash() -> bool:
 return is_instance_valid(shop_robbery) and shop_robbery.begin_after_van_crash()

func set_market_camera_lock(enabled: bool) -> void:
 if market_camera_lock == enabled:
  return
 market_camera_lock = enabled
 hud.release_all()
 control.discard_transient()
 control.touch_running = false
 control.blocked = enabled or paused or admin or wave_state == 3
 control.focus()
 hud.visible = not enabled
 hud.set_process_input(not enabled)
 if enabled:
  hero.combat.clear_intent()

func update_heist(delta: float) -> void:
 var requested:= control.take(&"mission")
 var usable:= not paused and not admin and wave_state == 0 and hero.health > 0.0
 var replay := is_instance_valid(shop_robbery) and shop_robbery.preview and shop_robbery.is_engaged()
 if is_instance_valid(chapter):
  chapter.set_story_hud_visible(usable and not replay)
 if is_instance_valid(shop_robbery):
  shop_robbery.set_frozen(not usable)
  if hero.health <= 0.0:
   shop_robbery.cancel()
  set_market_camera_lock(shop_robbery.cinematic_active())
 if not usable:
  hud.set_mission_grapple(Vector2(-1.0, -1.0))
  hud.set_mission_brief([])
  return
 var on_foot:= not is_instance_valid(fleet.active)
 var actor: Node3D = hero if on_foot else fleet.active
 if is_instance_valid(minimap):
  minimap.actor_override = fleet.active if not on_foot else null
 var at:= actor.global_position
 var armed:= hero.claws.state == ShopClaws.State.EXTENDED
 if not replay and is_instance_valid(chapter) and chapter.advance(delta, at, on_foot, requested):
  return
 if is_instance_valid(shop_robbery):
  shop_robbery.advance(delta, at, on_foot, armed)
  var previously_locked:= market_camera_lock
  set_market_camera_lock(shop_robbery.cinematic_active())
  if market_camera_lock:
   hud.set_mission_grapple(Vector2(-1.0, -1.0))
   hud.set_mission_brief([])
   return
  if previously_locked:
   requested = false
  var port_busy:= is_instance_valid(heist) and heist.phase in[HeistRun.Phase.PICKUP, HeistRun.Phase.ESCAPE]
  if(not port_busy or shop_robbery.is_engaged()) and shop_robbery.uses_hud(at):
   if requested:
    var previous:= shop_robbery.phase
    if shop_robbery.press(at, on_foot, armed) and previous != ShopRobbery.Phase.GRAPPLE and shop_robbery.phase == ShopRobbery.Phase.GRAPPLE:
     hero.claws.wanted = false
     hero.combat.clear_intent()
     hero.combat.request_mode_switch()
     control.cancel_attack()
   minimap.objective = shop_robbery.objective if shop_robbery.is_engaged() else null
   minimap.objective_label = shop_robbery.map_label()
   hud.set_mission_grapple(shop_robbery.grapple_display())
   hud.set_mission_brief(shop_robbery.brief(at, on_foot, armed))
   return
 hud.set_mission_grapple(Vector2(-1.0, -1.0))
 if is_instance_valid(heist):
  heist.advance(delta)
  if requested: heist.press(at, on_foot)
  minimap.objective = null if heist.phase == HeistRun.Phase.COMPLETE else heist.objective
  minimap.objective_label = heist.map_label()
  hud.set_mission_brief(heist.brief(at, on_foot))

func build_arena() -> void:
 stage.name = "IslandStage"
 stage.set_meta(&"ground_navigation_only", legacy_layout)
 if not legacy_layout:
  stage.set_meta(&"navigation_bake_bounds", Region.CITY_GRID.grow(15))
 stage.set_meta(&"async_navigation_bake", true)
 island = Streetscape.new() if legacy_layout else(ArtRegion.new() if unified_world else DetailedRegion.new())
 island.name = "Districts"
 island.lean_rendering = mobile_profile
 stage.add_child(island)
 island.detailed = not "--island-blockout" in OS.get_cmdline_user_args()
 if unified_world:
  island.set_meta(&"unified_outskirts", true)
  island.reserved_lots.append(OutskirtsLayout.PARCEL)
  island.reserved_lots.append(Rect2(654, 557, 172, 156))
 if unified_world:
  surface_detail = SurfaceDressing.new()
  stage.add_child(surface_detail)
  island.detail_dressing = surface_detail
 var intro:= scene_file_path == "res://scenes/prologue/prologue.tscn"
 if intro or unified_world:
  island.set_meta(&"dawn_canopy_slot", true)
 if unified_world and not intro:
  island.begin_tree_review()
 var cover:= IslandLoading.current(get_tree())
 if unified_world and is_instance_valid(cover):
  island.cooperative_build = true
  cover.stage("Terreno e collegamenti", 12)
  await island.world_slice(true)
 main_light = await island.build_world()
 if unified_world: ArcipelagoLinks.reserve_approaches(island)
 if is_instance_valid(cover): cover.stage("Strade e quartieri", 28)
 if unified_world: await island.world_slice(true)
 await island.assemble()
 if is_instance_valid(cover): cover.stage("Dettagli della mappa", 53)
 if island.has_meta(&"dawn_canopy_slot"):
  island.remove_meta(&"dawn_canopy_slot")
 if intro or unified_world:
  dawn_set = ForestSet.new()
  stage.add_child(dawn_set)
  dawn_set.build(island, mobile_profile, intro)
 if unified_world:
  outskirts = Outskirts.new()
  outskirts.attach_to(island, mobile_profile or settings.low_power)
  var access:= FreightStationRoad.new()
  stage.add_child(access)
  access.plan(island)
  access.build_guidance()
  freight_arrival = access.arrival
  freight_platform = FreightStationArt.new()
  stage.add_child(freight_platform)
  freight_platform.setup(float(island.ground(FreightStationRoad.STATION)), false)
  freight_platform.dress_rail_verge(island, mobile_profile)
  freight_platform.set_train_visible(false)
  island.record("SCALO MERCI", &"struttura", island.at(FreightStationRoad.STATION))
 if get_scene_file_path() != "res://scenes/prologue/prologue.tscn":
  MetroAtelier.attach(island, mobile_profile or settings.low_power)
  if unified_world:
   await island.world_slice()
   CivicSquareFinish.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   Workfronts.connect_workfronts(island, mobile_profile or settings.low_power)
   await island.world_slice()
   WharfApproach.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   island.lido_cityfront()
   await island.world_slice()
   LidoDistrict.install(island, mobile_profile or settings.low_power)
   await island.world_slice()
   MarinaLinks.install(island, mobile_profile or settings.low_power)
   await island.world_slice()
   island.set_meta(&"marina_curated_basin82", true)
   await island.world_slice()
   MarinaArtEdge.install(island, mobile_profile or settings.low_power)
   await island.world_slice()
   MarinaBasin82.rebuild_original_harbor(island, mobile_profile or settings.low_power)
   await island.world_slice()
   MarinaInland.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   MarinaBasin82.rebuild_inland(island, mobile_profile or settings.low_power)
   await island.world_slice()
   WestHillsArt.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   ValleySequence.install(island, mobile_profile or settings.low_power)
   await island.world_slice()
   ValleyConcrete.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   ValleyEast.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   ValleLink68.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   DepotFrontages.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   PortInland.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   await PortCourts78.install_courts(island, mobile_profile or settings.low_power)
   await island.world_slice()
   PineThreshold.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   BoroughLanes.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   BoroughBlocks.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   MarinaCordai.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   AuditGroundFix.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   await MarinaWestQuarter.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   await MarinaTransition77.install_transition(island, mobile_profile or settings.low_power)
   await island.world_slice()
   await MarinaPromenade79.install_bay(island, mobile_profile or settings.low_power)
   await island.world_slice()
   await island.world_slice()
   StreetArtNight.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   MarketCourtArt.install(island, mobile_profile or settings.low_power)
   await island.world_slice()
   CivicMarketLink.attach(island, mobile_profile or settings.low_power)
   await island.world_slice()
   island.finish_outer_town73()
   await island.world_slice()
   await LidoCitywall81.install_citywall(island, mobile_profile or settings.low_power)
   await island.world_slice()
   await MarinaBasin82.install_basin(island, mobile_profile or settings.low_power)
   await island.world_slice()
   await DistrictArrivals80.install_arrivals(island, mobile_profile or settings.low_power)
   await island.world_slice()
   await ConnectedBlocks78.attach(island)

   await island.world_slice()
   await CivicCenter86.mount_civic86(island, mobile_profile or settings.low_power)
   await island.world_slice()
   if is_instance_valid(cover): cover.stage("Superfici, luci e veicoli", 85)
   await ArcMainland.install(island)
   island.finish_tree_review()
   await UrbanFabric76.mount(island)
   await ArcStreetEdges.install(island)
 if unified_world:
  await ArcipelagoLinks.install(island)
 prepare_island()

func prepare_island() -> void:
 pass

func wants_legacy_layout() -> bool:
 return legacy_layout or "--island-legacy" in OS.get_cmdline_user_args()

func fleet_placements() -> Array[Vector4]:
 if legacy_layout:
  return PARKING
 var positions:= regional_parking()
 if unified_world and is_instance_valid(outskirts):
  positions.append_array(outskirts.parking())
  var story_entry: Variant = island.get_meta(&"story_motel_entry", Vector3.INF)
  if story_entry is Vector3 and story_entry.is_finite() and wants_chapter():
   for offset in [-9.1, 5.2]:
    var spot := Vector2(story_entry.x + offset, story_entry.z - 4.0)
    positions.append(Vector4(spot.x, island.road_height(spot, 10.0) + .17, spot.y, PI))
 return positions

func regional_parking() -> Array[Vector4]:
 var positions:= REGION_PARKING.duplicate()
 for index in positions.size():
  if index == 12:
   continue
  var spot: Vector4 = positions[index]
  spot.y = island.road_height(Vector2(spot.x, spot.z), 10) + 0.14
  positions[index] = spot
 return positions

func apply_power_mode() -> void:
 var reduced:= settings.low_power

 Engine.max_fps = 30 if(battery_saver if mobile_profile else reduced) else 60
 get_viewport().scaling_3d_scale = 0.76 if reduced else 1.0
 get_viewport().msaa_3d = Viewport.MSAA_DISABLED if reduced else previous_msaa
 get_viewport().mesh_lod_threshold = 3.0 if reduced else previous_lod_threshold
 RenderingServer.directional_shadow_atlas_set_size(1024 if reduced else 2048, true)
 main_light.directional_shadow_max_distance = 31.0 if reduced else 108.0
 main_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if reduced else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
 if is_instance_valid(camera.camera):
  camera.camera.far =(325.0 if reduced else 560.0) if legacy_layout else(570.0 if reduced else 2150.0)

func _exit_tree() -> void:
 if not is_inside_tree():
  return
 Engine.max_fps = previous_fps
 get_viewport().scaling_3d_scale = previous_scale
 get_viewport().msaa_3d = previous_msaa
 get_viewport().mesh_lod_threshold = previous_lod_threshold
 RenderingServer.directional_shadow_atlas_set_size(int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")), true)

func _physics_process(delta: float) -> void:
 if scene_initializing: return
 if is_instance_valid(hud) and bool(hud.get_meta(&"campaign_map_open", false)): return
 super._physics_process(delta)
 update_heist(delta)
 if not paused:
  location_sample_time -= delta
  if location_sample_time <= 0.0:
   remember_location()
   location_sample_time = 0.5
 if is_instance_valid(hud):
  hud.set_water_ui(hero.swimming and is_instance_valid(fleet) and not is_instance_valid(fleet.active))
 if not paused and fleet and not fleet.active and not is_instance_valid(hero.water_gameplay) and hero.position.y < water_level() - 0.05:
  reset_player()

func reset_player() -> void:
 if is_instance_valid(shop_robbery):
  shop_robbery.cancel()
 set_market_camera_lock(false)
 if is_instance_valid(heist):
  heist.fail("Incarico interrotto. Torna al Retificio.")
 if fleet:
  fleet.leave_to(home)
 super.reset_player()
 if is_instance_valid(chapter):
  chapter.on_world_respawn()

func remember_location() -> void:
 if scene_initializing or not is_instance_valid(hero) or not is_instance_valid(hud):
  return
 var position_now: Vector3 = hero.global_position
 if is_instance_valid(fleet) and is_instance_valid(fleet.active):
  position_now = fleet.active.global_position
 var layout:= &"prologue" if scene_file_path == "res://scenes/prologue/prologue.tscn" else(&"compact" if legacy_layout else &"world")
 var zone: StringName = island.location_art(position_now) if island.has_method("location_art") else LocationArt.zone_at(position_now, layout)
 hud.pause_location = zone
 LocationArt.remember(zone)

func _notification(what: int) -> void:
 if what in[NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]:
  remember_location()

func handle(cmd: String) -> void:
 if cmd == "power" and mobile_profile:
  battery_saver = not battery_saver
  apply_power_mode()
  return
 if market_camera_lock:
  return
 if cmd in["pause", "main_menu"]:
  remember_location()
 if cmd == "practice_market":
  if admin_enabled and admin and not paused and unified_world:
   open_market_practice()
  return
 if cmd == "mission":
  if not paused and not admin:
   control.push(&"mission")
  return
 if is_instance_valid(weather) and settings.enable_admin and cmd in["weather_preview", "weather_auto"]:
  if cmd == "weather_auto":
   weather.automatic()
  else:
   weather.preview(posmod(weather.visual_mode + 1, WeatherSystem.Front.NAMES.size()), true)
  return
 if unified_world and cmd in["change_map", "switch_island"]:
  return
 if cmd != "switch_island":
  super.handle(cmd)
  return
 if paused and get_tree().current_scene == self:
  get_tree().paused = false
  Engine.time_scale = 1.0
  var path:= "res://scenes/island/unhinged.tscn" if legacy_layout else "res://scenes/island/unhinged_compact.tscn"
  get_tree().call_deferred(&"change_scene_to_file", path)



func water_level() -> float:
 return island.SEA_LEVEL
