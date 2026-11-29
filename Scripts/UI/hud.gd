class_name Hud
extends CanvasLayer
## In-game HUD: health bar, potion count, gold, level + XP, pause button and a toast line.
## It finds the player lazily and listens to signals, so it works in any level that has a
## player in the "player" group. Gold/level come from GameState.

@onready var _bar: ProgressBar = $Root/HealthBox/Rows/HpRow/Bar
@onready var _value: Label = $Root/HealthBox/Rows/HpRow/Bar/Value
@onready var _potion_count: Label = $Root/SatchelBox/Row/PotionCount
@onready var _gold: Label = $Root/SatchelBox/Row/Gold
@onready var _gem: Label = $Root/SatchelBox/Row/GemCount
@onready var _level: Label = $Root/LevelPanel/LevelRow/Level
@onready var _xp_bar: ProgressBar = $Root/LevelPanel/LevelRow/XpBar
@onready var _pause_button: Button = $Root/GearBox/Gear
@onready var _toast_panel: PanelContainer = $Root/ToastPanel
@onready var _toast: Label = $Root/ToastPanel/Toast
@onready var _letter_bar: ProgressBar = $Root/HealthBox/Rows/LetterRow/LetterBar
@onready var _letter_value: Label = $Root/HealthBox/Rows/LetterRow/LetterBar/LetterValue

var _player: Node
var _toast_tween: Tween


func _ready() -> void:
	GameState.gold_changed.connect(_on_gold_changed)
	GameState.gems_changed.connect(_on_gems_changed)
	GameState.xp_changed.connect(_on_xp_changed)
	_on_gold_changed(GameState.gold)
	_on_gems_changed(GameState.gems)
	_on_xp_changed(GameState.xp, GameState.level)
	# "Signal up": the HUD does not know the pause menu, it just asks whoever is in its group.
	_pause_button.pressed.connect(func() -> void: get_tree().call_group(&"pause_menu", &"open_menu"))


func _process(_delta: float) -> void:
	# The player may be created after this layer is ready, so keep looking until found.
	if _player == null or not is_instance_valid(_player):
		_bind_player()


func show_toast(text: String, seconds: float = 2.4) -> void:
	_toast.text = text
	_toast_panel.modulate.a = 0.0
	_toast_panel.show()
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.15)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(_toast_panel.hide)


func _bind_player() -> void:
	var player: Node = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var health: HealthComponent = player.get("health") as HealthComponent
	if health == null:
		return  # the player has not finished setting up yet; try again next frame
	_player = player
	health.health_changed.connect(_on_health_changed)
	_on_health_changed(health.current_health, health.max_health)
	player.connect("potions_changed", _on_potions_changed)
	_on_potions_changed(int(player.get("potion_count")))


func _on_health_changed(current: float, maximum: float) -> void:
	_bar.max_value = maximum
	_bar.value = current
	_value.text = "HP %d/%d" % [int(ceil(current)), int(maximum)]


func _on_potions_changed(count: int) -> void:
	_potion_count.text = "x%d" % count


func _on_gold_changed(gold: int) -> void:
	_gold.text = str(gold)


func _on_gems_changed(gems: int) -> void:
	_gem.text = str(gems)


# Letter condition: 1.0 = pristine, 0.0 = ruined. The bar turns red as it gets damaged.
func set_letter_condition(condition: float) -> void:
	condition = clampf(condition, 0.0, 1.0)
	_letter_bar.max_value = 1.0
	_letter_bar.value = condition
	if condition >= 0.7:
		_letter_value.text = "Letter 100%" if condition >= 0.999 else "Letter %d%%" % int(round(condition * 100.0))
		_letter_bar.modulate = Color(1, 1, 1)
	elif condition >= 0.4:
		_letter_value.text = "Letter %d%%" % int(round(condition * 100.0))
		_letter_bar.modulate = Color(1, 1, 1)
	else:
		_letter_value.text = "Letter %d%%" % int(round(condition * 100.0))
		_letter_bar.modulate = Color(1, 0.55, 0.5)


func _on_xp_changed(xp: int, level: int) -> void:
	_level.text = "Lv %d" % level
	if level >= GameState.MAX_LEVEL:
		_xp_bar.min_value = 0.0
		_xp_bar.max_value = 1.0
		_xp_bar.value = 1.0
		return
	# The bar shows progress inside the current level, not the lifetime total.
	var floor_xp: int = GameState.XP_FOR_LEVEL[level - 1]
	var next_xp: int = GameState.XP_FOR_LEVEL[level]
	_xp_bar.min_value = floor_xp
	_xp_bar.max_value = next_xp
	_xp_bar.value = xp
	
