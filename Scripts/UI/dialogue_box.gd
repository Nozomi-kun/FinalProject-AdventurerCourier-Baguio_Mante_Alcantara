class_name DialogueBox
extends CanvasLayer
## Bottom-of-screen dialogue panel (GDD: "press E near an NPC to open a dialogue box; press E
## again to advance"). It only displays lines and reports `opened` / `finished`; the level
## decides what to do with the player while it is open ("signal up").
## Keep this node LAST in the level's scene tree: unhandled input reaches later nodes first,
## so the box can consume the E press that advances it before an NPC prompt sees it.

signal opened
signal finished

const CHARS_PER_SECOND: float = 60.0

@onready var _speaker: Label = $Root/Frame/Speaker
@onready var _text: Label = $Root/Frame/Margin/Text
@onready var _hint: Label = $Root/Frame/Hint

var is_open: bool = false

var _lines: Array[String] = []
var _index: int = 0
var _reveal_tween: Tween
# "Tap" on phones, "E" on PC. Uses the platform, not touchscreen detection, because touch
# laptops would otherwise show the phone wording.
var _key_name: String = "Tap" if OS.has_feature("mobile") else "E"


func _ready() -> void:
	hide()


func show_dialogue(speaker: String, lines: Array[String]) -> void:
	if lines.is_empty() or is_open:
		return
	_speaker.text = speaker
	_lines = lines
	_index = 0
	is_open = true
	show()
	opened.emit()
	_show_line()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	var advance: bool = event.is_action_pressed("interact")
	# A click or tap also advances, so mouse and phone players are not forced to find E.
	if event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		advance = advance or (click.pressed and click.button_index == MOUSE_BUTTON_LEFT)
	if advance:
		get_viewport().set_input_as_handled()
		_advance()


func _show_line() -> void:
	var line: String = _lines[_index]
	_text.text = line
	_text.visible_ratio = 0.0
	AudioManager.play_sfx(&"ui_click", -4.0)  # soft tick for each new line
	_hint.text = "%s: %s" % [_key_name, "Close" if _index == _lines.size() - 1 else "Next"]
	if _reveal_tween != null and _reveal_tween.is_valid():
		_reveal_tween.kill()
	# Typewriter reveal: a first press while it runs completes the line, a second one advances.
	_reveal_tween = create_tween()
	_reveal_tween.tween_property(_text, "visible_ratio", 1.0, maxf(0.15, line.length() / CHARS_PER_SECOND))


func _advance() -> void:
	if _text.visible_ratio < 1.0:
		if _reveal_tween != null and _reveal_tween.is_valid():
			_reveal_tween.kill()
		_text.visible_ratio = 1.0
		return
	_index += 1
	if _index >= _lines.size():
		_close()
	else:
		_show_line()


func _close() -> void:
	is_open = false
	hide()
	finished.emit()
