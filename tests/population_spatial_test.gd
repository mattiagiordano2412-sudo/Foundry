extends SceneTree
## Use --population-baseline against build 32 for the same position/time replay
## without asserting the new targets.

var failures := 0
var baseline := false
var movement_count := 0
var floor_count := 0
var checked_links := 0
var used_crossings := 0
var varied_outfits := {}
var crossing_observed := false
var record_ids := {}

const SAMPLE := [
	["Centro civico",Vector2(-1176,-310)],
	["Viale finanziario",Vector2(-1110,-365)],
	["Centro nord",Vector2(-1160,-170)],
	["Mercato occidentale",Vector2(-1455,-247)],
	["Marina lungomare",Vector2(1220,1110)],
	["Marina interna",Vector2(820,800)],
	["Hood botteghe",Vector2(48,123)],
	["Hood campetto",Vector2(88,142)],
	["Pine Creek",Vector2(157,204)],
	["Porto",Vector2(-1635,-895)],
	["Colline",Vector2(-1260,500)],
	["Raccordo Valle",Vector2(170,345)],
]

func _initialize() -> void: run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		print("FAIL ",label)
	else:
		print("PASS ",label)

func metrics(world: Node, limit := 90.0) -> Dictionary:
	var pop: Node=world.civilians
	var actors: Dictionary={}
	var blocks: Dictionary={}
	var near := 0
	var span := 0.0
	for person in pop.active.values():
		var p:Vector3=person.global_position
		var distance:=p.distance_to(world.hero.global_position)
		if distance>limit:
			continue
		actors[person.identity.id]=person
		near+=int(distance<=55.0)
		blocks[Vector2i(floori(p.x/19.),floori(p.z/19.))]=1
		for other in actors.values():
			span=maxf(span,Vector2(p.x,p.z).distance_to(Vector2(other.global_position.x,other.global_position.z)))
	return {"actors":actors,"near":near,"blocks":blocks.size(),"span":span}

func sample(world: Node,row: Array,hour: float,measure_motion: bool) -> Dictionary:
	var p:Vector2=row[1]
	var pop:Node=world.civilians
	world.hero.global_position=world.island.at(p)+Vector3.UP*.13
	world.day_night.set_hour(hour)
	await frames(200)
	var actual:=metrics(world)
	var n: int=actual.actors.size()
	print("POPULATION_COVERAGE %s %.1f h: %d within 90m; %d within 55m; %d cells; span %.1fm" %
		[row[0],hour,n,actual.near,actual.blocks,actual.span])
	if baseline:
		return actual
	var min_blocks:=4 if hour<22.0 else 3
	expect(actual.near>=3 and actual.blocks>=min_blocks and actual.span>=22.0 and pop.active.size()<=16,
		"%s has people at several distinct places without breaking the mobile cap" % row[0])
	if not measure_motion:
		return actual
	var tracked:Dictionary={}
	for id in actual.actors:
		var ped:CharacterBody3D=actual.actors[id]
		var info:Dictionary=ped.identity
		tracked[id]=[ped,ped.global_position,ped.get_instance_id()]
		record_ids[id]=1
		var family: StringName=info.get("district_style",info.get("wardrobe_family",&""))
		varied_outfits[family]=1
		var way:PackedVector3Array=ped.way
		var crosses:bool=info.get("uses_crossing",false)
		used_crossings+=int(crosses)
		for j in range(1,way.size()):
			var good:bool=pop.routes.usable(way[j-1],way[j],false)
			if not crosses:
				var middle:=way[j-1].lerp(way[j],.5)
				var planar:=Vector2(middle.x,middle.z)
				good=good and not world.island.is_road_lane(planar,.14)
			if not good:
				failures+=1
				print("FAIL A route escaped its checked sidewalk or marked crossing: ",row[0]," person ",id)
			checked_links+=1
	await frames(125)
	for id in tracked:
		var current:CharacterBody3D=pop.active.get(id)
		if is_instance_valid(current) and current.get_instance_id()==tracked[id][2]:
			var movement:=current.global_position.distance_to(tracked[id][1])
			movement_count+=int(movement>.75)
			floor_count+=int(current.is_on_floor())
			if current.identity.get("uses_crossing",false) and movement>.9:
				var q:=current.global_position
				crossing_observed=crossing_observed or world.island.is_road_lane(Vector2(q.x,q.z),.14)
	return actual

func run() -> void:
	baseline="--population-baseline" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var world:=current_scene
	world.hero.set_physics_process(false)
	world.control.desktop=false
	world.settings.sound=false
	var pop:Node=world.civilians
	pop.low_power=true
	pop.maximum=16
	pop.clock_rate=0.0
	var identities:Dictionary={}
	for ward in pop.wards:
		for person in ward.people:
			identities[person.id]=1
	expect(identities.size()==400,"same 400 persistent residents")
	for row in SAMPLE:
		await sample(world,row,15.0,not baseline)
	await sample(world,SAMPLE[6],8.25,false)
	await sample(world,SAMPLE[9],23.5,false)
	await sample(world,SAMPLE[2],23.5,false)
	if not baseline:
		expect(movement_count>=42 and floor_count>=94,"pedestrians actually walk their planned paths and stay on valid floor")
		expect(varied_outfits.size()>=5,"distinct outfits appear in the sampled areas")
		expect(checked_links>=260 and used_crossings>0 and crossing_observed,"solid obstacle / road checks and live marked crossing observed")
		expect(record_ids.size()>65,"distinct residents streamed beyond the first neighborhood")
	print("POPULATION_TOTAL motions=",movement_count," grounded=",floor_count," validated_links=",checked_links,
		" crossing_visits=",used_crossings," live_crossing=",crossing_observed," residents_seen=",record_ids.size()," failures=",failures)
	quit(failures)
