extends CharacterBody3D
## Small, authored story opponent; uses the existing combat sweep contract.
signal stopped(lethal: bool)
const Actor := preload("res://scripts/missions/shop_robbery_actor.gd")
var health:=100.0
var active:=false
var last_strike:=-1
var actor: Node3D
var hurt: Area3D
var falling:=false
var collapse:=0.0
var route_target:=Vector3.ZERO
var running:=false

func setup() -> void:
	name="MarketRobber"
	collision_layer=0
	collision_mask=1
	floor_snap_length=.22
	var hull:=CollisionShape3D.new()
	hull.shape=CapsuleShape3D.new()
	hull.shape.radius=.24
	hull.shape.height=1.5
	hull.position.y=.76
	add_child(hull)
	actor=Actor.new()
	add_child(actor)
	actor.configure(&"robber")
	actor.flee_pace=2.75
	hurt=Area3D.new()
	hurt.name="Torso"
	hurt.collision_layer=0
	hurt.collision_mask=0
	hurt.monitoring=false
	hurt.set_meta(&"damageable",self)
	var shape:=CollisionShape3D.new()
	shape.shape=CapsuleShape3D.new()
	shape.shape.radius=.30
	shape.shape.height=1.37
	shape.position.y=.84
	add_child(hurt)
	hurt.add_child(shape)
	actor.play_role(&"demand")

func turn_to(target: Vector3) -> void:
	var d:=target-global_position
	if Vector2(d.x,d.z).length()>.04: rotation.y=atan2(d.x,d.z)

func react() -> void:
	hurt.collision_layer=4
	actor.play_role(&"startle")

func start_grapple() -> void:
	running=false
	velocity=Vector3.ZERO
	hurt.set_deferred("collision_layer",0)
	actor.play_role(&"struggle",true)

func end_grapple() -> void:
	hurt.set_deferred("collision_layer",4)
	actor.play_role(&"startle",true)

func run_to(target: Vector3) -> void:
	route_target=target
	running=true
	actor.play_role(&"flee")

func _physics_process(delta: float) -> void:
	if falling:
		collapse=minf(1.0,collapse+delta*3.4)
		actor.rotation.x=-1.52*smoothstep(0.0,1.0,collapse)
		actor.position.y=.11*smoothstep(0.0,1.0,collapse)
		return
	if running and active:
		turn_to(route_target)
		var d:=Vector3(route_target.x-global_position.x,0,route_target.z-global_position.z)
		var motion:=d.limit_length(delta*2.75)/delta
		velocity.x=motion.x
		velocity.z=motion.z
	else:
		velocity.x=0.0
		velocity.z=0.0
	if not is_on_floor():
		velocity.y-=19.0*delta
	else:
		velocity.y=0.0
	move_and_slide()

func stop(lethal: bool) -> void:
	if not active: return
	active=false
	running=false
	velocity=Vector3.ZERO
	hurt.set_deferred("collision_layer",0)
	if lethal:
		health=0.0
		falling=true
		actor.play_role(&"startle")
	else:
		actor.play_role(&"surrender")
	stopped.emit(lethal)

func receive_hit(damage: float, _impulse: Vector3, _point: Vector3, strike: int, _zone: StringName=&"",
		kind: StringName=&"fist", source: CharacterBody3D=null, _tuning: SandboxTuning=null) -> bool:
	if not active or actor.current_clip==&"struggle" or not source is SandboxHero or strike==last_strike or damage<=0.0:
		return false
	last_strike=strike
	health=maxf(0.0,health-damage)
	if health<=0.0:
		stop(kind==&"claw")
	else:
		actor.play_role(&"startle",true)
	return true
