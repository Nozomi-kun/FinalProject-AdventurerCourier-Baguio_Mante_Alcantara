class_name InputActions
extends RefCounted
## Shared input helpers: makes sure every action exists, and lets touch controls
## feed the same actions the keyboard uses, so gameplay code never checks the platform.

# Last strength sent per action, so held touches don't spam identical events.
static var _last: Dictionary = {}


# Registers any missing actions with default keys. Existing actions are never touched.
static func ensure() -> void:
	_ensure(&"Left", [KEY_A, KEY_LEFT])
	_ensure(&"Right", [KEY_D, KEY_RIGHT])
	_ensure(&"Up", [KEY_W, KEY_UP])
	_ensure(&"Down", [KEY_S, KEY_DOWN])
	_ensure(&"attack", [KEY_J], [MOUSE_BUTTON_LEFT])
	_ensure(&"dodge", [KEY_SPACE])
	_ensure(&"use_potion", [KEY_Q])
	_ensure(&"interact", [KEY_E])
	_ensure(&"skill1", [KEY_Z])
	_ensure(&"skill2", [KEY_X])
	_ensure(&"character_menu", [KEY_C])


# On a phone every finger also arrives as an emulated left mouse click, which the "attack"
# action would treat as a sword swing (touching the joystick attacked). Dropping the mouse
# binding leaves attack to the J key and the on-screen attack button only.
static func remove_mouse_from_attack() -> void:
	if not InputMap.has_action(&"attack"):
		return
	for event: InputEvent in InputMap.action_get_events(&"attack"):
		if event is InputEventMouseButton:
			InputMap.action_erase_event(&"attack", event)


# Sends an action event with a 0..1 strength. parse_input_event (not Input.action_press)
# is used on purpose: it also triggers _input/_unhandled_input, which interactables rely on.
static func send(action: StringName, strength: float) -> void:
	var s: float = clampf(strength, 0.0, 1.0)
	# Compare with the live Input state too: if the engine released the action on its own
	# (focus loss, pause), the cached value is stale and a button would stay dead.
	if is_equal_approx(float(_last.get(action, 0.0)), s) and is_equal_approx(Input.get_action_strength(action), s):
		return
	_last[action] = s
	var event := InputEventAction.new()
	event.action = action
	event.pressed = s > 0.0
	event.strength = s
	Input.parse_input_event(event)


static func _ensure(action: StringName, keys: Array, mouse_buttons: Array = []) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for code: int in keys:
		var key := InputEventKey.new()
		key.physical_keycode = code as Key
		InputMap.action_add_event(action, key)
	for button: int in mouse_buttons:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = button as MouseButton
		InputMap.action_add_event(action, mouse)
