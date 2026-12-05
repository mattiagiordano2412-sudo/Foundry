extends Node3D
## Roadblock cast: full game character art and locomotion, but no collider in
## a driving lane. The interactive chasers remain SandboxDummy combat actors.
const MODEL := preload("res://assets/characters/enemy.glb")
const Wardrobe := preload("res://scripts/graphics/production_finish.gd")
var graph := MotionGraph.new()
var terrain: Node3D
var placement: Vector2
var shoulder: Vector2
var sentry_id := 0
var active := false
var movement := .0
var signal_pose := .0
var base_yaw := .0

func install(land: Node3D, anchor: Vector2, edge_direction: Vector2, facing: Vector2, index: int) -> void:
	terrain=land
	placement=anchor
	shoulder=edge_direction.normalized()
	sentry_id=index
	name="TaskForceWatch_%02d" % index
	position=land.at(anchor)+Vector3.UP*.026
	base_yaw=atan2(facing.x,facing.y)
	rotation.y=base_yaw
	var art:=MODEL.instantiate() as Node3D
	add_child(art)
	Wardrobe.dress(art,2,Color("#263449").lerp(Color("#617688"),float(index%4)*.105))
	add_child(graph)
	graph.setup(art,false,true,&"patrol")
	TaskForceGear.equip(graph.skeleton,&"task_standard")
	graph.variation_seed=index

func update_guard(delta: float, point: Vector3, driving: bool) -> void:
	var toward:=point-global_position
	var gap:=Vector2(toward.x,toward.z).length()
	if gap>78.0:
		return
	active=gap<38.0
	var slide: float=1.30 if driving and gap<6.0 else (-.60 if active else 0.0)
	var previous:=movement
	movement=move_toward(movement,slide,delta*(2.7 if slide>0.0 else 1.1))
	global_position=terrain.at(placement+shoulder*movement)+Vector3.UP*.026
	var aim:=atan2(toward.x,toward.z) if active else base_yaw
	var tracking:=clampf(angle_difference(base_yaw,aim),-1.42,1.42)
	rotation.y=lerp_angle(rotation.y,base_yaw+tracking,1.0-exp(-5.4*delta))
	graph.tick(delta,absf(movement-previous)/maxf(.001,delta),2.15,4.0,0,1.0)
	signal_pose=move_toward(signal_pose,float(active)*(.40 if absf(slide)>.8 else .92),delta*2.7)
	graph.pose.add_rotation(&"Chest",Vector3(.06,tracking*.11,0.)*signal_pose)
	# Signal the player and brace away as the car passes the shoulder.
	graph.pose.add_rotation(&"UpperArm_R",Vector3(-1.28,.19,-.45)*signal_pose)
	graph.pose.add_rotation(&"Forearm_R",Vector3(-.25,.04,-.29)*signal_pose)
