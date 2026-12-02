class_name TrainingHud
extends CanvasLayer
## Training Level overlay: current objective (top-centre), the four-step checklist from the
## GDD (top-right) and a short centre banner. The level pushes text in; this node holds no
## game logic. The combat HUD (health, potions) is a separate scene.

const STEP_COUNT: int = 4

@onready var _objective: Label = $Root/ObjectiveCard/Content/Objective
@onready var _optional: Label = $Root/ObjectiveCard/Content/Optional
@onready var _checklist: VBoxContainer = $Root/Checklist
@onready var _banner: Label = $Root/Banner

var _banner_tween: Tween
var _level_layout: bool = false


func _ready() -> void:
	_banner.modulate.a = 0.0


func set_objective(text: String) -> void:
	_objective.text = text


func set_optional(text: String) -> void:
	_optional.text = text
	_optional.visible = not text.is_empty()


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


func use_level_layout() -> void:
	_level_layout = true
	var banner_top: float = 56.0 if OS.has_feature("android") else 45.0
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -180.0
	_banner.offset_top = banner_top
	_banner.offset_right = 180.0
	_banner.offset_bottom = banner_top + 28.0
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_OFF


func show_ambush(zone: AmbushZone, seconds: float = 1.8) -> void:
	var enemy_groups: Dictionary = {}
	var enemies: Array = zone.get("_enemies") as Array
	for enemy: Enemy in enemies:
		if enemy == null or enemy.stats == null:
			continue
		var group: String = _ambush_group_name(enemy.stats.id, enemy.stats.display_name)
		enemy_groups[group] = true
	var names: Array[String] = []
	for group: String in enemy_groups:
		names.append(group)
	var targets: String = "the enemies" if names.is_empty() else " and ".join(names)
	show_banner("AMBUSH! Defeat %s" % targets, seconds, Color(0.55, 0.10, 0.10, 0.96))


func show_road_cleared(seconds: float = 1.6) -> void:
	show_banner("Road cleared", seconds, Color(0.12, 0.42, 0.20, 0.96))


func show_potion_pickup(seconds: float = 2.0) -> void:
	show_banner("+1 Healing Potion", seconds, Color(0.68, 0.20, 0.42, 0.96))


func show_cache_collected(gems: int, seconds: float = 2.0) -> void:
	show_banner("Cache collected! +%d gems" % gems, seconds, Color(0.12, 0.32, 0.62, 0.96))


func show_level_unlocked(level: int, seconds: float = 2.0) -> void:
	show_banner("Courier Level %d unlocked!" % level, seconds, Color(0.62, 0.9, 0.48, 0.97), Color(0.08, 0.19, 0.11, 1.0))


func _ambush_group_name(enemy_id: StringName, display_name: String) -> String:
	match enemy_id:
		&"goblin_raider": return "goblins"
		&"forest_wolf": return "wolves"
		&"road_bandit": return "bandits"
		&"skeleton_warrior": return "skeletons"
		&"bandit_captain": return "the Bandit Captain"
		&"bandit_warlord": return "Brask Redhand"
		&"corvin_dusk": return "Corvin Dusk"
		&"warlord_vane": return "Warlord Vane"
		&"hrolf_icefang": return "Hrolf Icefang"
	return display_name.to_lower()


func show_banner(text: String, seconds: float = 2.0, box_color: Color = Color.TRANSPARENT, text_color: Color = Color(1.0, 0.95, 0.8, 1.0)) -> void:
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner.text = text
	_banner.add_theme_color_override("font_color", text_color)
	if _level_layout and box_color.a > 0.0:
		var box := StyleBoxFlat.new()
		box.bg_color = box_color
		box.content_margin_left = 8.0
		box.content_margin_right = 8.0
		box.content_margin_top = 3.0
		box.content_margin_bottom = 3.0
		box.border_width_left = 2
		box.border_width_right = 2
		box.border_width_top = 2
		box.border_width_bottom = 2
		box.border_color = box_color.darkened(0.5)
		_banner.add_theme_stylebox_override("normal", box)
		_banner.add_theme_font_size_override("font_size", 7)
		var font: Font = _banner.get_theme_font("font")
		var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
		var box_width: float = clampf(text_width + 24.0, 100.0, 460.0)
		_banner.offset_left = -box_width * 0.5
		_banner.offset_right = box_width * 0.5
	elif _level_layout:
		_banner.remove_theme_stylebox_override("normal")
		_banner.remove_theme_font_size_override("font_size")
		_banner.offset_left = -180.0
		_banner.offset_right = 180.0
	_banner.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(seconds)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.4)
