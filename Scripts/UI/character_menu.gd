extends CanvasLayer
## Autoload "CharacterMenu" (no class_name: it would clash with the autoload name): the player's character screen. Press C (or use Pause > Character) to
## view stats and to change the equipped weapon, armor and skills. It holds no rules: it reads
## GameState and calls GameState.equip() / equip_skill(), then redraws when GameState says
## something changed ("signal up, call down"). Built in code and styled by the in-game theme.

signal closed

const THEME: Theme = preload("res://Assets/Themes/ingame_ui_theme.tres")
const UI_FONT: FontFile = preload("res://Assets/Fonts/Jersey10-Regular.ttf")
const SHEET_DIR: String = "res://Assets/Art/Characters/Player/rowan_tiers/lvl%d/Swordsman_lvl%d_Idle_without_shadow.png"
const MIX_SHEET: String = "res://Assets/Art/Characters/Player/rowan_mix/a%d_w%d/Swordsman_a%d_w%d_Idle_without_shadow.png"
const PREVIEW_FRAMES: int = 12  # idle sheet: 12 frames per row, row 0 = facing down
const PREVIEW_FPS: float = 8.0
const SKILL_KEYS: Array[String] = ["Z", "X"]  # skill1 / skill2 input actions

enum Tab { STATS, WEAPON, ARMOR, SKILLS }

var is_open: bool = false

var _root: Control
var _gold: Label
var _tab_buttons: Array[Button] = []
var _preview: TextureRect
var _preview_atlas: AtlasTexture
var _preview_tier: int = -1  # armor * 10 + weapon
var _identity: Label
var _list: VBoxContainer
var _desc: Label
var _close_button: Button
var _tab: Tab = Tab.STATS
var _was_paused: bool = false
var _preview_time: float = 0.0


func _ready() -> void:
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS  # it runs while the tree is paused
	add_to_group(&"modal_panel")             # keeps the pause menu from stealing Esc
	InputActions.ensure()
	_build()
	_root.hide()
	visible = false  # the layer itself must be hidden: PauseMenu checks CanvasLayer.visible
	GameState.equipment_changed.connect(_refresh)
	GameState.skills_changed.connect(_refresh)
	GameState.gold_changed.connect(func(_gold_amount: int) -> void: _refresh())
	GameState.xp_changed.connect(func(_xp: int, _level: int) -> void: _refresh())
	GameState.potions_changed.connect(func(_count: int) -> void: _refresh())


# ---------------------------------------------------------------- open / close

# Only opens during play: not on the main menu, and not over a pause, shop or dialog.
func can_open() -> bool:
	if is_open or get_tree().paused:
		return false
	if get_tree().get_first_node_in_group(&"player") == null:
		return false
	for node: Node in get_tree().get_nodes_in_group(&"modal_panel"):
		if node != self and node is CanvasLayer and (node as CanvasLayer).visible:
			return false
	return true


func open(start_tab: Tab = Tab.STATS) -> void:
	if not can_open():
		return
	is_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_tab = start_tab
	_tab_buttons[_tab].set_pressed_no_signal(true)
	_desc.text = ""
	visible = true
	AudioManager.play_sfx(&"ui_open")
	_root.show()
	_refresh()
	_tab_buttons[_tab].grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.hide()
	visible = false
	get_tree().paused = _was_paused
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"character_menu")):
		get_viewport().set_input_as_handled()
		close()
	elif not is_open and event.is_action_pressed(&"character_menu") and can_open():
		get_viewport().set_input_as_handled()
		open()


func _process(delta: float) -> void:
	if not is_open or _preview_atlas == null:
		return
	_preview_time += delta
	var frame: int = int(_preview_time * PREVIEW_FPS) % PREVIEW_FRAMES
	_preview_atlas.region = Rect2(frame * 64, 0, 64, 64)


# ---------------------------------------------------------------- layout

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var character_theme: Theme = THEME.duplicate() as Theme
	character_theme.default_font = UI_FONT
	character_theme.set_font("font", &"TitleLabel", UI_FONT)
	character_theme.set_font_size("font_size", &"TitleLabel", 10)
	_root.theme = character_theme
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.06, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var window := Control.new()
	window.set_anchors_preset(Control.PRESET_CENTER)
	window.offset_left = -212.0
	window.offset_right = 212.0
	window.offset_top = -129.0
	window.offset_bottom = 129.0
	_root.add_child(window)

	var frame := Panel.new()
	frame.theme_type_variation = &"WindowFrame"
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	window.add_child(frame)

	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "CHARACTER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = -2.0
	title.offset_bottom = 16.0
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(title)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.clip_contents = true  # anything that still overflows is clipped, never drawn outside the frame
	margin.add_theme_constant_override("margin_left", 9)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 9)
	window.add_child(margin)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	margin.add_child(rows)

	# Tabs + gold
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	rows.add_child(top)
	var group := ButtonGroup.new()
	var names: Array[String] = ["Stats", "Weapon", "Armor", "Skills"]
	for i: int in names.size():
		var tab_button := Button.new()
		tab_button.text = names[i]
		tab_button.toggle_mode = true
		tab_button.button_group = group
		tab_button.custom_minimum_size = Vector2(58, 20)
		tab_button.pressed.connect(_select_tab.bind(i as Tab))
		top.add_child(tab_button)
		_tab_buttons.append(tab_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_gold = Label.new()
	_gold.theme_type_variation = &"GoldLabel"
	_gold.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_gold)

	# Left: Rowan preview. Right: tab content.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.custom_minimum_size = Vector2(0, 140)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(body)

	var left := PanelContainer.new()
	left.theme_type_variation = &"SlotPanel"
	left.custom_minimum_size = Vector2(100, 0)
	body.add_child(left)
	var left_column := VBoxContainer.new()
	left_column.alignment = BoxContainer.ALIGNMENT_CENTER
	left_column.add_theme_constant_override("separation", 2)
	left.add_child(left_column)
	_preview_atlas = AtlasTexture.new()
	_preview_atlas.region = Rect2(0, 0, 64, 64)
	_preview = TextureRect.new()
	_preview.texture = _preview_atlas
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # keep the pixels sharp
	_preview.custom_minimum_size = Vector2(80, 80)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left_column.add_child(_preview)
	_identity = Label.new()
	_identity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_column.add_child(_identity)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.clip_contents = true
	scroll.custom_minimum_size = Vector2(0, 140)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	# Bottom: description + close
	_desc = Label.new()
	_desc.theme_type_variation = &"HintLabel"
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(0, 22)
	rows.add_child(_desc)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	rows.add_child(bottom)
	_close_button = Button.new()
	_close_button.text = "Close  (C)"
	_close_button.custom_minimum_size = Vector2(88, 22)
	_close_button.pressed.connect(close)
	bottom.add_child(_close_button)


func _select_tab(tab: Tab) -> void:
	_tab = tab
	_desc.text = ""
	_refresh()


# ---------------------------------------------------------------- content

# Long text gets a smaller font instead of widening its row past the window frame.
func _fit(control: Control, text: String, short_limit: int = 14, long_limit: int = 18) -> void:
	TextFit.fit(control, text, short_limit, long_limit)


func _refresh() -> void:
	if not is_open:
		return
	_gold.text = "Gold  %d" % GameState.gold
	_update_preview()
	_identity.text = "%s\nLevel %d" % [GameState.player_name, GameState.level]
	_fit(_identity, GameState.player_name, 9, 12)
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	match _tab:
		Tab.STATS:
			_build_stats()
		Tab.WEAPON:
			_build_gear(ItemData.Category.WEAPON)
		Tab.ARMOR:
			_build_gear(ItemData.Category.ARMOR)
		Tab.SKILLS:
			_build_skills()


# The preview uses the same tier sheet as the in-game sprite (tier 0 is the Level 1 look).
func _update_preview() -> void:
	_preview.material = RowanSkin.shirt_material()  # bronze shirt when Bronze Armor is worn
	var look: Vector2i = GameState.look_pair()
	var key: int = look.x * 10 + look.y
	if key == _preview_tier:
		return
	_preview_tier = key
	if look.x == look.y:
		_preview_atlas.atlas = load(SHEET_DIR % [look.x, look.x]) as Texture2D
	else:
		_preview_atlas.atlas = load(MIX_SHEET % [look.x, look.y, look.x, look.y]) as Texture2D


func _build_stats() -> void:
	var weapon: ItemData = GameState.get_item(GameState.weapon_id)
	var armor: ItemData = GameState.get_item(GameState.armor_id)
	var next_xp: String = "MAX" if GameState.level >= GameState.MAX_LEVEL else str(GameState.xp_for_next_level())
	var missions: int = 0
	for count: Variant in GameState.completed_quests.values():
		missions += int(count)
	var skill_names: Array[String] = []
	for slot: int in GameState.SKILL_SLOTS:
		var skill: SkillData = GameState.skill_in_slot(slot + 1)
		skill_names.append(skill.display_name if skill != null else "-")
	var entries: Array = [
		["Courier Level", "%d / %d" % [GameState.level, GameState.MAX_LEVEL]],
		["Experience", "%d / %s" % [GameState.xp, next_xp]],
		["Max Health", str(int(GameState.max_health()))],
		["Attack Damage", str(int(GameState.weapon_damage()))],
		["Defense", "%d (letter -%d%%)" % [int(GameState.armor_defense()), roundi(GameState.letter_protection(GameState.armor_defense()) * 100.0)]],
		["Potions", "%d / %d" % [GameState.potions, GameState.MAX_POTIONS]],
		["Missions Done", str(missions)],
		["Weapon", weapon.display_name if weapon != null else "-"],
		["Armor", armor.display_name if armor != null else "-"],
		["Skill 1 (Z)", skill_names[0]],
		["Skill 2 (X)", skill_names[1]],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 1)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(grid)
	for entry: Array in entries:
		var label := Label.new()
		label.theme_type_variation = &"HintLabel"
		label.text = entry[0]
		grid.add_child(label)
		var value := Label.new()
		value.clip_text = true
		value.text = entry[1]
		_fit(value, value.text, 12, 16)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(value)


func _build_gear(category: ItemData.Category) -> void:
	for item: ItemData in GameState.items_in(category):
		if GameState.owns(item.id):
			_list.add_child(_make_gear_row(item))
	if _list.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "Nothing owned yet. Visit Bram's shop."
		_list.add_child(empty)


func _make_gear_row(item: ItemData) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size = Vector2(0, 28)

	var slot := PanelContainer.new()
	slot.theme_type_variation = &"SlotPanel"
	slot.custom_minimum_size = Vector2(26, 26)
	var icon := TextureRect.new()
	icon.texture = item.icon
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	row.add_child(slot)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", -3)
	var name_label := Label.new()
	name_label.text = item.display_name
	_fit(name_label, name_label.text)
	name_label.clip_text = true
	var stat_label := Label.new()
	stat_label.clip_text = true
	stat_label.theme_type_variation = &"HintLabel"
	stat_label.text = ("Damage %d" % int(item.damage)) if item.category == ItemData.Category.WEAPON else ("Defense %d" % int(item.defense))
	info.add_child(name_label)
	info.add_child(stat_label)
	row.add_child(info)

	var worn: bool = GameState.is_equipped(item.id)
	var action := Button.new()
	action.custom_minimum_size = Vector2(72, 22)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action.text = "Equipped" if worn else "Equip"
	action.add_theme_font_size_override("font_size", 8)
	action.disabled = worn
	action.pressed.connect(func() -> void:
		GameState.equip(item.id)
		_desc.text = "%s equipped." % item.display_name)
	action.mouse_entered.connect(func() -> void: _desc.text = item.description)
	action.focus_entered.connect(func() -> void: _desc.text = item.description)
	row.add_child(action)
	return row


func _build_skills() -> void:
	# Header: what each key currently casts.
	for slot: int in GameState.SKILL_SLOTS:
		var equipped: SkillData = GameState.skill_in_slot(slot + 1)
		var header := Label.new()
		header.theme_type_variation = &"HintLabel"
		header.clip_text = true
		header.text = "Slot %d (%s):  %s" % [slot + 1, SKILL_KEYS[slot], equipped.display_name if equipped != null else "empty"]
		_list.add_child(header)
	_list.add_child(HSeparator.new())
	var hidden: int = 0
	for skill: SkillData in GameState.all_skills():
		if GameState.owns_skill(skill.id):
			_list.add_child(_make_skill_row(skill))
		else:
			hidden += 1
	if hidden > 0:
		var shop_hint := Label.new()
		shop_hint.theme_type_variation = &"HintLabel"
		shop_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		shop_hint.text = "More skills are sold in Bram's shop."
		_list.add_child(shop_hint)


# One card per owned skill: icon, name + short stats on the left, slot buttons on the right.
func _make_skill_row(skill: SkillData) -> Control:
	var unlocked: bool = GameState.is_skill_unlocked(skill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size = Vector2(0, 30)

	var slot_panel := PanelContainer.new()
	slot_panel.theme_type_variation = &"SlotPanel"
	slot_panel.custom_minimum_size = Vector2(26, 26)
	slot_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon := TextureRect.new()
	icon.texture = skill.icon
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # skill art is 64 px; shrink it into the slot
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(22, 22)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_panel.add_child(icon)
	row.add_child(slot_panel)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 1)
	info.custom_minimum_size = Vector2(40, 0)
	var name_label := Label.new()
	name_label.text = skill.display_name
	_fit(name_label, name_label.text, 14, 18)
	var detail := Label.new()
	detail.theme_type_variation = &"HintLabel"
	detail.clip_text = true  # long text is cut instead of widening the row past the frame
	name_label.clip_text = true
	if unlocked:
		detail.text = "%ds cooldown, x%.1f dmg" % [int(skill.cooldown), skill.damage_multiplier]
	else:
		detail.text = "Unlocks at Level %d" % skill.unlock_level
	info.add_child(name_label)
	info.add_child(detail)
	row.add_child(info)

	for slot: int in GameState.SKILL_SLOTS:
		var current: bool = GameState.equipped_skills[slot] == skill.id
		var button := Button.new()
		button.custom_minimum_size = Vector2(46, 22)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.text = "Slot %d" % (slot + 1)
		if current:
			button.text = "In use"
		button.disabled = not unlocked or current
		button.tooltip_text = "Press %s in play" % SKILL_KEYS[slot]
		button.pressed.connect(func() -> void:
			GameState.equip_skill(slot + 1, skill.id)
			_desc.text = "%s set to Slot %d (key %s)." % [skill.display_name, slot + 1, SKILL_KEYS[slot]])
		button.mouse_entered.connect(func() -> void: _desc.text = skill.description)
		button.focus_entered.connect(func() -> void: _desc.text = skill.description)
		row.add_child(button)
	return row
