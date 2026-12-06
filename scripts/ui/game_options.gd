extends RefCounted

const PATH := "user://unhinged_options.cfg"

static func volume() -> float:
	var cfg:=ConfigFile.new()
	cfg.load(PATH)
	return clampf(float(cfg.get_value("audio","master",1.0)),0.0,1.0)

static func apply_volume(level: float) -> void:
	var bus:=AudioServer.get_bus_index(&"Master")
	if bus<0: return
	AudioServer.set_bus_mute(bus,level<=.001)
	AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(level,.001)))

static func save_volume(level: float) -> Error:
	var cfg:=ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("audio","master",clampf(level,0.0,1.0))
	return cfg.save(PATH)
