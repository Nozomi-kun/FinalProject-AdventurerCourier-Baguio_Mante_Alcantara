class_name virtualJoystick
extends Control
## Floating joystick. The Pad/Nub child nodes sit at a "home" spot you can move in the editor;
## when a thumb lands in the left part of the screen the pad jumps under it, and returns
## home on release. It drives the movement actions, so player code stays platform-agnostic.

@export var radius: float = 30.0
@export var dead_zone: float = 0.15
@export_range(0.1, 0.9) var zone_width_fraction: float = 0.45
@export var idle_alpha: float = 0.45
@export var active_alpha: float = 0.95
@export var left_action: StringName = &"Left"
@export var right_action: StringName = &"Right"
@export var up_action: StringName = &"Up"
@export var down_action: StringName = &"Down"

@onready var _pad: TextureRect = $Pad
@onready var _nub: TextureRect = $Pad/Nub

var _finger: int = -1
var _origin: Vector2 = Vector2.ZERO
var _offset: Vector2 = Vector2.ZERO
var _home_offsets: Vector4 = Vector4.ZERO  # left, top, right, bottom of the pad's anchored home


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_offsets = Vector4(_pad.offset_left, _pad.offset_top, _pad.offset_right, _pad.offset_bottom)
	_pad.modulate.a = idle_alpha
	_center_nub()
	visibility_changed.connect(_on_visibility_changed)


# Hiding the pad (panels, dialogue) would swallow the finger-up event, so let go here.
func _on_visibility_changed() -> void:
	if not is_visible_in_tree() and _finger != -1:
		_release()


# Raw touch events (with finger index) are used instead of Control GUI input,
# because GUI input only tracks one pointer and would block using buttons at the same time.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			var in_zone: bool = touch.position.x < get_viewport_rect().size.x * zone_width_fraction
			if _finger == -1 and in_zone:
				_finger = touch.index
				_origin = touch.position
				_offset = Vector2.ZERO
				_pad.global_position = _origin - _pad.size * 0.5
				_pad.modulate.a = active_alpha
				_center_nub()
		elif touch.index == _finger:
			_release()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _finger:
			_offset = (drag.position - _origin).limit_length(radius)
			_apply()
			_center_nub()


func _apply() -> void:
	var v: Vector2 = _offset / radius
	if v.length() < dead_zone:
		v = Vector2.ZERO
	InputActions.send(left_action, maxf(-v.x, 0.0))
	InputActions.send(right_action, maxf(v.x, 0.0))
	InputActions.send(up_action, maxf(-v.y, 0.0))
	InputActions.send(down_action, maxf(v.y, 0.0))


func _release() -> void:
	_finger = -1
	_offset = Vector2.ZERO
	_apply()
	# Restoring the saved offsets puts the pad back at its anchored home, even after a resize.
	_pad.offset_left = _home_offsets.x
	_pad.offset_top = _home_offsets.y
	_pad.offset_right = _home_offsets.z
	_pad.offset_bottom = _home_offsets.w
	_pad.modulate.a = idle_alpha
	_center_nub()


func _center_nub() -> void:
	_nub.position = _pad.size * 0.5 - _nub.size * 0.5 + _offset


func _exit_tree() -> void:
	if _finger != -1:
		_release()
