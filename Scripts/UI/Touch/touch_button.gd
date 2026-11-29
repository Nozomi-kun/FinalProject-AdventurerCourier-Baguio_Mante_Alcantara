@tool
class_name TouchButton
extends Control
## Round on-screen button for one Input Map action. The look comes from child nodes in
## touch_button.tscn, so everything is visible and editable in the editor.
## Several can be held at once (multi-touch) because each tracks its own finger.
## `diameter`, `icon` and `icon_tint` update live in the editor.

@export var action: StringName = &"attack"
@export var icon: Texture2D:
	set(value):
		icon = value
		_refresh()
@export var icon_tint: Color = Color.WHITE:
	set(value):
		icon_tint = value
		_refresh()
@export_range(24.0, 96.0, 1.0) var diameter: float = 48.0:
	set(value):
		diameter = value
		_refresh()
@export var vibrate_ms: int = 12  # haptic tick on press; Android needs the VIBRATE permission

@onready var _icon: TextureRect = $Icon
@onready var _lock: TextureRect = $Lock
@onready var _highlight: TextureRect = $Highlight
@onready var _cooldown: CooldownPie = $Cooldown
@onready var _time_label: Label = $TimeLabel

var locked: bool = false

var _remaining: float = 0.0
var _total: float = 0.0
var _finger: int = -1
var _tween: Tween


func _ready() -> void:
	_refresh()


# Called every frame by TouchControls; only touches the visuals when something changed.
func set_cooldown(remaining: float, total: float) -> void:
	if is_equal_approx(remaining, _remaining) and is_equal_approx(total, _total):
		return
	_remaining = remaining
	_total = total
	_update_visuals()


func set_locked(value: bool) -> void:
	if locked == value:
		return
	locked = value
	_update_visuals()


func _refresh() -> void:
	if not is_node_ready():
		return  # exported values are applied once more from _ready()
	custom_minimum_size = Vector2(diameter, diameter)
	size = custom_minimum_size
	pivot_offset = size * 0.5  # press animation scales around the centre
	_icon.texture = icon
	_update_visuals()


func _update_visuals() -> void:
	var cooling: bool = _remaining > 0.0 and _total > 0.0
	_cooldown.fraction = clampf(_remaining / _total, 0.0, 1.0) if cooling else 0.0
	_time_label.visible = cooling
	if cooling:
		_time_label.text = "%d" % ceili(_remaining) if _remaining >= 1.0 else "%.1f" % _remaining
	_lock.visible = locked
	_icon.visible = not locked
	var alpha: float = 0.45 if cooling else 1.0
	_icon.modulate = Color(icon_tint.r, icon_tint.g, icon_tint.b, icon_tint.a * alpha)


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree():
		return
	if not event is InputEventScreenTouch:
		return
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch.pressed:
		# Slightly larger hit area than the drawn circle: thumbs are imprecise.
		var center: Vector2 = global_position + pivot_offset
		if _finger == -1 and touch.position.distance_to(center) <= diameter * 0.5 * 1.3:
			_finger = touch.index
			_set_pressed(true)
			InputActions.send(action, 1.0)
	elif touch.index == _finger:
		_finger = -1
		_set_pressed(false)
		InputActions.send(action, 0.0)


func _exit_tree() -> void:
	if not Engine.is_editor_hint() and _finger != -1:
		InputActions.send(action, 0.0)


func _set_pressed(pressed: bool) -> void:
	_highlight.visible = pressed
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE * (0.92 if pressed else 1.0), 0.06)
	if pressed and vibrate_ms > 0 and DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(vibrate_ms)
