class_name QuestBoardPanel
extends CanvasLayer
## The guild quest board: pick a delivery, read its rewards, accept it. Quests come from
## QuestData resources via GameState. `finished` fires once when the board closes, carrying the
## accepted quest, or null if the player just left.

signal finished(quest: QuestData)

@onready var _list: VBoxContainer = $Root/Window/Content/Columns/ListColumn/QuestScroll/QuestList
@onready var _scroll: ScrollContainer = $Root/Window/Content/Columns/ListColumn/QuestScroll
@onready var _title: Label = $Root/Window/Content/Columns/DetailColumn/QuestTitle
@onready var _info: Label = $Root/Window/Content/Columns/DetailColumn/InfoLabel
@onready var _desc: Label = $Root/Window/Content/Columns/DetailColumn/DescLabel
@onready var _reward: Label = $Root/Window/Content/Columns/DetailColumn/RewardLabel
@onready var _bonus: Label = $Root/Window/Content/Columns/DetailColumn/BonusLabel
@onready var _status: Label = $Root/Window/Content/Columns/DetailColumn/StatusLabel
@onready var _accept: Button = $Root/Window/Content/Columns/DetailColumn/ButtonsRow/AcceptButton
@onready var _close: Button = $Root/Window/Content/Columns/DetailColumn/ButtonsRow/CloseButton
@onready var _close_x: Button = $Root/Window/CloseX

var _selected: QuestData
var _buttons: Dictionary = {}  # quest id -> Button


func _ready() -> void:
	add_to_group(&"modal_panel")
	hide()
	_accept.pressed.connect(_on_accept)
	_close.pressed.connect(_leave.bind(null))
	_close_x.pressed.connect(_leave.bind(null))


func open_board() -> void:
	_rebuild_list()
	var quests: Array[QuestData] = GameState.all_quests()
	if quests.is_empty():
		_show_empty()
	else:
		var first: QuestData = quests[0]
		for quest: QuestData in quests:
			if GameState.is_quest_unlocked(quest):
				first = quest
				break
		_select(first)
	show()
	AudioManager.play_sfx(&"ui_open")
	_focus_selected()
	_scroll_to_selected.call_deferred()


func _scroll_to_selected() -> void:
	_scroll.scroll_vertical = 0
	if _selected != null and _buttons.has(_selected.id):
		_scroll.ensure_control_visible(_buttons[_selected.id] as Control)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave(null)


func _rebuild_list() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_buttons.clear()
	var group := ButtonGroup.new()
	for quest: QuestData in GameState.all_quests():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, 26)
		# The destination is short enough for the list column (the full title is on the right).
		button.text = quest.destination
		TextFit.fit(button, quest.destination, 12, 16)
		if not GameState.is_quest_unlocked(quest):
			button.modulate = Color(0.7, 0.7, 0.7)  # greyed, but still selectable so its lock reason can be read
		button.pressed.connect(_select.bind(quest))
		_list.add_child(button)
		_buttons[quest.id] = button


func _select(quest: QuestData) -> void:
	_selected = quest
	var button: Button = _buttons.get(quest.id) as Button
	if button != null:
		button.set_pressed_no_signal(true)
	_title.text = quest.title
	TextFit.fit(_title, quest.title, 20, 28)
	_info.text = "%s  -  %s" % [quest.destination, quest.difficulty]
	_desc.text = quest.description
	var repeat: bool = GameState.times_completed(quest.id) > 0
	var gold: int = quest.repeat_gold if repeat else quest.reward_gold
	var xp: int = quest.repeat_xp if repeat else quest.reward_xp
	_reward.text = "%s: %d gold, %d XP" % ["Repeat" if repeat else "Reward", gold, xp]
	_bonus.text = "\n".join(quest.bonuses)
	var unlocked: bool = GameState.is_quest_unlocked(quest)
	_accept.disabled = not unlocked
	if not unlocked:
		var needed: QuestData = GameState.get_quest(quest.unlock_after)
		_status.text = "Complete %s first." % (needed.title if needed != null else "an earlier delivery")
	elif GameState.active_quest == quest.id:
		_status.text = "This letter is already in your satchel."
	else:
		_status.text = ""
	_show_gear_check(quest, unlocked)


# Tells the player, before they accept, whether Bram's shop should come first. A warning in
# orange for an under-equipped Rowan, green once he is ready; it never blocks Accept.
func _show_gear_check(quest: QuestData, unlocked: bool) -> void:
	_status.remove_theme_color_override("font_color")
	if not unlocked or GameState.active_quest == quest.id:
		return
	var advice: String = GameState.gear_advice(quest)
	if advice == "":
		return
	_status.text = advice
	var color: Color = Color(1.0, 0.7, 0.35) if GameState.is_underequipped(quest) else Color(0.55, 0.9, 0.55)
	_status.add_theme_color_override("font_color", color)


func _show_empty() -> void:
	_selected = null
	_title.text = "No deliveries"
	_info.text = ""
	_desc.text = "The board is empty. Check back later."
	_reward.text = ""
	_bonus.text = ""
	_status.text = ""
	_accept.disabled = true


func _focus_selected() -> void:
	if _selected != null and not _accept.disabled:
		_accept.grab_focus()
	elif _selected != null and _buttons.has(_selected.id):
		(_buttons[_selected.id] as Button).grab_focus()
	else:
		_close.grab_focus()


func _on_accept() -> void:
	if _selected != null and GameState.is_quest_unlocked(_selected):
		_leave(_selected)


func _leave(quest: QuestData) -> void:
	hide()
	finished.emit(quest)
