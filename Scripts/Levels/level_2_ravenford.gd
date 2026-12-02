extends Node2D
## Level 2: "The Ravenford Run" (GDD Section IV). A linear road through Hollow Pass from the
## Guild Gate (west) to Ravenford Gate (east): four ambush zones (wolves, bandits, skeletons,
## the Bandit Captain), a side trail to the Watchtower Cache and a potion pickup.
## Same wiring model as Level 1: the pieces only emit signals, this script reacts to them.
##
## Rewards: enemy XP/gold and the cache are paid as they happen; the mission reward and the
## no-potion bonus are paid on delivery; defeat loses 10% of carried gold (GDD).

const MAP_SIZE: Vector2i = Vector2i(3200, 1024)  # 200 x 64 tiles
const GUILD_SCENE: String = "res://Scenes/Levels/guild_office.tscn"
const FAIL_DELAY: float = 1.8
const NO_POTION_BONUS: int = 25
const DEFEAT_GOLD_LOSS: float = 0.10
const LETTER_DAMAGE_PER_HIT: float = 0.15
const MULT_PRISTINE: float = 1.25
const MULT_GOOD: float = 1.0
const MULT_DAMAGED: float = 0.5
const OBJECTIVE_MAIN: String = "Deliver the letter to Ravenford"

@export var quest_id: StringName = &"q02"
@export var signpost_dialogue: DialogueSet
@export var guard_dialogue: DialogueSet

@onready var _player: CharacterBody2D = $Objects/Player
@onready var _gate: DeliveryZone = $Objects/RavenfordGate
@onready var _guard: Npc = $Objects/SergeantThane
@onready var _zones: Node2D = $AmbushZones
@onready var _hud: Hud = $Hud
@onready var _mission_hud: TrainingHud = $MissionHud
@onready var _results: MissionResults = $MissionResults
@onready var _dialogue_box: DialogueBox = $DialogueBox  # last child on purpose, see DialogueBox

# Signpost node name -> dialogue key and the text painted on the board.
const SIGNPOSTS: Dictionary = {
	"SignStart": [&"start", "Ravenford >"],
	"SignTower": [&"tower", "Watchtower v"],
	"SignBarrow": [&"barrow", "Old Barrow >"],
}

var _potions_used: bool = false
var _cache_found: bool = false
var _cache_gems_collected: int = 0
var _delivered: bool = false
var _failed: bool = false
var _start_level: int = 1
var _last_potions: int = 0
var _enemy_xp: int = 0
var _enemy_gold: int = 0
var _letter_condition: float = 1.0


func _ready() -> void:
	AudioManager.stop_music()  # music is only for the main menu and the guild lobby
	AudioManager.play_ambience([&"wind", &"night"])  # quiet looping bed for this area
	if GameState.active_quest != quest_id:
		GameState.accept_quest(quest_id)  # running this scene straight from the editor (F6)
	_start_level = GameState.level
	_setup_player()
	_mission_hud.use_level_layout()
	_mission_hud.hide_checklist()
	_mission_hud.set_objective(OBJECTIVE_MAIN)
	_mission_hud.set_optional("Optional: Find the Watchtower Cache")
	_hud.set_letter_condition(_letter_condition)

	_gate.carrying_letter = true  # the satchel letter, handed over at the briefing
	_gate.letter_delivered.connect(_on_letter_delivered)
	_gate.delivery_refused.connect(func() -> void: _hud.show_toast("You need the letter."))
	_guard.talked.connect(_on_guard_talked)
	for cache_node: Node in get_tree().get_nodes_in_group(&"reward_caches"):
		var cache: CacheChest = cache_node as CacheChest
		if cache != null:
			cache.opened.connect(_on_cache_opened)
	for sign_name: String in SIGNPOSTS:
		var spec: Array = SIGNPOSTS[sign_name]
		var post: Node = $Objects.get_node(sign_name)
		(post.get_node("Board") as Label).text = spec[1]
		(post.get_node("Interactable") as LobbyInteractable).interacted.connect(_say.bind(signpost_dialogue, spec[0]))
	var quest: QuestData = GameState.get_quest(quest_id)  # its difficulty multipliers scale the enemies
	for zone: Node in _zones.get_children():
		var ambush: AmbushZone = zone as AmbushZone
		if ambush != null:
			ambush.apply_difficulty(quest)
			ambush.started.connect(_on_ambush_started.bind(ambush))
			ambush.cleared.connect(_on_ambush_cleared)
			ambush.enemy_died.connect(_on_enemy_died)
	for pickup: Node in get_tree().get_nodes_in_group(&"potion_pickups"):
		(pickup as PotionPickup).collected.connect(_on_potion_collected)

	_dialogue_box.opened.connect(_on_dialogue_opened)
	_dialogue_box.finished.connect(_on_dialogue_finished)
	_results.continue_pressed.connect(_on_results_continue)
	GameState.leveled_up.connect(_on_leveled_up)


func _setup_player() -> void:
	var start: Marker2D = $SpawnPoints/start as Marker2D
	_player.global_position = start.global_position
	# Layer 2 = Player, mask 1 = World (pass walls, barricades), same as the other levels.
	_player.collision_layer = 2
	_player.collision_mask = 1
	_player.set("footstep_surface", &"stone")  # which step sounds Rowan makes here
	var cam: Camera2D = _player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = MAP_SIZE.x
		cam.limit_bottom = MAP_SIZE.y
		cam.reset_smoothing()  # skip the slide from the editor position on frame one
	GameState.apply_to_player(_player)
	_last_potions = GameState.potions
	# Connected after apply_to_player so its own potions_changed emit is not counted as use.
	_player.connect(&"potions_changed", _on_player_potions_changed)
	_player.connect(&"player_died", _on_player_died)
	var health: HealthComponent = _player.get("health") as HealthComponent
	if health != null:
		health.damaged.connect(_on_player_took_hit)


func _on_player_took_hit(_amount: float, _from: Vector2) -> void:
	if not _failed and not _delivered:
		_set_letter_condition(_letter_condition - LETTER_DAMAGE_PER_HIT * GameState.letter_damage_multiplier())  # armor shields the letter


func _set_letter_condition(value: float) -> void:
	_letter_condition = clampf(value, 0.0, 1.0)
	_hud.set_letter_condition(_letter_condition)
	if _letter_condition <= 0.0:
		_fail_letter_destroyed()


func _fail_letter_destroyed() -> void:
	if _failed or _delivered:
		return
	_failed = true
	_mission_hud.set_objective("The letter was destroyed")
	_hud.show_toast("The letter is ruined! Mission failed.")
	await get_tree().create_timer(FAIL_DELAY).timeout
	if not is_inside_tree():
		return
	GameState.clear_active_quest()
	GameState.save_game()
	AudioManager.play_sfx(&"mission_fail")
	_open_results("Mission Failed", ["The letter was destroyed in the fight.", "No reward was paid."], Color(1.0, 0.55, 0.5))


# ---------------------------------------------------------------- ambushes

func _on_ambush_started(zone: AmbushZone) -> void:
	var boss: bool = zone.name == &"A4_CaptainsAmbush"
	_mission_hud.show_ambush(zone)
	_mission_hud.set_objective("Defeat the Bandit Captain" if boss else "Defeat the ambushers")


func _on_ambush_cleared() -> void:
	_mission_hud.show_road_cleared()
	_mission_hud.set_objective(OBJECTIVE_MAIN)


func _on_enemy_died(_enemy: Enemy, xp: int, gold: int) -> void:
	_enemy_xp += xp
	_enemy_gold += gold
	GameState.add_xp(xp)
	GameState.add_gold(gold)


# Keeps the player's live stats in step with a mid-run level-up without the free full heal
# that apply_to_player() gives at the guild.
func _on_leveled_up(new_level: int) -> void:
	var health: HealthComponent = _player.get("health") as HealthComponent
	if health != null:
		var gained: float = GameState.max_health() - health.max_health
		health.max_health = GameState.max_health()
		health.current_health += gained
		health.health_changed.emit(health.current_health, health.max_health)
	_player.set("attack_damage", GameState.weapon_damage())
	_player.set("max_health", GameState.max_health())
	_mission_hud.show_level_unlocked(new_level)


# ---------------------------------------------------------------- pickups and props

func _on_potion_collected(pickup: PotionPickup) -> void:
	var carried: int = int(_player.get("potion_count"))
	if carried >= GameState.MAX_POTIONS:
		_hud.show_toast("You can't carry more potions.")
		return  # the potion stays on the road
	_player.set("potion_count", carried + 1)
	_player.emit_signal(&"potions_changed", carried + 1)
	_mission_hud.show_potion_pickup()
	AudioManager.play_sfx(&"item_pickup")
	pickup.queue_free()


func _on_player_potions_changed(count: int) -> void:
	if count < _last_potions:
		_potions_used = true  # forfeits the no-potion bonus
	_last_potions = count
	GameState.set_potions(count)  # GameState stays the single source of truth


func _on_cache_opened(_gold: int, gems: int) -> void:
	_cache_found = true
	_cache_gems_collected += gems
	GameState.add_gems(gems)
	_mission_hud.show_cache_collected(gems)


func _on_guard_talked(_npc: Npc) -> void:
	if not _delivered:
		_say(guard_dialogue, &"halt")


func _say(set_: DialogueSet, key: StringName) -> void:
	if set_ == null:
		push_warning("Level 2 is missing a DialogueSet for '%s'." % key)
		return
	_dialogue_box.show_dialogue(set_.speaker, set_.get_lines(key))


# The player reads Input directly, so pausing its physics processing is the simplest reliable
# way to hold Rowan still during a conversation (same approach as Level 1).
func _on_dialogue_opened() -> void:
	_player.set_physics_process(false)
	_player.velocity = Vector2.ZERO


func _on_dialogue_finished() -> void:
	if not _failed:
		_player.set_physics_process(true)


# ---------------------------------------------------------------- end of mission

func _on_letter_delivered() -> void:
	if _delivered or _failed:
		return
	_delivered = true
	_say(guard_dialogue, &"delivered")
	await _dialogue_box.finished
	_complete_mission()


func _complete_mission() -> void:
	var quest: QuestData = GameState.get_quest(quest_id)
	var first_time: bool = GameState.times_completed(quest_id) == 0
	var gold: int = quest.reward_gold if first_time else quest.repeat_gold
	var xp: int = quest.reward_xp if first_time else quest.repeat_xp
	var multiplier: float = MULT_PRISTINE if _letter_condition >= 0.7 else MULT_GOOD if _letter_condition >= 0.4 else MULT_DAMAGED
	gold = int(round(gold * multiplier))
	var condition_text: String = "Pristine (x1.25 gold)" if multiplier == MULT_PRISTINE else "Good (x1.00 gold)" if multiplier == MULT_GOOD else "Damaged (x0.50 gold)"
	var lines: Array[String] = ["Mission reward: +%d gold, +%d XP" % [gold, xp]]
	lines.append("Letter condition: " + condition_text)
	if not _potions_used:
		gold += NO_POTION_BONUS
		lines.append("No potions used: +%d gold" % NO_POTION_BONUS)
	if _cache_found:
		lines.append("Caches: +%d gems" % _cache_gems_collected)
	lines.append("Enemies defeated: +%d gold, +%d XP" % [_enemy_gold, _enemy_xp])
	GameState.add_gold(gold)
	GameState.add_xp(xp)
	GameState.complete_quest(quest_id)
	if GameState.level > _start_level:
		lines.append("Courier Level %d reached!" % GameState.level)
	if first_time:
		lines.append("Report to Mira: Silver Courier badge awaits.")
	GameState.save_game()  # autosave after a result screen (GDD)
	AudioManager.play_sfx(&"quest_complete")
	_open_results("Letter Delivered", lines, Color(1.0, 0.9, 0.4))


func _on_player_died() -> void:
	if _failed or _delivered:
		return
	_failed = true
	_mission_hud.set_objective("Mission failed")
	await get_tree().create_timer(FAIL_DELAY).timeout
	if not is_inside_tree():
		return
	var loss: int = int(floor(GameState.gold * DEFEAT_GOLD_LOSS))
	GameState.add_gold(-loss)
	GameState.clear_active_quest()
	GameState.save_game()
	AudioManager.play_sfx(&"mission_fail")
	_open_results("Mission Failed", ["The letter was lost.", "Gold lost: %d" % loss], Color(1.0, 0.55, 0.5))


func _open_results(title: String, lines: Array[String], accent: Color) -> void:
	_results.show_result(title, lines, accent)
	get_tree().paused = true


func _on_results_continue() -> void:
	get_tree().paused = false
	SpawnRouter.next_spawn = &""  # the guild's default spawn
	get_tree().change_scene_to_file(GUILD_SCENE)
