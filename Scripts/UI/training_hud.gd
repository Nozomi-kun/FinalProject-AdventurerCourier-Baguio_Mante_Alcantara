class_name TrainingHud
extends CanvasLayer
## Training Level overlay: current objective (top-centre), the four-step checklist from the
## GDD (top-right) and a short centre banner. The level pushes text in; this node holds no
## game logic. The combat HUD (health, potions) is a separate scene.

const STEP_COUNT: int = 4

@onready var _objective: Label = $Root/Objective
@onready var _checklist: VBoxContainer = $Root/Checklist
@onready var _banner: Label = $Root/Banner

var _banner_tween: Tween


func _ready() -> void:
	_banner.modulate.a = 0.0


func set_objective(text: String) -> void:
	_objective.text = text


# index is 0-based (Move, Talk, Attack, Deliver).
func set_step(index: int, text: String, done: bool) -> void:
	if index < 0 or index >= _checklist.get_child_count():
		return
	var label: Label = _checklist.get_child(index) as Label
	label.text = "%s %s" % ["(x)" if done else "( )", text]
	label.modulate = Color(0.7, 1.0, 0.7) if done else Color.WHITE


# Level 1 reuses this overlay for its objective line and banners but has no checklist.
func hide_checklist() -> void:
	_checklist.hide()


func show_banner(text: String, seconds: float = 2.0) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner.text = text
	_banner.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(seconds)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.4)
