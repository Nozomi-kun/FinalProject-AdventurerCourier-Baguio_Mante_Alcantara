class_name ShopPanel
extends CanvasLayer
## Bram's equipment shop. Rows are built from GameState's item catalog, so a new item is just
## a new ItemData .tres. All buying rules live in GameState; this only shows them.

signal closed

const ICON_SHEET: Texture2D = preload("res://Assets/Art/UI/RPGPack/Icons.png")
const COIN_REGION: Rect2 = Rect2(19, 147, 10, 10)

@onready var _gold: Label = $Root/Window/Content/Rows/TopRow/GoldBox/GoldLabel
@onready var _gems: Label = $Root/Window/Content/Rows/TopRow/GoldBox/GemLabel
@onready var _weapons_tab: Button = $Root/Window/Content/Rows/TopRow/WeaponsTab
@onready var _armor_tab: Button = $Root/Window/Content/Rows/TopRow/ArmorTab
@onready var _supplies_tab: Button = $Root/Window/Content/Rows/TopRow/SuppliesTab
@onready var _skills_tab: Button = $Root/Window/Content/Rows/TopRow/SkillsTab
@onready var _list: VBoxContainer = $Root/Window/Content/Rows/ItemScroll/ItemList
@onready var _desc: Label = $Root/Window/Content/Rows/DescLabel
@onready var _close_button: Button = $Root/Window/Content/Rows/BottomRow/CloseButton
@onready var _close_x: Button = $Root/Window/CloseX

var _category: ItemData.Category = ItemData.Category.WEAPON
var _skills_mode: bool = false  # the Skills tab lists SkillData instead of ItemData
var _coin: AtlasTexture


func _ready() -> void:
	add_to_group(&"modal_panel")
	hide()
	_coin = AtlasTexture.new()
	_coin.atlas = ICON_SHEET
	_coin.region = COIN_REGION
	var group := ButtonGroup.new()
	for tab: Button in [_weapons_tab, _armor_tab, _supplies_tab, _skills_tab]:
		tab.button_group = group
	_weapons_tab.pressed.connect(_select_category.bind(ItemData.Category.WEAPON))
	_armor_tab.pressed.connect(_select_category.bind(ItemData.Category.ARMOR))
	_supplies_tab.pressed.connect(_select_category.bind(ItemData.Category.SUPPLY))
	_skills_tab.pressed.connect(_select_skills)
	_close_button.pressed.connect(close_shop)
	_close_x.pressed.connect(close_shop)
	GameState.gold_changed.connect(_on_gold_changed)
	GameState.gems_changed.connect(_on_gems_changed)
	GameState.skills_changed.connect(func() -> void:
		if visible and _skills_mode:
			_rebuild_rows())


func open_shop() -> void:
	_weapons_tab.set_pressed_no_signal(true)
	_category = ItemData.Category.WEAPON
	_skills_mode = false
	_on_gold_changed(GameState.gold)
	_on_gems_changed(GameState.gems)
	_desc.text = "Pick an item to read about it."
	_rebuild_rows()
	show()
	AudioManager.play_sfx(&"ui_open")
	_weapons_tab.grab_focus()


func close_shop() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close_shop()


func _select_category(category: ItemData.Category) -> void:
	_category = category
	_skills_mode = false
	_rebuild_rows()


func _select_skills() -> void:
	_skills_mode = true
	_desc.text = "Skills are equipped on the Character screen (C)."
	_rebuild_rows()


func _on_gold_changed(gold: int) -> void:
	_gold.text = str(gold)


func _on_gems_changed(gems: int) -> void:
	_gems.text = str(gems)


func _rebuild_rows() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var index: int = 0
	if _skills_mode:
		for skill: SkillData in GameState.all_skills():
			_list.add_child(_make_skill_row(skill, index))
			index += 1
		return
	for item: ItemData in GameState.items_in(_category):
		_list.add_child(_make_row(item, index))
		index += 1


func _make_row(item: ItemData, row_index: int) -> Control:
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
	TextFit.fit(name_label, item.display_name)
	var stat_label := Label.new()
	stat_label.theme_type_variation = &"HintLabel"
	stat_label.text = _stat_text(item)
	info.add_child(name_label)
	info.add_child(stat_label)
	row.add_child(info)

	var price := HBoxContainer.new()
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price.add_theme_constant_override("separation", 3)
	var currency := TextureRect.new()
	if item.gem_price > 0:
		currency.texture = preload("res://Assets/Art/UI/Hud/gem_icon.svg")
		currency.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		currency.custom_minimum_size = Vector2(12, 12)
	else:
		currency.texture = _coin
	currency.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var price_label := Label.new()
	price_label.theme_type_variation = &"GoldLabel"
	if item.gem_price > 0:
		price_label.text = str(item.gem_price)
	else:
		price_label.text = "Free" if item.price == 0 else str(item.price)
	if (item.gem_price > 0) or item.price > 0:
		price.add_child(currency)
	price.add_child(price_label)
	price.custom_minimum_size = Vector2(50, 0)
	row.add_child(price)

	var action := Button.new()
	action.custom_minimum_size = Vector2(104, 24)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_action(action, item)
	action.pressed.connect(_on_action.bind(item, row_index))
	action.mouse_entered.connect(_show_desc.bind(item))
	action.focus_entered.connect(_show_desc.bind(item))
	row.add_child(action)
	return row


func _stat_text(item: ItemData) -> String:
	match item.category:
		ItemData.Category.WEAPON:
			var current: ItemData = GameState.get_item(GameState.weapon_id)
			var text: String = "Damage %d" % int(item.damage)
			if current != null and current != item:
				text += "  (%+d)" % int(item.damage - current.damage)
			return text
		ItemData.Category.ARMOR:
			var current: ItemData = GameState.get_item(GameState.armor_id)
			var text: String = "Defense %d" % int(item.defense)
			if current != null and current != item:
				text += "  (%+d)" % int(item.defense - current.defense)
			if item.defense > 0.0:
				text += "  -  letter damage -%d%%" % roundi(GameState.letter_protection(item.defense) * 100.0)
			return text
		_:
			return "Heals %d  -  you carry %d/%d" % [int(item.heal), GameState.potions, GameState.MAX_POTIONS]


func _style_action(action: Button, item: ItemData) -> void:
	var is_gear: bool = item.category != ItemData.Category.SUPPLY
	if is_gear and GameState.owns(item.id):
		var worn: bool = GameState.is_equipped(item.id)
		action.text = "Equipped" if worn else "Equip"
		action.disabled = worn
	elif not is_gear and GameState.potions >= GameState.MAX_POTIONS:
		action.text = "Full"
		action.disabled = true
	else:
		action.text = "Buy"


func _on_action(item: ItemData, row_index: int) -> void:
	var is_gear: bool = item.category != ItemData.Category.SUPPLY
	if is_gear and GameState.owns(item.id):
		GameState.equip(item.id)
		AudioManager.play_sfx(&"equip")
		_desc.text = "%s equipped." % item.display_name
	else:
		var error: String = GameState.buy(item)
		if error.is_empty():
			AudioManager.play_sfx(&"coin")
			if is_gear:
				AudioManager.play_sfx(&"equip")
			_desc.text = "Bought %s." % item.display_name if not is_gear else "Bought and equipped %s." % item.display_name
		else:
			_desc.text = error
	_rebuild_rows()
	_focus_row(row_index)


func _show_desc(item: ItemData) -> void:
	_desc.text = item.description


# Rows are rebuilt after every purchase, so put keyboard/gamepad focus back where it was.
func _focus_row(row_index: int) -> void:
	await get_tree().process_frame  # the old rows are freed and the new ones laid out next frame
	if not visible or row_index >= _list.get_child_count():
		return
	var row: Node = _list.get_child(row_index)
	var action: Button = row.get_child(row.get_child_count() - 1) as Button
	if action != null and not action.disabled:
		action.grab_focus()
	else:
		_weapons_tab.grab_focus()


# ---------------------------------------------------------------- skills tab

func _make_skill_row(skill: SkillData, row_index: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.custom_minimum_size = Vector2(0, 28)

	var slot := PanelContainer.new()
	slot.theme_type_variation = &"SlotPanel"
	slot.custom_minimum_size = Vector2(26, 26)
	var icon := TextureRect.new()
	icon.texture = skill.icon
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # skill art is 64 px; shrink it into the slot
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(22, 22)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	row.add_child(slot)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 1)
	var name_label := Label.new()
	name_label.text = skill.display_name
	TextFit.fit(name_label, skill.display_name)
	var stat_label := Label.new()
	stat_label.theme_type_variation = &"HintLabel"
	stat_label.text = "Cooldown %ds  -  x%.1f damage  -  Lv %d" % [int(skill.cooldown), skill.damage_multiplier, skill.unlock_level]
	info.add_child(name_label)
	info.add_child(stat_label)
	row.add_child(info)

	var owned: bool = GameState.owns_skill(skill.id)
	var price := HBoxContainer.new()
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price.add_theme_constant_override("separation", 3)
	price.custom_minimum_size = Vector2(50, 0)
	if not owned and skill.price > 0:
		var coin := TextureRect.new()
		coin.texture = _coin
		coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		price.add_child(coin)
	var price_label := Label.new()
	price_label.theme_type_variation = &"GoldLabel"
	price_label.text = "Known" if owned else ("Free" if skill.price == 0 else str(skill.price))
	price.add_child(price_label)
	row.add_child(price)

	var action := Button.new()
	action.custom_minimum_size = Vector2(72, 24)
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action.text = "Owned" if owned else "Buy"
	action.disabled = owned
	action.pressed.connect(_on_skill_action.bind(skill, row_index))
	action.mouse_entered.connect(func() -> void: _desc.text = skill.description)
	action.focus_entered.connect(func() -> void: _desc.text = skill.description)
	row.add_child(action)
	return row


func _on_skill_action(skill: SkillData, row_index: int) -> void:
	var error: String = GameState.buy_skill(skill)
	if error.is_empty():
		AudioManager.play_sfx(&"coin")
		_desc.text = "Learned %s! Equip it on the Character screen (C)." % skill.display_name
	else:
		_desc.text = error
	_rebuild_rows()
	_focus_row(row_index)
