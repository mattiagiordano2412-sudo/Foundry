class_name BodyRegions
extends RefCounted

# Bone, virtual region, radius, length, offset along the bone.
const LAYOUT := [
	[&"Head",&"head",.226,.484,.212],
	[&"Chest",&"upper_torso",.154,.358,.027],
	[&"SpineLower",&"lower_torso",.138,.29,.069],
	[&"Pelvis",&"lower_torso",.150,.349,.026],
	[&"Clavicle_L",&"shoulder_left",.089,.192,.155],
	[&"Clavicle_R",&"shoulder_right",.089,.192,.155],
	[&"UpperArm_L",&"arm_left",.074,.211,.125],
	[&"UpperArm_R",&"arm_right",.074,.211,.125],
	[&"Forearm_L",&"arm_left",.075,.227,.098],
	[&"Forearm_R",&"arm_right",.075,.227,.098],
	[&"Hand_L",&"hand_left",.074,.151,.068],
	[&"Hand_R",&"hand_right",.074,.151,.068],
	[&"Thigh_L",&"leg_left",.093,.285,.119],
	[&"Thigh_R",&"leg_right",.093,.285,.119],
	[&"Shin_L",&"leg_left",.077,.252,.113],
	[&"Shin_R",&"leg_right",.077,.252,.113],
	[&"Foot_L",&"leg_left",.066,.15,.055],
	[&"Foot_R",&"leg_right",.066,.15,.055],
]

static func region(bone: StringName) -> StringName:
	for entry in LAYOUT:
		if bone==entry[0]:
			return entry[1]
	return bone if bone in regions() else &"upper_torso"

static func regions() -> Array[StringName]:
	return [&"head",&"upper_torso",&"lower_torso",&"shoulder_left",&"shoulder_right",
		&"arm_left",&"arm_right",&"hand_left",&"hand_right",&"leg_left",&"leg_right"]

static func label(zone: StringName) -> String:
	return {
		&"head":"Testa",&"upper_torso":"Torso alto",&"lower_torso":"Torso basso",
		&"shoulder_left":"Spalla sinistra",&"shoulder_right":"Spalla destra",
		&"arm_left":"Braccio sinistro",&"arm_right":"Braccio destro",
		&"hand_left":"Mano sinistra",&"hand_right":"Mano destra",
		&"leg_left":"Gamba sinistra",&"leg_right":"Gamba destra",
	}.get(zone,String(zone))

static func bone_for(zone: StringName) -> StringName:
	for entry in LAYOUT:
		if zone==entry[1]:
			return entry[0]
	return &"Chest"

static func reaction(zone: StringName) -> StringName:
	var name := String(zone)
	if name.begins_with("hand"):
		name = name.replace("hand","arm")
	if name.ends_with("torso"):
		name = "torso"
	return StringName("npc_hit_"+name)
