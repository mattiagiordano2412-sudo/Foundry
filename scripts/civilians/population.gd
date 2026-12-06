extends Node3D
## Ambient population and witness reactions in free roam.

const SiteProps := preload("res://scripts/graphics/site_props.gd")
const Catalog := preload("res://scripts/civilians/catalog.gd")
const Neighborhoods := preload("res://scripts/civilians/neighborhoods.gd")
const DistrictDetails := preload("res://scripts/civilians/district_details.gd")
const SpatialWalks := preload("res://scripts/civilians/spatial_walks.gd")
const Routes := preload("res://scripts/civilians/routes.gd")
const Pedestrian := preload("res://scripts/civilians/pedestrian.gd")

const VENUE_GESTURE := {
	"Passeggiata sul lago":[4,5],
	"Piazzetta 17":[3,4],
	"Terrace Marina Club":[4,5],
	"Piazzale Canal Union":[1,2],
}

signal observed(id: int, kind: StringName, response: StringName, direct: bool)

static var memory := {}
var hour := 8.5
var clock_rate := 1.0/45.0
var window := -1
var roster := {}
var afternoon := {}
var allocation := {}
var parked: Array[RID] = []
var district_details: DistrictDetails
var local_props: SiteProps
var active := {}
var baked := {}
var activity_sites := {}
var all_activity_sites := {}
var baked_sites := {}
var posted: Array[Dictionary] = []
var hero: SandboxHero
var fleet: Node
var terrain: Node3D
var world: EnemyWorld
var abilities: Node
var was_raging := false
var wards: Array[Dictionary]
var routes := Routes.new()
var maximum := 18
var low_power := false
var scan_time := 0.0
var interaction_time := 0.0
var warm := true
var sample_elapsed := 0.0
var traffic_strike := -1
var local_walks: SpatialWalks

func install(map_id: StringName, player: SandboxHero, vehicles: Node, ground: Node3D, mobile: bool, hood := false) -> void:
	name = "CivilianPopulation"
	hero = player
	fleet = vehicles
	terrain = ground
	world = get_parent().get_parent().intelligence
	abilities = get_parent().get_parent().abilities
	low_power = mobile
	maximum = 16 if mobile else 24
	wards = Catalog.zones(map_id,hood)
	for atelier: Node in terrain.find_children("*_District_Atelier","Node3D",true,false):
		for site: Dictionary in atelier.get_meta("atelier_people",[]):
			if not String(atelier.name).begins_with("County") or not activity_sites.has(site.ward):
				activity_sites[site.ward] = site
			all_activity_sites[site.name] = site
	if map_id==&"unified":
		local_walks=SpatialWalks.new()
		local_walks.register(terrain,wards,all_activity_sites)
	afternoon = Neighborhoods.assigned(wards,1)
	refresh_schedule()
	district_details = DistrictDetails.new()
	district_details.name = "NeighborhoodDetails"
	add_child(district_details)
	district_details.install(map_id,hood)
	local_props = SiteProps.new()
	local_props.name = "LocalProps"
	add_child(local_props)
	hero.collision_mask |= Pedestrian.LAYER
	hero.combat.sweep.query.collision_mask |= HitSweep.CIVILIAN_HURTBOX
	hero.combat.swing.connect(func(sharp: bool, heavy: bool):
		queue_notice(&"swing",hero.global_position,null,1.0 if sharp or heavy else .45))
	hero.touched_down.connect(func(point: Vector3, speed: float):
		if speed>=5.85:
			queue_notice(&"hard_landing",point,null,clampf(speed/10.0,0.0,1.0)))
	hero.combat.wall_contact.connect(func(point: Vector3, sharp: bool):
		var toward_player := Pedestrian.flat(hero.global_position-point).normalized()
		queue_notice(&"prop_impact",point+toward_player*.32-Vector3.UP*.65,null,1.0 if sharp else .58))
	hero.combat.hit_confirmed.connect(func(point: Vector3, _impulse: Vector3, intensity: float, _sharp: bool, defeated: bool, _guarded: bool):
		queue_notice(&"fatal" if defeated else &"assault",point-Vector3.UP*.5,null,intensity))
	if fleet:
		fleet.walking_collision_mask = hero.collision_mask
		for car: SandboxVehicle in fleet.cars:
			connect_parked_vehicle(car)
		for car: SandboxVehicle in fleet.parking_cars:
			connect_parked_vehicle(car)
		fleet.parked_vehicle_added.connect(connect_parked_vehicle)
	process_physics_priority = 6

func connect_parked_vehicle(car: SandboxVehicle) -> void:
	parked.append(car.get_rid())
	car.pedestrian_signals = true
	car.pedestrian_sound = get_parent().get_parent().settings.sound
	car.pedestrian_layer = Pedestrian.LAYER
	car.pedestrian_contact.connect(on_vehicle_contact.bind(car))
	car.civilian_notice.connect(queue_notice)

func set_local_hour(value: float) -> void:
	hour = fposmod(value,24.0)
	refresh_schedule()
	scan_time = 0.0

func refresh_schedule() -> void:
	var next_window := Neighborhoods.period(hour)
	if window==next_window:
		return
	window = next_window
	roster = afternoon if window==1 else Neighborhoods.assigned(wards,window)

func _exit_tree() -> void:
	for ped in active.values():
		if is_instance_valid(ped):
			memory[ped.identity.id] = ped.remember()

func queue_notice(kind: StringName, position_in_world: Vector3, actor: SandboxVehicle, strength: float) -> void:
	if posted.size()<12:
		posted.append({"kind":kind,"position":position_in_world,"actor":actor,"strength":strength})

func on_vehicle_contact(victim: CharacterBody3D, point: Vector3, direction: Vector3, severity: float, car: SandboxVehicle) -> void:
	var ped := victim as Pedestrian
	if not ped or ped.vehicle_lock>0.0:
		return
	ped.vehicle_lock = .75
	traffic_strike -= 1
	var damage := lerpf(19.0,84.0,smoothstep(3.8,12.5,severity))
	if ped.receive_hit(damage,direction,point,traffic_strike,&"Chest",&"traffic",car):
		queue_notice(&"fatal" if ped.health<=0.0 else &"collision",point,car,severity)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(hero):
		return
	hour = fposmod(hour+delta*clock_rate,24.0)
	scan_time -= delta
	interaction_time -= delta
	sample_elapsed = minf(.24,sample_elapsed+delta)
	var car: SandboxVehicle = fleet.active if fleet else null
	var subject: Node3D = car if car else hero
	var raging: bool = abilities.rage_active
	if raging and not was_raging and not car:
		queue_notice(&"rage",hero.global_position,null,1.0)
	was_raging = raging
	var camera := get_viewport().get_camera_3d()
	if scan_time<=0.0:
		scan_time = .36 if low_power else .26
		refresh_schedule()
		routes.setup(get_world_3d().direct_space_state,terrain,parked)
		stream(subject.global_position,camera)
		if not warm:
			district_details.build_near(routes,terrain,subject.global_position)
			local_props.build_near(routes,terrain,subject.global_position,wards)
		warm = false
	if interaction_time<=0.0 or not posted.is_empty():
		interaction_time = .15 if low_power else .115
		var events := posted
		posted = []
		interact(subject,car,sample_elapsed,events)
		sample_elapsed = 0.0

func stream(origin: Vector3, camera: Camera3D) -> void:
	if local_walks:
		stream_blocks(origin,camera)
		return
	var range_in := 103.0 if low_power else 125.0
	var range_out := range_in+36.0
	var nearby: Array[Dictionary] = []
	var demand := 0
	var point := Vector2(origin.x,origin.z)
	for ward in wards:
		var corridor: PackedVector2Array = ward.route
		var local_distance := Geometry2D.get_closest_point_to_segment(point,corridor[0],corridor[1]).distance_to(point)
		var site: Dictionary = activity_sites.get(ward.key,{})
		var chosen_site := false
		var distance := local_distance
		if not site.is_empty() and window in site.periods:
			var new_corridor: PackedVector2Array = site.route
			var site_distance := Geometry2D.get_closest_point_to_segment(point,new_corridor[0],new_corridor[1]).distance_to(point)
			chosen_site = site_distance<43.0 and (site_distance+1.4<local_distance or (site_distance<5.4 and site_distance<=local_distance+2.6))
			distance = minf(local_distance,site_distance)
		if distance<range_in:
			var target := Neighborhoods.target(ward.key,window,low_power)
			nearby.append({"ward":ward,"distance":distance,"target":target,"site":site if chosen_site else {}})
			demand += target
	nearby.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.distance<b.distance)
	var intended := {}
	var designated := {}
	var orders := {}
	allocation.clear()
	var quota := maximum
	var sum_weight := 0.0
	for entry in nearby:
		entry["weight"] = float(entry.target)*clampf(1.0-float(entry.distance)/range_in,.45,1.0)
		sum_weight += float(entry.weight)
	for entry in nearby:
		var group: int = entry.ward.key
		var share: int = int(entry.target)
		if demand>maximum:
			share = maxi(1,roundi(maximum*float(entry.weight)/maxf(1.0,sum_weight)))
		var limit := mini(quota,share)
		allocation[group] = limit
		quota -= limit
		var preferred := {}
		var expected := 0
		var arrangement := site_order(roster[group],entry.site,mini(limit,3 if low_power else 4))
		orders[group] = arrangement.people
		designated[group] = arrangement.guests
		for person: Dictionary in arrangement.people:
			if memory.get(person.id,{}).get("defeated",false):
				continue
			expected += 1
			if expected>limit:
				break
			preferred[person.id] = true
		intended[group] = preferred

	var living_counts := {}
	var retired := {}
	var replacements := 0
	for id in active.keys():
		var ped: Pedestrian = active[id]
		var distance := ped.global_position.distance_to(origin)
		ped.reduced = low_power or distance>23.0
		ped.appearance.shadows(distance<(16.0 if low_power else 30.0))
		var group: int = int(ped.identity.get("visit_ward",ped.identity.ward))
		var off_schedule: bool = not intended.has(group) or not intended[group].has(id)
		if designated.has(group) and designated[group].has(id):
			off_schedule = off_schedule or String(ped.identity.get("visit_site","")).is_empty()
		var may_switch: bool = off_schedule and replacements<2 and ped.age>9.0 and distance>13.0 and ped.reaction==&"" and ped.health>0.0
		if (distance>range_out or may_switch) and concealed(camera,ped.global_position):
			memory[id] = ped.remember()
			retired[id] = true
			active.erase(id)
			ped.queue_free()
			replacements += int(may_switch)
		else:
			living_counts[group] = int(living_counts.get(group,0))+1
	var baked_this_scan := false
	var allowed := maximum-active.size()
	var budget := allowed if warm else mini(allowed,3)
	for entry in nearby:
		if budget<=0:
			break
		var ward: Dictionary = entry.ward
		var group: int = ward.key
		var limit: int = allocation[group]
		var count: int = living_counts.get(group,0)
		var pending_activity: bool = not entry.site.is_empty() and not baked_sites.has(group)
		if limit<=count and not pending_activity:
			continue
		if not baked.has(group):
			if baked_this_scan:
				continue
			var combined: Array = ward.people.duplicate()
			for visitor: Dictionary in afternoon[group]:
				if visitor.ward!=group:
					combined.append(visitor)
			var plan_ward := ward.duplicate()
			plan_ward["people"] = combined
			baked[group] = routes.build(plan_ward)
			baked_this_scan = true
		var plans: Dictionary = baked[group]
		var side_plans := {}
		if not entry.site.is_empty():
			if not baked_sites.has(group) and not baked_this_scan:
				var site_ward := ward.duplicate()
				site_ward["route"] = entry.site.route
				site_ward["width"] = entry.site.width
				site_ward["crossing"] = false
				site_ward["minimum_span"] = 3.75
				site_ward["preferred_span"] = 5.95
				site_ward["people"] = ward.people + afternoon[group].filter(func(p: Dictionary) -> bool: return p.ward!=group)
				baked_sites[group] = routes.build(site_ward)
				baked_this_scan = true
			side_plans = baked_sites.get(group,{})
			if not baked_sites.has(group) and not designated[group].is_empty():
				continue # Hold local places until the alternate walkway has been checked.
		for person: Dictionary in orders[group]:
			if count>=limit or budget<=0:
				break
			var id: int = person.id
			if active.has(id) or retired.has(id) or not plans.has(id) or memory.get(id,{}).get("defeated",false):
				continue
			var site_guest: bool = designated[group].has(id)
			if site_guest and not baked_sites.has(group):
				continue # Wait for the next streaming sample to bake the short path.
			var at_site: bool = site_guest and side_plans.has(id)
			var way: PackedVector3Array = side_plans[id] if at_site else plans[id]
			var shown_site: String = entry.site.name if at_site else ""
			var record: Dictionary = memory.get(id,{})
			# Route indexes are attached to a location; the identity and health survive.
			if not record.is_empty() and (int(record.get("route_ward",person.ward))!=group or String(record.get("visit_site",""))!=shown_site):
				record = {"health":record.get("health",76.0)}
			var candidate := staging(person,way,record,camera,origin)
			if candidate.is_empty():
				continue
			var ped := Pedestrian.new()
			ped.reduced = low_power
			ped.world = world
			var profile := person.duplicate()
			var spine: PackedVector2Array = entry.site.route if at_site else ward.route
			if at_site:
				profile["visit_site"] = shown_site
				profile["activity"] = shown_site
				var poses: Array = VENUE_GESTURE.get(shown_site,[])
				if not poses.is_empty():
					profile["gesture"] = poses[id%poses.size()]
			var focal := spine[0].lerp(spine[1],float(person.focus_fraction))
			var first := Vector2(way[0].x,way[0].z)
			var last := Vector2(way[-1].x,way[-1].z)
			profile["pause_end"] = 0 if first.distance_squared_to(focal)<last.distance_squared_to(focal) else way.size()-1
			ped.setup(profile,way,candidate)
			ped.reacted.connect(func(who,kind,answer,direct): observed.emit(who,kind,answer,direct))
			add_child(ped)
			active[id] = ped
			count += 1
			budget -= 1

func stream_blocks(origin: Vector3,camera: Camera3D) -> void:
	var direction:=Vector3.ZERO
	if is_instance_valid(camera):
		direction=-camera.global_basis.z
	var blocks:=local_walks.around(origin,direction)
	var nearby_by_block: Dictionary={}
	allocation.clear()
	var retired := {}
	for id in active.keys():
		var ped: Pedestrian=active[id]
		var distance:=ped.global_position.distance_to(origin)
		ped.reduced=low_power or distance>23.0
		ped.appearance.shadows(distance<(16.0 if low_power else 30.0))
		var current_block: Vector2i=local_walks.cell(SpatialWalks.planar(ped.global_position))
		# The outer distance is a hard cut even in a long straight road.
		# A visible actor is otherwise kept stable as long as it is nearby.
		var leave := distance>129.0 or (distance>89.0 and blocks.size()>5 and concealed(camera,ped.global_position))
		var reassign := distance>22.0 and ped.age>17.0 and ped.health>0.0 and ped.reaction==&"" \
			and int(ped.identity.get("daily_window",window))!=window and concealed(camera,ped.global_position)
		if leave or reassign:
			memory[id]=ped.remember()
			retired[id]=true
			active.erase(id)
			ped.queue_free()
		else:
			var group: int=ped.identity.get("visit_ward",ped.identity.ward)
			allocation[group]=1+int(allocation.get(group,0))
			nearby_by_block[current_block]=1+int(nearby_by_block.get(current_block,0))
	var desired := maximum if window!=2 else (10 if low_power else 14)
	var allowance:=desired-active.size()
	var budget:=mini(7 if warm else (4 if active.size()<5 else 3),allowance)
	if budget<=0:
		return
	var new_blocks := 4 if warm else 3
	var legal_blocks: Array[Vector2i]=[]
	var plans_by_block := {}
	for cell in blocks:
		if int(nearby_by_block.get(cell,0))>=2:
			continue
		if not local_walks.checked.has(cell):
			if new_blocks<=0:
				continue
			new_blocks-=1
		var plans:=local_walks.plans(cell,routes)
		if not plans.is_empty():
			legal_blocks.append(cell)
			plans_by_block[cell]=plans
		if legal_blocks.size()>=12:
			break
	# Breadth comes before filling the closest queue. Use a second person only
	# after the other checked blocks have had the chance to receive their first.
	for layer in [0,1]:
		for cell in legal_blocks:
			if budget<=0:
				return
			var n:=int(nearby_by_block.get(cell,0))
			if n!=layer:
				continue
			if spawn_block(cell,plans_by_block[cell],origin,camera,retired,n):
				nearby_by_block[cell]=n+1
				budget-=1

func spawn_block(cell: Vector2i, plans: Array, origin: Vector3,camera: Camera3D, retired: Dictionary, layer: int) -> bool:
	var pick_crossing := layer==0 and posmod(cell.x*5+cell.y*3+window,3)!=1 and int(plans[0][4])==4
	var start_index := 0 if pick_crossing else posmod(cell.x*19+cell.y*27+window+layer,plans.size())
	for i in plans.size():
		var plan: Array=plans[(start_index+i)%plans.size()]
		var route: PackedVector3Array=plan[0]
		var group: int=plan[1]
		var site: String=plan[3]
		var crossing: bool=int(plan[4])==4
		if crossing and not pick_crossing:
			continue
		var activity: Dictionary=all_activity_sites.get(site,{})
		if not activity.is_empty() and not window in activity.periods:
			continue
		var people: Array=roster[group]
		var preference: Array=activity.get("roles",[])
		var mix_start:=posmod(cell.x*11-cell.y*9+layer*7,mini(7,people.size()))
		for order in people.size():
			var person: Dictionary=people[(mix_start+order)%people.size()]
			var id: int=person.id
			if active.has(id) or retired.has(id) or memory.get(id,{}).get("defeated",false):
				continue
			if not preference.is_empty() and not person.job in preference and order<people.size()-4:
				continue
			var nonce := posmod(id*19+cell.x*7+cell.y*17,route.size())
			for attempt in route.size():
				var cursor := (nonce+attempt)%route.size()
				var point := route[cursor]+Vector3.UP*.035
				var distance := point.distance_to(origin)
				if distance<5.0 or distance>94.0 or (crossing and terrain.is_road_lane(SpatialWalks.planar(point),.40)):
					continue
				# No requirement to spawn behind the user on an empty visible
				# street; only new near-camera pop-ins are prohibited.
				if not warm and distance<27.0 and not concealed(camera,point):
					continue
				if active.values().any(func(p:Pedestrian)->bool:return p.global_position.distance_squared_to(point)<7.8):
					continue
				var sign_value := -1 if (id+attempt)%2 else 1
				if cursor+sign_value<0 or cursor+sign_value>=route.size():
					sign_value*=-1
				var profile := person.duplicate()
				profile["daily_window"]=window
				profile["uses_crossing"]=crossing
				profile["street_block"]=Vector2i(cell)
				profile["pause_end"]=0 if (id+group)%3==0 else route.size()-1
				profile["street_label"]=site if not site.is_empty() else String(Neighborhoods.PLACES[group][0])
				if not site.is_empty():
					profile["visit_site"]=site
					profile["activity"]=site
					var poses: Array=VENUE_GESTURE.get(site,[])
					if not poses.is_empty():
						profile["gesture"]=poses[id%poses.size()]
				var old: Dictionary=memory.get(id,{})
				var wait: float = float((id*23+layer)%11)*.19
				var ped:=Pedestrian.new()
				ped.reduced=low_power
				ped.world=world
				ped.setup(profile,route,{"position":point,"next":cursor+sign_value,"direction":sign_value,
					"wait":wait,"health":old.get("health",76.0)})
				ped.reacted.connect(func(who,kind,answer,direct):observed.emit(who,kind,answer,direct))
				add_child(ped)
				active[id]=ped
				allocation[group]=1+int(allocation.get(group,0))
				return true
	return false

func site_order(people: Array, site: Dictionary, available: int) -> Dictionary:
	if site.is_empty():
		return {"people":people,"guests":{}}
	var invited: Array = []
	var remaining: Array = []
	var chosen := {}
	var limit := mini(site.capacity,available)
	for person: Dictionary in people:
		if invited.size()<limit and int(person.job) in site.roles and not memory.get(person.id,{}).get("defeated",false):
			invited.append(person)
			chosen[person.id] = true
		else:
			remaining.append(person)
	invited.append_array(remaining)
	return {"people":invited,"guests":chosen}

func staging(person: Dictionary, way: PackedVector3Array, record: Dictionary, camera: Camera3D, origin: Vector3) -> Dictionary:
	for attempt in range(-1,way.size()-1):
		if attempt<0:
			if not record.has("position"):
				continue
		var cursor: int = (int(person.id)*7+maxi(attempt,0))%(way.size()-1)
		var spot: Vector3 = record.position if attempt<0 else way[cursor]+Vector3.UP*.035
		if spot.distance_to(origin)<2.8 or (not warm and not concealed(camera,spot)):
			continue
		var near_other := false
		for other: Pedestrian in active.values():
			if other.global_position.distance_squared_to(spot)<1.70:
				near_other = true
				break
		if not near_other:
			if attempt<0:
				return record
			var forward := -1 if int(person.id)%2 else 1
			return {"position":spot,"next":clampi(cursor+forward,0,way.size()-1),"direction":forward,
				"wait":float(person.id%7)*.82,"health":record.get("health",76.0)}
	return {}

func concealed(camera: Camera3D, spot: Vector3) -> bool:
	if not is_instance_valid(camera):
		return true
	var point := spot+Vector3.UP*.93
	if camera.is_position_behind(point) or not camera.is_position_in_frustum(point):
		return true
	var hit := routes.cast(camera.global_position,point)
	return not hit.is_empty() and hit.position.distance_to(point)>.48

func interact(subject: Node3D, car: SandboxVehicle, elapsed: float, events: Array[Dictionary]) -> void:
	var target := subject.global_position
	var travel := Pedestrian.flat(car.get_real_velocity() if car else hero.get_real_velocity())
	var speed := travel.length()
	var aim := travel.normalized()
	var crowd := active.values()
	var person_touched: Pedestrian
	if not car and hero.controls.move_vector().length_squared()>.08:
		for i in hero.get_slide_collision_count():
			var hit := hero.get_slide_collision(i)
			if hit.get_collider() is Pedestrian:
				person_touched = hit.get_collider()
				break
	for ped: Pedestrian in crowd:
		if ped.health<=0.0:
			continue
		var spot := ped.global_position
		var offset := Pedestrian.flat(spot-target)
		var distance := offset.length()
		var same_height := absf(spot.y-target.y)<2.35
		var aggregate := Vector3.ZERO
		for neighbor: Pedestrian in crowd:
			var from_neighbor := Pedestrian.flat(spot-neighbor.global_position)
			var spacing := from_neighbor.length_squared()
			if neighbor!=ped and neighbor.health>0.0 and spacing>.001 and spacing<1.6:
				aggregate += from_neighbor*(1.0-spacing/1.6)
		ped.separation = aggregate.limit_length(.9)
		ped.crossing_wait = car!=null and waits_at_crossing(ped,car)
		if ped.reaction==&"call_help" and not ped.help_announced:
			ped.help_announced = true
			queue_notice(&"alarm",spot,null,1.0)
		if ped.reaction==&"confront":
			ped.track_opponent(elapsed,car==null and same_height and distance<8.5 and sees(ped,target,null),car==null)
		if car:
			ped.follow_time = maxf(0.0,ped.follow_time-elapsed)
			if same_height and distance<19.0 and speed>3.0:
				traffic(ped,car,target,offset,travel)
		else:
			if same_height and ped.reaction!=&"confront":
				foot_traffic(ped,target,offset,speed,aim,person_touched==ped,elapsed)
			else:
				ped.follow_time = maxf(0.0,ped.follow_time-2.0*elapsed)
		for event in events:
			witness(ped,event)
		if ped.reaction==&"flee":
			var aware := distance<15.0 and same_height and sees(ped,target,car)
			if aware:
				ped.focus = target
				if ped.follow_time>2.4 and distance<8.0:
					ped.hold = maxf(ped.hold,1.35)
			if ped.replan<=0.0 and (ped.aside==Vector3.ZERO or spot.distance_squared_to(ped.aside)<.66 or ped.stalled>.28):
				ped.replan = .33+float(ped.identity.lag)*.6
				if aware or spot.distance_to(ped.focus)<11.0:
					ped.set_escape(safe_retreat(ped,ped.focus,5.9,Vector3.ZERO,0.0,true))

func foot_traffic(ped: Pedestrian, target: Vector3, offset: Vector3, speed: float, aim: Vector3,
		touched: bool, elapsed: float) -> void:
	var distance := offset.length()
	var facing := ped.global_basis.z.dot(-offset.normalized())
	var visible := distance<9.0 and sees(ped,target,null)
	var near_dash := distance>.75 and distance<3.6 and speed>4.5 and offset.dot(aim)>distance*.81
	if near_dash and visible and ped.can_notice(&"rush"):
		ped.notify(&"rush",target,true,safe_retreat(ped,target,1.65,aim))
	var at_ease: bool = visible and distance>1.5 and distance<3.2 and speed<.24 and ped.waiting>.0 \
			and facing>.2 and hero.global_basis.z.dot(offset.normalized())>.26 and hero.claws.fraction<.23
	var temperament: int = ped.identity.temper
	ped.friendly_time = ped.friendly_time+elapsed if at_ease else 0.0
	if ped.friendly_time>=.9+float(ped.identity.lag) and temperament in [0,2] and ped.can_notice(&"friendly"):
		ped.friendly_time = 0.0
		ped.notify(&"friendly",target,true)
	var on_tail := visible and distance>1.3 and distance<6.2 and facing<-.27 and speed>.43 and offset.dot(aim)>distance*.58
	ped.follow_time = minf(6.0,ped.follow_time+elapsed) if on_tail else maxf(0.0,ped.follow_time-1.6*elapsed)
	if visible and ((facing>-.55 and distance<6.6) or distance<2.1) and hero.claws.fraction>.23:
		if ped.can_notice(&"claws"):
			ped.notify(&"claws",target,true,safe_retreat(ped,target,4.2,Vector3.ZERO))
	if ped.follow_time>2.8 and ped.reaction!=&"flee" and ped.can_notice(&"pursued"):
		ped.notify(&"pursued",target,true,safe_retreat(ped,target,5.6,Vector3.ZERO,0.0,true))
	elif ped.follow_time>1.02 and ped.reaction==&"":
		ped.notify(&"following",target,true)
	if distance<2.1:
		if touched or (distance<.71 and speed>.45 and visible):
			ped.notify(&"bump",target,true,safe_retreat(ped,target,1.10,aim))
		elif speed>.45 and offset.dot(aim)>.27 and offset.dot(aim)>distance*.77 and visible:
			ped.notify(&"blocking",target,true,safe_retreat(ped,target,1.22,aim))

func waits_at_crossing(ped: Pedestrian, car: SandboxVehicle) -> bool:
	if not ped.identity.get("uses_crossing",false):
		return false
	var position:=ped.global_position
	if position.distance_squared_to(car.global_position)>27.0*27.0:
		return false
	var destination:=ped.way[ped.next]
	if terrain.is_road_lane(SpatialWalks.planar(position),.08) or not terrain.is_road_lane(SpatialWalks.planar(destination),.27):
		return false # Clear the road rather than freezing on the stripe.
	var speed:=Pedestrian.flat(car.get_real_velocity())
	if speed.length_squared()<3.8:
		return false
	var offset:=Pedestrian.flat(position-car.global_position)
	var direction:=speed.normalized()
	var travel:=offset.dot(direction)
	return travel>-1.5 and travel<maxf(8.0,speed.length()*2.9) and absf(offset.cross(direction).y)<9.7

func traffic(ped: Pedestrian, car: SandboxVehicle, target: Vector3, offset: Vector3, travel: Vector3) -> void:
	var aim := travel.normalized()
	var forward := offset.dot(aim)
	var current_width := (offset-aim*forward).length()
	var goal_offset := Pedestrian.flat(ped.way[ped.next]-target)
	ped.crossing_wait = ped.crossing_wait or (forward>-1.0 and forward<9.5 and absf(goal_offset.cross(aim).y)<1.6 and current_width>1.3)
	if forward<.3:
		return
	var approach := travel-Pedestrian.flat(ped.get_real_velocity())
	var closing := approach.dot(aim)
	var front := car.span.z*.49
	var eta := maxf(0.0,forward-front)/maxf(1.0,closing)
	var projected_width := absf((offset-approach*eta).cross(aim).y)
	var lane := car.span.x*.52+.32
	if closing>3.4 and eta<.96 and projected_width<lane and sees(ped,target,car):
		if ped.can_notice(&"incoming_car"):
			var escape := safe_retreat(ped,target,2.95,aim,lane)
			ped.notify(&"incoming_car",target,true,escape)
	elif travel.length_squared()>50.4 and forward<8.6 and current_width<3.25 and sees(ped,target,car):
		ped.notify(&"near_car",target,true,safe_retreat(ped,target,2.4,aim))

func sees(ped: Pedestrian, point: Vector3, car: SandboxVehicle) -> bool:
	var eye := ped.global_position+Vector3.UP*float(ped.identity.height)*.82
	return routes.cast(eye,point+Vector3.UP*.80,car.get_rid() if car else RID(),true).is_empty()

func witness(ped: Pedestrian,event: Dictionary) -> void:
	var source: Vector3 = event.position
	var kind: StringName = event.kind
	if not ped.can_notice(kind):
		return
	var distance := ped.global_position.distance_to(source)
	var audible := 21.0
	var occluded_range := 8.5
	match kind:
		&"crash",&"collision":
			audible = clampf(21.0+float(event.strength)*.85,25.0,33.0)
			occluded_range = 12.0
		&"alarm":
			audible = 14.0
			occluded_range = 6.5
		&"hard_landing":
			audible = 5.2+float(event.strength)*2.8
			occluded_range = 2.8
		&"prop_impact":
			audible = 7.0+float(event.strength)*3.0
			occluded_range = 5.6
		&"rage":
			audible = 9.0
			occluded_range = 0.0
		&"swing":
			audible = lerpf(2.4,4.5,float(event.strength))
			occluded_range = .8
		&"assault",&"fatal":
			audible = 24.0 if kind==&"fatal" else 15.0
			occluded_range = 8.2 if kind==&"fatal" else 5.2
	if distance>audible:
		return
	var direct := sees(ped,source,event.actor)
	# Behind a solid wall only the approximate direction of nearby sound is known.
	if (kind==&"alarm" and distance<.05) or (not direct and distance>occluded_range):
		return
	var noticed := source if direct else ped.global_position.lerp(source,.67)+Vector3(sin(ped.identity.id)*2.1,0,cos(ped.identity.id)*2.1)
	var reach := 4.7 if kind in [&"fatal",&"collision",&"assault"] else 2.7
	var escape := safe_retreat(ped,source,reach,Vector3.ZERO) if direct and kind!=&"alarm" else Vector3.ZERO
	ped.notify(kind,noticed,direct,escape)

func safe_retreat(ped: Pedestrian,source: Vector3,reach: float,axis: Vector3,lane := 0.0, shelter := false) -> Vector3:
	var start := ped.global_position
	var away := Pedestrian.flat(start-source).normalized()
	var side := axis.cross(Vector3.UP).normalized() if axis.length_squared()>.01 else away
	if side.dot(away)<0.0:
		side = -side
	var choices := [side,away,away.rotated(Vector3.UP,.66),away.rotated(Vector3.UP,-.66)]
	if shelter:
		choices.append_array([away.rotated(Vector3.UP,1.30),away.rotated(Vector3.UP,-1.30)])
	var fallback := Vector3.ZERO
	if lane>0.0:
		choices = [side,-side,(side+away*.40).normalized(),(-side+away*.40).normalized()]
	for direction: Vector3 in choices:
		for multiplier in [1.0,.62]:
			var aim: Vector3 = start+direction*reach*multiplier
			if lane>0.0 and absf(Pedestrian.flat(aim-source).cross(axis).y)<lane+.2:
				continue
			var landing := routes.floor_at(Vector2(aim.x,aim.z),start.y)
			if not routes.usable(start,landing,true):
				continue
			if not shelter or not routes.cast(source+Vector3.UP*.80,landing+Vector3.UP*1.14,RID(),true).is_empty():
				return landing
			if fallback==Vector3.ZERO:
				fallback = landing
	return fallback

