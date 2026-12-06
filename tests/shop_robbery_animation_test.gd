extends SceneTree
const Actor := preload("res://scripts/missions/shop_robbery_actor.gd")
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "), label)
	failures += int(not ok)

func bone(actor: Actor, joint_name: StringName) -> Vector3:
	return actor.rig.get_bone_global_pose(actor.rig.find_bone(joint_name)).origin

func tick(actor: Actor, duration: float) -> void:
	for i in roundi(duration*120.0):
		actor._physics_process(1./120.)

func run() -> void:
	var clerk := Actor.new()
	clerk.configure(&"clerk")
	root.add_child(clerk)
	clerk.set_physics_process(false)
	var customer := Actor.new()
	root.add_child(customer)
	customer.configure(&"customer")
	customer.set_physics_process(false)
	tick(clerk,.24)
	tick(customer,.24)
	var base_hand := bone(clerk,&"Hand_R")
	var base_head := bone(customer,&"Head")
	clerk.play_role(&"startle")
	tick(clerk,.44)
	var raised := bone(clerk,&"Hand_R")
	print("Idle hand: ",base_hand," Startled hand: ",raised)
	expect(base_hand.distance_to(raised)>.19 and raised.z>base_hand.z,"startle increases hand height and forward reach")
	tick(clerk,.4)
	var stationary := bone(clerk,&"Hand_R")
	expect(stationary.distance_to(raised)<.065,"startle settles into held pose")
	clerk.play_role(&"handoff")
	tick(clerk,1.22)
	var extended := bone(clerk,&"Hand_R")
	print("Handoff hand at contact: ",extended)
	expect(extended.z>raised.z+.12, "handoff has noticeable forward contact beyond startled pose")
	clerk.play_role(&"recover")
	tick(clerk,.81)
	expect(clerk.current_clip==&"idle","clerk recovers to idle")
	customer.play_role(&"duck")
	tick(customer,.48)
	var duck_head := bone(customer,&"Head")
	var duck_foot := bone(customer,&"Foot_R")
	print("Normal head: ",base_head," Duck head: ",duck_head," Duck foot: ",duck_foot)
	expect(base_head.y-duck_head.y>.12,"duck lowers head visibly")
	expect(duck_foot.y>.045 and duck_foot.y<.2,"duck right ankle remains near floor")
	customer.play_role(&"flee")
	tick(customer,.31)
	var step_a := bone(customer,&"Foot_L")
	tick(customer,.18)
	var step_b := bone(customer,&"Foot_L")
	print("Flee steps: ",step_a," ",step_b)
	expect(step_a.distance_to(step_b)>.12, "flee has real alternating articulated footsteps")
	customer.play_role(&"recover")
	tick(customer,.8)
	expect(customer.current_clip==&"idle","customer recovers to idle")
	print("SHOP_ANIMATION_RESULT failures=",failures)
	quit(failures)
