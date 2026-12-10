extends SceneTree

var issues := 0
var written := {}
var available := true


func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	issues += int(not ok)


func write_fixture(next: Dictionary) -> bool:
	if not available:
		return false
	written = next
	return true


func _initialize() -> void:
	var job := DukeMission.new()
	job.bind(null,write_fixture)
	job.handoff(&"swan",true,true,true,true)
	expect(not job.accept(true) and written.is_empty(),"Services branch cannot start Duke's module")
	job.handoff(&"duke",true,false,true,true)
	expect(not job.accept(true),"An active farewell holds the new offer")
	job.handoff(&"duke",true,true,false,true)
	expect(not job.accept(true),"A held interaction cannot inherit the last welcome input")
	job.handoff(&"duke",true,true,true,true)
	available = false
	expect(not job.accept(true) and job.phase() == "available","Failed save leaves the offer available")
	available = true
	expect(job.accept(true) and job.reach_workshop() and not job.reach_workshop(),"Acceptance and shutter visits checkpoint only once")
	expect(not job.recover_bag(true) and not job.cut_roof_latch(false),"The bag requires a valid approach and the latch requires contact")
	expect(job.open_side_gate(true) and written.checkpoint == "side", "A gate checkpoint restores the street side before crossing")
	expect(not job.recover_bag(false) and job.recover_bag(true) and not job.recover_bag(true),"Bag collection checks proximity and is idempotent")
	available = false
	expect(not job.deliver(true) and job.phase() == "returning","A failed delivery save keeps the bag and objective")
	available = true
	expect(job.deliver(true) and not job.deliver(true),"A successful delivery closes the objective once")
	var loaded := DukeMission.new()
	loaded.bind(written,write_fixture)
	loaded.handoff(&"duke",true,true,true,true)
	expect(loaded.phase() == "complete" and not loaded.accept(true),"A finished save cannot respawn the mission")
	var future := DukeMission.new()
	future.bind({"version":99},write_fixture)
	future.handoff(&"duke",true,true,true,true)
	expect(not future.is_enabled(),"Unknown save versions are preserved and cannot start the mission")
	quit(issues)
