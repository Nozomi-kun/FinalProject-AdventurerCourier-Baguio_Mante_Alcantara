class_name ConfirmDialog
extends CanvasLayer
## Small Yes / No window ("Save your progress?"). Ask with ask(), then await `answered`.
## Esc counts as No. Joins the "modal_panel" group so the pause menu stays out of the way.

signal answered(yes: bool)

@onready var _title: Label = $Root/Window/Title
@onready var _message: Label = $Root/Window/Content/Rows/Message
@onready var _yes: Button = $Root/Window/Content/Rows/Buttons/YesButton
@onready var _no: Button = $Root/Window/Content/Rows/Buttons/NoButton


func _ready() -> void:
	add_to_group(&"modal_panel")
	hide()
	_yes.pressed.connect(_answer.bind(true))
	_no.pressed.connect(_answer.bind(false))


func ask(title: String, message: String, yes_text: String = "Yes", no_text: String = "No") -> void:
	_title.text = title
	_message.text = message
	_yes.text = yes_text
	_no.text = no_text
	show()
	_yes.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_answer(false)


func _answer(yes: bool) -> void:
	hide()
	answered.emit(yes)
