extends RefCounted
## Persistent detail copy. The chapter retains ownership of titles, prompts and pins.
const DRIVE_FROM := 180.0

static func crash(nearby: bool, distance: float, on_foot: bool) -> String:
	return "Il volto ti è familiare.\n" + (
		"Confrontalo con la foto." if nearby else travel(distance, on_foot, "Avvicinati al cartellone."))

static func robbery(nearby: bool, distance: float, on_foot: bool) -> String:
	if nearby:
		return "C’è qualcosa che non va.\nControlla l’ingresso."
	return "Joanne dirige MaxiCorp.\n" + travel(distance, on_foot, "Raggiungi l’ingresso.")

static func motel_return(nearby: bool, distance: float, on_foot: bool) -> String:
	return "Intervento filmato. Torna all’Oasis.\n" + (
		"Rientra dall’ingresso." if nearby else travel(distance, on_foot, "Raggiungi l’ingresso."))

static func base(nearby: bool, distance: float, on_foot: bool, waiting: bool) -> String:
	if waiting:
		return "Il contatto sta controllando."
	return "La tua nuova base.\n" + (
		"Mostra la foto al contatto." if nearby else travel(distance, on_foot, "Raggiungi l’ingresso."))

static func travel(distance: float, on_foot: bool, local_hint: String) -> String:
	if distance < DRIVE_FROM:
		return local_hint
	return "Prendi un’auto. Segui l’indicatore." if on_foot else "Segui l’indicatore."
