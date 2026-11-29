extends CanvasLayer
## On-screen controls for phones/tablets. The layout lives in touch_controls.tscn:
## open it and drag buttons around in the 2D editor. This script only hides the
## controls on PC and feeds the cooldown sweeps.

# Turn on in the Inspector to preview the controls on PC.
@export var show_on_desktop: bool = false

@onready var _root: Control = $Root
@onready var _dodge: TouchButton = $Root/ActionCluster/Dodge
@onready var _skill1: TouchButton = $Root/ActionCluster/Skill1
@onready var _skill2: TouchButton = $Root/ActionCluster/Skill2

var _player: Node
var _skills: SkillComponent


func _ready() -> void:
	InputActions.ensure()
	# Hidden controls ignore input too, because buttons check is_visible_in_tree().
	var show_controls: bool = show_on_desktop or _is_mobile_platform()
	_root.visible = show_controls
	if show_controls:
		InputActions.remove_mouse_from_attack()  # only the attack button swings on touch
	set_process(show_controls)


func _process(_delta: float) -> void:
	_find_player()
	if _player == null:
		return
	# Flash Step cooldown comes from the player; skill cooldowns from its SkillComponent.
	if _player.has_method("get_flash_cooldown"):
		var flash: Vector2 = _player.call("get_flash_cooldown")
		_dodge.set_cooldown(flash.x, flash.y)
	if _skills != null:
		var slots: Array[TouchButton] = [_skill1, _skill2]
		for i in slots.size():
			var cooldown: Vector2 = _skills.get_cooldown(i + 1)
			slots[i].set_cooldown(cooldown.x, cooldown.y)
			slots[i].set_locked(not _skills.is_unlocked(i + 1))


# The player may spawn after this layer is ready, so look it up lazily.
func _find_player() -> void:
	if _player != null and is_instance_valid(_player):
		return
	_player = get_tree().get_first_node_in_group("player")
	_skills = null
	if _player != null:
		_skills = _player.get_node_or_null("SkillComponent") as SkillComponent


# Platform check instead of DisplayServer.is_touchscreen_available(): that returns true on
# touch-capable Windows laptops/monitors, which would wrongly show the controls on PC.
# "mobile" is true only for native Android/iOS exports; web_* covers phone browsers.
func _is_mobile_platform() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
