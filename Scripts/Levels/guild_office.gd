extends Node2D
## Guild Office hub. Wires every interactable to its dialogue / panel, spawns the player, applies
## the saved stats and fits the camera to the room.
## Every interaction is a short "flow": talk -> open a panel -> react to the result. The player
## is locked while a flow runs and extra presses are ignored (_busy).

const ROOM_SIZE: Vector2i = Vector2i(480, 320)
# Fallback used only if the scene has no SpawnPoints/default marker.
const FALLBACK_SPAWN: Vector2 = Vector2(420, 84)
# Marker2D names under SpawnPoints. Move the markers in the editor to change where the player appears.
const DEFAULT_SPAWN: StringName = &"default"
# Tried in order when `player_scene` is not assigned in the Inspector.
const PLAYER_CANDIDATES: Array[String] = [
	"res://Scenes/Actors/player.tscn",
]
const ALDOUS: DialogueSet = preload("res://Data/Dialogue/aldous.tres")
const MIRA: DialogueSet = preload("res://Data/Dialogue/mira.tres")
const BRAM: DialogueSet = preload("res://Data/Dialogue/bram.tres")
const WARDROBE: DialogueSet = preload("res://Data/Dialogue/wardrobe.tres")

@export var player_scene: PackedScene

@onready var _objects: Node2D = $Objects
@onready var _dialogue: DialogueBox = $DialogueBox
@onready var _shop: ShopPanel = $ShopPanel
@onready var _quest_board: QuestBoardPanel = $QuestBoardPanel
@onready var _confirm: ConfirmDialog = $ConfirmDialog
@onready var _hud: Hud = $Hud
# Joystick and buttons. Hidden during panels/dialogue so they never cover them (layer 100 sits above).
@onready var _touch_root: Control = $TouchControls/Root
@onready var _front_door: Area2D = $Exits/FrontDoorExit

var _player: Node2D
var _busy: bool = false
var _lock_count: int = 0
var _training_hint_given: bool = false
var _touch_enabled: bool = false  # the touch script shows its Root only on phones


func _ready() -> void:
	AudioManager.play_track(&"guild")
	_touch_enabled = _touch_root.visible
	_connect_interact("Objects/ReceptionDesk", _on_reception)
	_connect_interact("Objects/QuestBoard", _on_quest_board)
	_connect_interact("Objects/QuartermasterCounter", _on_shop)
	_connect_interact("Objects/WardrobeMirror", _on_wardrobe)
	_connect_interact("Objects/GuildLedger", _on_ledger)
	for child: Node in _objects.get_children():
		var talker: TalkInteractable = child as TalkInteractable
		if talker != null:
			talker.interacted.connect(_on_talk.bind(talker))
	_spawn_player()
	GameState.equipment_changed.connect(_on_equipment_changed)
	GameState.potions_changed.connect(_on_state_potions_changed)
	GameState.quest_changed.connect(_prepare_front_door)
	_front_door.body_entered.connect(_on_front_door_entered)
	_prepare_front_door()


# Where to put the player: the scene we just came from may have asked for a specific marker
# (e.g. "training_door" when returning from the Training Yard); otherwise use the default.
func _get_spawn_position() -> Vector2:
	var requested: StringName = SpawnRouter.consume()
	var marker: Marker2D = get_node_or_null("SpawnPoints/%s" % requested) as Marker2D
	if marker == null:
		if requested != &"":
			push_warning("No spawn point '%s'; using the default." % requested)
		marker = get_node_or_null("SpawnPoints/%s" % DEFAULT_SPAWN) as Marker2D
	return marker.global_position if marker != null else FALLBACK_SPAWN


# Interactables are plain Area2Ds with a script, so connect by name instead of by type.
func _connect_interact(path: NodePath, handler: Callable) -> void:
	var node: Node = get_node_or_null(path)
	if node != null:
		node.connect("interacted", handler)


func _spawn_player() -> void:
	var player: Node2D = get_node_or_null("Objects/Player") as Node2D
	if player == null:
		var scene: PackedScene = player_scene
		if scene == null:
			for path: String in PLAYER_CANDIDATES:
				if ResourceLoader.exists(path):
					scene = load(path)
					break
		if scene == null:
			push_warning("No player scene found. Assign 'Player Scene' on the GuildOffice root.")
			return
		player = scene.instantiate() as Node2D
		player.name = "Player"
		_objects.add_child(player)  # inside the y-sorted node so it sorts with furniture

	# Outside the if, so a hand-placed Player is moved to the spawn point too.
	player.global_position = _get_spawn_position()
	player.set("footstep_surface", &"wood")  # the guild hall has a wooden floor

	if player is CollisionObject2D:
		# Layer 2 = Player, mask 1 = World (walls and furniture), matching the GDD.
		(player as CollisionObject2D).collision_layer = 2
		(player as CollisionObject2D).collision_mask = 1
	var cam: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = ROOM_SIZE.x
		cam.limit_bottom = ROOM_SIZE.y
		# Skip the smoothing slide from the editor position on the first frame.
		cam.reset_smoothing()

	_player = player
	# Saved level, weapon, armor and potions go onto the live player (and it is healed).
	GameState.apply_to_player(_player)
	if _player.has_signal("potions_changed"):
		_player.connect("potions_changed", _on_player_potions_changed)


# ---------------------------------------------------------------- flows

func _on_reception() -> void:
	if not _begin():
		return
	var greeting: StringName = &"default"
	if GameState.times_completed(&"q06") > 0:
		greeting = &"frostbound"
	elif GameState.times_completed(&"q05") > 0:
		greeting = &"champion"
	elif GameState.times_completed(&"q04") > 0:
		greeting = &"legend"
	elif GameState.times_completed(&"q03") > 0:
		greeting = &"master"
	elif GameState.times_completed(&"q01") > 0:
		greeting = &"veteran"
	await _talk(ALDOUS, greeting)
	_end()


func _on_quest_board() -> void:
	if not _begin():
		return
	if not GameState.training_done and not _training_hint_given and GameState.times_completed(&"q01") == 0:
		_training_hint_given = true  # nag once per visit, not on every press
		await _talk(MIRA, &"training_hint")
	else:
		await _talk(MIRA, &"greeting")
	_quest_board.open_board()
	var quest: QuestData = await _quest_board.finished
	if quest != null:
		await _accept_quest(quest)
	_end()


func _accept_quest(quest: QuestData) -> void:
	GameState.accept_quest(quest.id)
	AudioManager.play_sfx(&"quest_accept")
	var lines: Array[String] = []
	for line: String in quest.briefing:
		lines.append(line)
	if not lines.is_empty():
		_dialogue.show_dialogue(MIRA.speaker, lines)
		await _dialogue.finished
	if quest.scene_path.is_empty() or not ResourceLoader.exists(quest.scene_path):
		# The level is not built yet: nothing to depart to, so don't leave a dead quest active.
		GameState.clear_active_quest()
		_hud.show_toast("The road to %s is not open yet." % quest.destination)
		return
	_hud.show_toast("Head out the front door when you are ready.")


func _on_shop() -> void:
	if not _begin():
		return
	await _talk(BRAM, &"greeting")
	_shop.open_shop()
	await _shop.closed
	_end()


func _on_wardrobe() -> void:
	if not _begin():
		return
	await _talk(WARDROBE, &"default")
	_end()


func _on_ledger() -> void:
	if not _begin():
		return
	_confirm.ask("SAVE GAME", "Save your progress here?", "Save", "Cancel")
	var yes: bool = await _confirm.answered
	if yes:
		_hud.show_toast("Progress saved." if GameState.save_game() else "Could not save the game.")
	_end()


func _on_talk(talker: TalkInteractable) -> void:
	if talker.dialogue == null or not _begin():
		return
	await _talk(talker.dialogue, talker.dialogue_key)
	_end()


func _talk(dialogue_set: DialogueSet, key: StringName) -> void:
	var lines: Array[String] = dialogue_set.get_lines(key)
	# Guard first: show_dialogue returns silently for empty lines or an open box, and then
	# `finished` would never fire and the await below would hang forever.
	if lines.is_empty() or _dialogue.is_open:
		return
	_dialogue.show_dialogue(dialogue_set.speaker, lines)
	await _dialogue.finished


func _begin() -> bool:
	if _busy:
		return false
	_busy = true
	_lock_count += 1
	_touch_root.visible = false
	if _player != null:
		_player.set_physics_process(false)
		_player.set("velocity", Vector2.ZERO)
	return true


func _end() -> void:
	_busy = false
	_lock_count = maxi(_lock_count - 1, 0)
	if _lock_count == 0:
		_touch_root.visible = _touch_enabled
	if _lock_count == 0 and _player != null:
		_player.set_physics_process(true)


# ---------------------------------------------------------------- front door

func _prepare_front_door() -> void:
	# If a quest with a built level is active, the door loads it (lobby_exit does the work).
	var quest: QuestData = GameState.get_quest(GameState.active_quest)
	_front_door.set("target_scene", quest.scene_path if quest != null else "")


func _on_front_door_entered(_body: Node2D) -> void:
	var target: String = _front_door.get("target_scene")
	if not target.is_empty():
		return
	_hud.show_toast("Take a delivery from the quest board first." if GameState.active_quest == &"" else "The road is not open yet.")
	if _player != null:
		_player.global_position.y += 14.0  # step back out of the doorway so it can trigger again


# ---------------------------------------------------------------- GameState <-> player sync

func _on_equipment_changed() -> void:
	GameState.apply_to_player(_player)


# The two handlers compare before writing, which stops them echoing each other forever.
func _on_player_potions_changed(count: int) -> void:
	if count != GameState.potions:
		GameState.set_potions(count)


func _on_state_potions_changed(count: int) -> void:
	if _player != null and int(_player.get("potion_count")) != count:
		_player.set("potion_count", count)
		_player.emit_signal("potions_changed", count)
