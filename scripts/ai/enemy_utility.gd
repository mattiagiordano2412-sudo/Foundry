class_name EnemyUtility
extends RefCounted

var scores := {}
var explanation := ""
var reasons := {}

func offer(action: StringName, score: float, reason: String) -> void:
	scores[action] = score
	reasons[action] = reason

func choose(context: Dictionary, traits: Dictionary, current: StringName) -> StringName:
	scores.clear()
	reasons.clear()
	var fear: float = context.fear
	var range_to_target: float = context.distance
	var confident: bool = context.visible
	offer(&"idle",.24,"Nessuno stimolo persistente")
	if context.patrol:
		offer(&"patrol",.41,"Giro di pattuglia")
	if context.heard:
		offer(&"suspicious" if context.fresh_sound else &"investigate",
			.49+float(traits.caution)*.17,"Indizio acustico localizzato")
	if context.known:
		offer(&"chase",.65+float(traits.aggression)*.13,"Ultima posizione percepita")
	if confident:
		offer(&"alerted",.54,"Contatto visivo riconosciuto")
		offer(&"approach",.68+float(traits.aggression)*.12,"Riduci la distanza")
		if context.in_ring:
			scores.erase(&"approach")
			if context.advance:
				offer(&"approach",.87,"Occupa il varco utile per raggiungere la distanza di contatto")
			offer(&"reposition",.70+float(traits.cooperation)*.1,"Conserva uno spazio libero attorno al bersaglio")
			if context.style==&"brawler" and context.can_taunt:
				offer(&"taunt",.84,"Mostra sicurezza mentre aspetta spazio")
			if context.threat and context.can_defend:
				offer(&"defend",.94+float(traits.caution)*.17,"Risponde a una minaccia già in preparazione")
				offer(&"dodge",.91+float(traits.reaction)*.22+(.12 if context.style==&"runner" else 0),"Evita la traiettoria imminente")
		if context.in_strike and context.ready:
			offer(&"attack",.92+float(traits.aggression)*.21,"Bersaglio in vista, a portata e spazio libero")
		if context.armed:
			if context.can_draw:
				offer(&"draw",1.14,"Estrai l'arma prima di mirare")
			if context.must_reload:
				offer(&"reload",1.15 if range_to_target>2.0 else .88,"Caricatore esaurito")
			if context.aim_ready:
				offer(&"aim" if not context.aimed else &"fire",1.09+float(traits.discipline)*.20,"Linea di mira libera")
			if range_to_target<2.0:
				offer(&"retreat",.92+float(traits.caution)*.17,"Crea spazio prima di usare l'arma")
	if context.hurt:
		offer(&"protect",.78+float(traits.caution)*.13,"Protegge la zona colpita durante il recupero")
	if fear>.27 and (context.heard or context.known):
		offer(&"hesitate",.77+fear*.20,"Il morale cala e l'NPC esita")
	if fear>.47 and (context.heard or context.known):
		offer(&"retreat",.90+fear*.31,"Prende distanza dalla minaccia percepita")
	if fear>.61 and context.danger:
		offer(&"panic" if context.new_panic else &"flee",1.09+fear*.50,"Minaccia superiore alla tenuta psicologica")
	if fear>.81 and confident and (range_to_target<2.5 or context.cornered):
		offer(&"surrender",1.62+fear*.34,"Paura intensa a distanza ravvicinata")
	var winner := &"idle"
	var highest := -INF
	for action: StringName in scores:
		var adjusted: float = float(scores[action])+(.055 if action==current else 0)
		if adjusted>highest:
			highest = adjusted
			winner = action
	explanation = reasons[winner]
	return winner
