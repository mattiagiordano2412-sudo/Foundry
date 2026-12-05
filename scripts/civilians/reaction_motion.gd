extends RefCounted

enum Gesture {
	NONE, CHECK_TIME, NOTE, BAG, PAUSE, POINT, STRETCH,
	PROTEST, LISTEN, BACK_OFF, FLINCH, DIVE, RUN, GUARD, CALL, SHIELD, WARN,
	DOUBLE_TAKE, TURN_HEAD, COVER_EARS, DUCK, SIDE_STEP, BRACE,
	RUN_LOOK_BACK, RUN_HUNCHED, PALMS_OUT, SHARP_WAVE, TIGHT_GUARD,
	QUICK_DIVE, NOD, GREET,
}

const VARIANTS := {
	&"protest":[Gesture.PROTEST, Gesture.SHARP_WAVE, Gesture.PALMS_OUT],
	&"listen":[Gesture.LISTEN, Gesture.TURN_HEAD, Gesture.DOUBLE_TAKE],
	&"watch":[Gesture.TURN_HEAD, Gesture.NOD, Gesture.DOUBLE_TAKE],
	&"glance":[Gesture.DOUBLE_TAKE, Gesture.TURN_HEAD],
	&"yield":[Gesture.SIDE_STEP, Gesture.PALMS_OUT],
	&"back_off":[Gesture.BACK_OFF, Gesture.SIDE_STEP, Gesture.PALMS_OUT],
	&"freeze":[Gesture.FLINCH, Gesture.DUCK, Gesture.BRACE],
	&"dive":[Gesture.DIVE, Gesture.QUICK_DIVE],
	&"flee":[Gesture.RUN, Gesture.RUN_LOOK_BACK, Gesture.RUN_HUNCHED],
	&"confront":[Gesture.GUARD, Gesture.TIGHT_GUARD],
	&"call_help":[Gesture.CALL, Gesture.SHARP_WAVE],
	&"shield":[Gesture.SHIELD, Gesture.DUCK, Gesture.BRACE],
	&"warn":[Gesture.WARN, Gesture.PALMS_OUT],
	&"cover_ears":[Gesture.COVER_EARS],
	&"duck":[Gesture.DUCK, Gesture.BRACE, Gesture.FLINCH],
	&"greet":[Gesture.NOD, Gesture.GREET],
}

static func select(reaction: StringName, id: int, turn: int) -> int:
	var choices: Array = VARIANTS.get(reaction,[])
	return Gesture.NONE if choices.is_empty() else choices[(id+turn)%choices.size()]
