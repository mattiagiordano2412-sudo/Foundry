extends RefCounted

const ENTRY_TIME := .70
const EXIT_TIME := .64
const FEET := [&"Foot_L",&"Foot_R"]
const SIDES := ["L","R"]

var car: SandboxVehicle
var actor: SandboxHero
var into_car := true
var elapsed := 0.0
var standing: Vector3
var stand_heading: float
var side: float
var seat: Vector3
var feet: Array[Vector3] = []

func setup(player: SandboxHero, vehicle: SandboxVehicle, point: Vector3, boarding: bool) -> void:
	actor = player
	car = vehicle
	into_car = boarding
	standing = point
	var approach := car.to_local(point)
	side = -1.0 if approach.x<0.0 else 1.0
	var from_seat := point-car.global_position
	stand_heading = actor.rotation.y if boarding else atan2(from_seat.x,from_seat.z)
	seat = car.to_global(Vector3(side*car.span.x*.18,
		maxf(.32,car.span.y*(.49 if car.is_bike else .29)),.21))
	if not boarding:
		actor.global_position = point
		actor.rotation.y = stand_heading
	actor.graph.pose.restore_base()
	actor.graph.clear()
	actor.graph.tick(0.0)
	var rig := actor.graph.skeleton
	for foot in FEET:
		feet.append(rig.to_global(rig.get_bone_global_pose(actor.graph.pose.joints[foot]).origin))
	advance(0.0)

func advance(delta: float) -> bool:
	elapsed += delta
	var t := clampf(elapsed/(ENTRY_TIME if into_car else EXIT_TIME),0.0,1.0)
	var phase := t if into_car else 1.0-t
	var shift := smoothstep(.20,1.0,phase)
	var seat_turn := smoothstep(.22,.88,phase)
	var fold := smoothstep(.06,.68,phase)
	var arc := sin(shift*PI)*(.24 if car.is_bike else .06)
	actor.global_position = standing.lerp(seat,shift)+Vector3.UP*arc
	actor.rotation.y = lerp_angle(stand_heading,car.rotation.y,seat_turn)
	# The built-in driver on the bike takes over when the mount reaches its seat.
	# In a car the character disappears once fully behind the body shell.
	actor.visible = car.is_bike or phase<.77
	var pose := actor.graph.pose
	var rig := actor.graph.skeleton
	pose.restore_base()
	var rig_axes := rig.global_basis.inverse()*actor.global_basis
	pose.add_offset(&"Pelvis",rig_axes*Vector3(0,-fold*(.19 if car.is_bike else .41),-.06*fold))
	pose.add_rotation(&"SpineLower",rig_axes*Vector3(.32*fold,-side*.22*fold,side*.12*fold))
	pose.add_rotation(&"Chest",rig_axes*Vector3(.19*fold,side*.17*fold,side*.12*fold))
	pose.add_rotation(&"Head",rig_axes*Vector3(-.25*fold,side*.12*fold,0))
	for index in 2:
		var step := smoothstep(.15 if index==0 else .30,.88,phase)
		var rise := sin(step*PI)*(.45 if car.is_bike and index==0 else .23)
		var foot := feet[index].lerp(seat+car.global_basis*Vector3((-1+index*2)*.18,-.21,.36),step)
		var target := rig.to_local(foot+Vector3.UP*rise)
		var suffix: String = SIDES[index]
		pose.solve_limb(pose.joints["Thigh_"+suffix],pose.joints["Shin_"+suffix],pose.joints[FEET[index]],
			target,rig_axes*Vector3.BACK)
		var reach: float = sin(PI*smoothstep(.04,.91,phase))
		var wrist := rig.get_bone_global_pose(pose.joints["Hand_"+suffix]).origin
		var grip := car.to_global(Vector3(side*car.span.x*.46+(index-.5)*.24,
			car.span.y*.61,.60-index*.38))
		pose.reach_arm(suffix,wrist.lerp(rig.to_local(grip),reach*.83),rig_axes*Vector3.BACK)
	return t>=1.0
