class_name GameSettings
extends RefCounted
## Player-facing settings. Stored in user://settings.cfg and applied as soon as they change,
## so the menu, pause screen and gameplay all read the same values.

const PATH: String = "user://settings.cfg"
const SECTION: String = "game"
const DEFAULTS: Dictionary = {
	"master": 80,
	"music": 70,
	"sfx": 80,
	"fullscreen": false,
	"screen_shake": true,
	"hit_numbers": true,
}

static var _values: Dictionary = {}
static var _loaded: bool = false


# Safe to call from anywhere, any number of times.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_values = DEFAULTS.duplicate()
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		for key: String in DEFAULTS:
			_values[key] = config.get_value(SECTION, key, DEFAULTS[key])
	_ensure_buses()
	for key: String in _values:
		_apply(key)


static func get_value(key: String) -> Variant:
	ensure_loaded()
	return _values.get(key, DEFAULTS.get(key))


static func set_value(key: String, value: Variant) -> void:
	ensure_loaded()
	_values[key] = value
	_apply(key)
	save()


static func save() -> void:
	var config := ConfigFile.new()
	for key: String in _values:
		config.set_value(SECTION, key, _values[key])
	config.save(PATH)


static func _apply(key: String) -> void:
	match key:
		"master":
			_set_bus_volume("Master", int(_values[key]))
		"music":
			_set_bus_volume("Music", int(_values[key]))
		"sfx":
			_set_bus_volume("SFX", int(_values[key]))
		"fullscreen":
			# Phones and browsers manage their own window.
			if not OS.has_feature("mobile") and not OS.has_feature("web"):
				var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if _values[key] else DisplayServer.WINDOW_MODE_WINDOWED
				DisplayServer.window_set_mode(mode)


# The project only has a Master bus by default; Music and SFX are created on first run
# so the sliders always have something to control.
static func _ensure_buses() -> void:
	for bus_name: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")


static func _set_bus_volume(bus_name: String, percent: int) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	AudioServer.set_bus_mute(index, percent <= 0)
	if percent > 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(clampf(percent / 100.0, 0.0, 1.0)))
