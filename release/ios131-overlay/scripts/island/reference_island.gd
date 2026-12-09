extends "res://scripts/island/island.gd"
const OasisMotel := preload("res://scripts/story/chapter_one_oasis.gd")
const TidalRegion:= preload("res://scripts/island/reference_region.gd")
const HoodCampaign:= preload("res://scripts/island/hood_density_campaign.gd")
const FactionSites:= preload("res://scripts/island/story_faction_bases.gd")
const DistrictParking:= preload("res://scripts/vehicles/district_parking.gd")
const StreetInfill:= preload("res://scripts/island/street_infill.gd")
const DowntownVenue:= preload("res://scripts/island/downtown_story_venue.gd")

const WaterGameplay:= preload("res://scripts/island/water_gameplay.gd")
var water_gameplay: Node

func _ready() -> void:
 await super._ready()
 if not(island is TidalRegion) or not is_instance_valid(fleet):
  return
 water_gameplay = WaterGameplay.new()
 water_gameplay.name = "CoastalWaterGameplay"
 stage.add_child(water_gameplay)
 water_gameplay.setup(island, water_level(), outskirts.town if is_instance_valid(outskirts) else null)
 hero.water_gameplay = water_gameplay
 fleet.water_gameplay = water_gameplay

func build_arena() -> void:
 if not unified_world:
  await super.build_arena()
  return
 stage.name = "IslandStage"
 var region:= TidalRegion.new()
 island = region
 region.name = "Districts"
 region.lean_rendering = mobile_profile
 region.set_meta(&"unified_outskirts", true)
 stage.add_child(region)
 var cover:= IslandLoading.current(get_tree())
 if is_instance_valid(cover):
  region.cooperative_build = true
  cover.stage("Coste e attraversamenti", 12)
  await region.world_slice(true)
 var p:= region.chart_point(390, 255)
 home = Vector3(p.x, 1.8, p.y)
 spawn_limit = Rect2(p - Vector2(100, 75), Vector2(200, 150))
 stage.set_meta(&"navigation_bake_bounds", spawn_limit)
 stage.set_meta(&"async_navigation_bake", true)
 main_light = await region.build_world()
 if is_instance_valid(cover):
  cover.stage("Pine Creek e Hood", 68)
  await region.world_slice(true)
 outskirts = Outskirts.new()
 outskirts.attach_to(region, mobile_profile)
 HoodCampaign.install(region)
 FactionSites.attach(region, mobile_profile)
 DowntownVenue.attach(region)
 StreetInfill.attach(region)
 var campaign_pins: Array = region.get_meta(&"reference_pins",[]).duplicate()
 campaign_pins.append([FactionSites.DUKE, "Duke"])
 campaign_pins.append([FactionSites.SWAN, "Servizi"])
 campaign_pins.append([Vector2(DowntownVenue.CENTER.x, DowntownVenue.CENTER.z), "Galleria"])
 region.set_meta(&"reference_pins", campaign_pins)
 var freight:= FreightStationArt.new()
 stage.add_child(freight)
 freight.setup(1.4, false)
 freight.global_position = region.at(region.chart_point(307, 87))
 freight.set_train_visible(false)
 if wants_chapter():
  freight_platform = freight
  freight_arrival = Marker3D.new()
  freight_arrival.name = "StoryFreightArrival"
  stage.add_child(freight_arrival)
  freight_arrival.global_position = region.at(Vector2(-1938.0, -806.8))
  var motel := OasisMotel.new()
  motel.name = "OasisStoryMotel"
  stage.add_child(motel)
  motel.dress(region, region.at(Vector2(-1917.8, -782.0)), Vector3(0, 0, -1))
 if is_instance_valid(cover):
  cover.stage("Missioni e veicoli", 86)
  await region.world_slice(true)

func regional_parking() -> Array[Vector4]:
 if island is TidalRegion:
  return island.public_parking.duplicate()
 return super.regional_parking()

func free_parking_slots() -> Array[Dictionary]:
 if island is TidalRegion:
  var slots: Array[Dictionary] = outskirts.extra_parking()
  slots.append_array(island.parking_candidates)
  var extra:= DistrictParking.plan(island, slots, fleet.cars)
  slots.append_array(extra)
  if wants_chapter():
   fleet.parked_vehicle_added.connect(OasisMotel.relocate_freight_slot.bind(fleet))
  return slots
 return super.free_parking_slots()

func install_port_heist() -> void:
 if not island is TidalRegion:
  super.install_port_heist()
  return

 var walk:= PackedVector3Array()
 for q: Vector2 in[Vector2(218.7, 69.2), Vector2(224, 72), Vector2(234, 72), Vector2(243, 69),
   Vector2(252, 68), Vector2(263, 67), Vector2(274, 67), Vector2(284, 67),
   Vector2(295, 66.4), Vector2(302.7, 65.2)]:
  walk.append(island.at(TidalRegion.chart_point(q.x, q.y)) + Vector3.UP * 0.15)
 island.set_meta(&"port_public_walk", walk)
 var return_length:= 0.0
 for i in range(2, walk.size()):
  return_length += walk[i - 1].distance_to(walk[i])

 start_port_heist(PackedVector3Array([walk[0], walk[-1], walk[1]]), ceilf(return_length / 2.4) + 18.0)

func water_level() -> float:
 return TidalRegion.SEA if island is TidalRegion else super.water_level()

func fall_limit() -> float:
 if is_instance_valid(water_gameplay):
  return water_level() - 19.0
 return water_level() - 0.65 if island is TidalRegion else super.fall_limit()
