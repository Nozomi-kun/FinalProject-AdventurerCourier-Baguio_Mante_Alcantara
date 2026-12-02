extends Node
## Autoload "GameState": everything the player owns and has done (gold, XP, level, potions,
## equipment, quest progress) plus save/load. Scenes read it and listen to its signals;
## they never keep their own copy ("signal up, call down").

signal gold_changed(gold: int)
signal xp_changed(xp: int, level: int)
signal leveled_up(level: int)
signal potions_changed(count: int)
signal gems_changed(count: int)
signal equipment_changed
signal skills_changed
signal quest_changed
signal saved

const SAVE_PATH: String = "user://savegame.json"
const SAVE_VERSION: int = 1
const MAX_LEVEL: int = 10
const MAX_POTIONS: int = 3
const STARTING_GOLD: int = 20
const STARTING_GEMS: int = 0
const STARTING_POTIONS: int = 1
const BASE_HEALTH: float = 100.0
# Total XP needed to reach level 1..5 (GDD, Game Progression).
# Total XP needed to reach level i+1 (index = current level). Must have MAX_LEVEL entries.
const XP_FOR_LEVEL: Array[int] = [0, 50, 120, 220, 350, 520, 740, 1010, 1340, 1740]
const HEALTH_PER_LEVEL: float = 10.0
const DAMAGE_PER_LEVEL: float = 1.0

# Explicit lists: DirAccess can't reliably list res:// folders in an exported game.
const ITEM_PATHS: Array[String] = [
	"res://Data/Items/worn_shortsword.tres",
	"res://Data/Items/bronze_sword.tres",
	"res://Data/Items/iron_sword.tres",
	"res://Data/Items/silver_sword.tres",
	"res://Data/Items/mithral_sword.tres",
	"res://Data/Items/adamantite_sword.tres",
	"res://Data/Items/celestial_sword.tres",
	"res://Data/Items/padded_tunic.tres",
	"res://Data/Items/bronze_armor.tres",
	"res://Data/Items/iron_armor.tres",
	"res://Data/Items/silver_armor.tres",
	"res://Data/Items/mithral_armor.tres",
	"res://Data/Items/adamantite_armor.tres",
	"res://Data/Items/celestial_armor.tres",
	"res://Data/Items/healing_potion.tres",
]
const QUEST_PATHS: Array[String] = [
	"res://Data/Quests/q01_millbrook_letter.tres",
	"res://Data/Quests/q02_ravenford_run.tres",
	"res://Data/Quests/q03_stonehaven_dispatch.tres",
	"res://Data/Quests/q04_highcliff_relay.tres",
	"res://Data/Quests/q05_emberfall_ultimatum.tres",
	"res://Data/Quests/q06_frostgate_gambit.tres",
	"res://Data/Quests/q07_mistmere_causeway.tres",
	"res://Data/Quests/q08_hoarwind_crossing.tres",
]
const SKILL_PATHS: Array[String] = [
	"res://Data/Skills/skill_wind_slash.tres",
	"res://Data/Skills/skill_shield_bash.tres",
	"res://Data/Skills/skill_fireball.tres",
	"res://Data/Skills/skill_chain_lightning.tres",
]
const SKILL_SLOTS: int = 2  # skill1 (Z) and skill2 (X)
const DEFAULT_SKILLS: Array[StringName] = [&"wind_slash", &"shield_bash"]  # owned from the start
const STARTER_WEAPON: StringName = &"worn_shortsword"
const STARTER_ARMOR: StringName = &"padded_tunic"
const POTION_ID: StringName = &"healing_potion"

var player_name: String = "Rowan"
var gold: int = STARTING_GOLD
var gems: int = STARTING_GEMS
var xp: int = 0
var level: int = 1
var potions: int = STARTING_POTIONS
var weapon_id: StringName = STARTER_WEAPON
var armor_id: StringName = STARTER_ARMOR
var owned_items: Array[StringName] = [STARTER_WEAPON, STARTER_ARMOR]
var completed_quests: Dictionary = {}  # quest id (String) -> times completed
var active_quest: StringName = &""
var _run_snapshot: Dictionary = {}  # wallet/XP/potions when the mission started; restored on restart
var training_done: bool = false
var equipped_skills: Array[StringName] = DEFAULT_SKILLS.duplicate()  # index 0 = slot 1
var owned_skills: Array[StringName] = DEFAULT_SKILLS.duplicate()

var _skills: Dictionary = {}  # StringName -> SkillData
var _skill_order: Array[StringName] = []
var _items: Dictionary = {}   # StringName -> ItemData
var _item_order: Array[StringName] = []  # ITEM_PATHS order, so the shop lists items consistently
var _quests: Array[QuestData] = []


func _ready() -> void:
	_load_catalogs()


# ---------------------------------------------------------------- new / save / load

func new_game() -> void:
	player_name = "Rowan"
	gold = STARTING_GOLD
	gems = STARTING_GEMS
	xp = 0
	level = 1
	potions = STARTING_POTIONS
	weapon_id = STARTER_WEAPON
	armor_id = STARTER_ARMOR
	owned_items = [STARTER_WEAPON, STARTER_ARMOR]
	completed_quests = {}
	active_quest = &""
	training_done = false
	equipped_skills = DEFAULT_SKILLS.duplicate()
	owned_skills = DEFAULT_SKILLS.duplicate()
	_emit_all()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_PATH + ".bak")


func delete_save() -> void:
	for path: String in [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func save_game() -> bool:
	var owned: Array[String] = []
	for item_id: StringName in owned_items:
		owned.append(String(item_id))
	var data: Dictionary = {
		"save_version": SAVE_VERSION,
		"player_name": player_name,
		"level": level,
		"xp": xp,
		"gold": gold,
		"gems": gems,
		"potions": potions,
		"equipped": {"weapon": String(weapon_id), "armor": String(armor_id)},
		"owned_items": owned,
		"completed_quests": completed_quests,
		"training_done": training_done,
		"owned_skills": owned_skills.map(func(id: StringName) -> String: return String(id)),
		"skills": equipped_skills.map(func(id: StringName) -> String: return String(id)),
	}
	# Safe write (GDD): temp file first, keep one .bak, then swap the new file in.
	var tmp_path: String = SAVE_PATH + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("GameState: cannot write %s (error %d)" % [tmp_path, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, SAVE_PATH + ".bak")
	if DirAccess.rename_absolute(tmp_path, SAVE_PATH) != OK:
		push_warning("GameState: could not replace the save file.")
		return false
	saved.emit()
	return true


# Returns false (and leaves a fresh game) if there is no usable save, so Continue can never
# crash the game: it tries the save, then the backup, then gives up.
func load_game() -> bool:
	for path: String in [SAVE_PATH, SAVE_PATH + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and _apply_save(parsed):
			return true
		push_warning("GameState: %s is unreadable, trying the next copy." % path)
	new_game()
	return false


func _apply_save(data: Dictionary) -> bool:
	# Validate type and range for every field; anything missing falls back to the default.
	new_game()
	player_name = str(data.get("player_name", player_name))
	level = clampi(int(data.get("level", 1)), 1, MAX_LEVEL)
	xp = maxi(int(data.get("xp", 0)), 0)
	gold = clampi(int(data.get("gold", STARTING_GOLD)), 0, 999999)
	gems = clampi(int(data.get("gems", STARTING_GEMS)), 0, 999999)
	potions = clampi(int(data.get("potions", STARTING_POTIONS)), 0, MAX_POTIONS)
	training_done = bool(data.get("training_done", false))
	var done: Variant = data.get("completed_quests", {})
	completed_quests = done if done is Dictionary else {}
	var owned: Variant = data.get("owned_items", [])
	if owned is Array:
		for entry: Variant in owned:
			var item_id := StringName(str(entry))
			if _items.has(item_id) and not owned_items.has(item_id):
				owned_items.append(item_id)
	var equipped: Variant = data.get("equipped", {})
	if equipped is Dictionary:
		var weapon := StringName(str(equipped.get("weapon", STARTER_WEAPON)))
		var armor := StringName(str(equipped.get("armor", STARTER_ARMOR)))
		weapon_id = weapon if owned_items.has(weapon) else STARTER_WEAPON
		armor_id = armor if owned_items.has(armor) else STARTER_ARMOR
	var saved_owned: Variant = data.get("owned_skills", [])
	if saved_owned is Array:
		for entry: Variant in saved_owned:
			var owned_id: StringName = _skill_id_from_save(entry)
			if _skills.has(owned_id) and not owned_skills.has(owned_id):
				owned_skills.append(owned_id)
	var saved_skills: Variant = data.get("skills", [])
	if saved_skills is Array:
		for i: int in mini(saved_skills.size(), SKILL_SLOTS):
			var skill_id: StringName = _skill_id_from_save(saved_skills[i])
			if owned_skills.has(skill_id) and not equipped_skills.slice(0, i).has(skill_id):
				equipped_skills[i] = skill_id
	_emit_all()
	return true


# ---------------------------------------------------------------- catalog

func _load_catalogs() -> void:
	for path: String in ITEM_PATHS:
		var item: ItemData = load(path) as ItemData
		if item != null:
			_items[item.id] = item
			_item_order.append(item.id)
		else:
			push_warning("GameState: could not load item %s" % path)
	for path: String in SKILL_PATHS:
		var skill: SkillData = load(path) as SkillData
		if skill != null:
			_skills[skill.id] = skill
			_skill_order.append(skill.id)
		else:
			push_warning("GameState: could not load skill %s" % path)
	for path: String in QUEST_PATHS:
		var quest: QuestData = load(path) as QuestData
		if quest != null:
			_quests.append(quest)
		else:
			push_warning("GameState: could not load quest %s" % path)


func get_item(item_id: StringName) -> ItemData:
	return _items.get(item_id) as ItemData


func items_in(category: ItemData.Category) -> Array[ItemData]:
	var result: Array[ItemData] = []
	for item_id: StringName in _item_order:
		var item: ItemData = _items[item_id]
		if item.category == category:
			result.append(item)
	return result


func all_quests() -> Array[QuestData]:
	return _quests


func get_quest(quest_id: StringName) -> QuestData:
	for quest: QuestData in _quests:
		if quest.id == quest_id:
			return quest
	return null


func times_completed(quest_id: StringName) -> int:
	return int(completed_quests.get(String(quest_id), 0))


func is_quest_unlocked(quest: QuestData) -> bool:
	return quest.unlock_after == &"" or times_completed(quest.unlock_after) > 0


func accept_quest(quest_id: StringName) -> void:
	active_quest = quest_id
	# Remember what the player owned at the start so a restart can forfeit everything earned since.
	_run_snapshot = {"gold": gold, "gems": gems, "xp": xp, "level": level, "potions": potions}
	quest_changed.emit()


# Restart Mission: roll back every reward gained during this attempt (gold, gems, XP, level-ups,
# potions used/found). The snapshot is kept, so restarting repeatedly always returns to the same state.
func restart_active_quest() -> void:
	if _run_snapshot.is_empty():
		return
	gold = _run_snapshot["gold"]
	gems = _run_snapshot["gems"]
	xp = _run_snapshot["xp"]
	level = _run_snapshot["level"]
	potions = _run_snapshot["potions"]
	gold_changed.emit(gold)
	gems_changed.emit(gems)
	xp_changed.emit(xp, level)
	potions_changed.emit(potions)
	quest_changed.emit()


func clear_active_quest() -> void:
	active_quest = &""
	quest_changed.emit()


# Called by a level when its letter is delivered: counts the run and closes the active quest.
func complete_quest(quest_id: StringName) -> void:
	completed_quests[String(quest_id)] = times_completed(quest_id) + 1
	clear_active_quest()


# ---------------------------------------------------------------- economy

func add_gold(amount: int) -> void:
	gold = clampi(gold + amount, 0, 999999)
	gold_changed.emit(gold)


func add_gems(amount: int) -> void:
	gems = clampi(gems + amount, 0, 999999)
	gems_changed.emit(gems)


func can_afford(amount: int) -> bool:
	return gold >= amount


func xp_for_next_level() -> int:
	return XP_FOR_LEVEL[level] if level < MAX_LEVEL else XP_FOR_LEVEL[MAX_LEVEL - 1]


func add_xp(amount: int) -> void:
	xp += amount
	while level < MAX_LEVEL and xp >= XP_FOR_LEVEL[level]:
		level += 1
		leveled_up.emit(level)
	xp_changed.emit(xp, level)


func set_potions(count: int) -> void:
	# Called when the player drinks one, so GameState stays the single source of truth.
	potions = clampi(count, 0, MAX_POTIONS)
	potions_changed.emit(potions)


func owns(item_id: StringName) -> bool:
	return owned_items.has(item_id)


func is_equipped(item_id: StringName) -> bool:
	return item_id == weapon_id or item_id == armor_id


# Returns "" on success, otherwise a short reason the shop can show.
func buy(item: ItemData) -> String:
	if item.category == ItemData.Category.SUPPLY:
		if potions >= MAX_POTIONS:
			return "You can't carry more potions."
	elif owns(item.id):
		return "You already own this."
	if item.gem_price > 0:
		if gems < item.gem_price:
			return "Not enough gems."
		gems -= item.gem_price
		gems_changed.emit(gems)
	else:
		if not can_afford(item.price):
			return "Not enough gold."
		gold -= item.price
		gold_changed.emit(gold)
	if item.category == ItemData.Category.SUPPLY:
		set_potions(potions + 1)
	else:
		owned_items.append(item.id)
		equip(item.id)  # a new weapon or armor is worn straight away
	return ""


func equip(item_id: StringName) -> void:
	var item: ItemData = get_item(item_id)
	if item == null or not owns(item_id):
		return
	if item.category == ItemData.Category.WEAPON:
		weapon_id = item_id
	elif item.category == ItemData.Category.ARMOR:
		armor_id = item_id
	equipment_changed.emit()


# ---------------------------------------------------------------- derived stats (GDD)

func weapon_damage() -> float:
	var weapon: ItemData = get_item(weapon_id)
	var base: float = weapon.damage if weapon != null else 12.0
	return base + (level - 1) * DAMAGE_PER_LEVEL


# Better armor protects the letter too: each point of defense cuts the letter's damage per hit by
# 7%, up to 75% (Celestial Armor, defense 10, gives 70%). Levels multiply LETTER_DAMAGE_PER_HIT by
# letter_damage_multiplier(); the UI shows letter_protection_percent() for a given defense.
const LETTER_PROTECTION_PER_DEFENSE: float = 0.07
const LETTER_PROTECTION_MAX: float = 0.75

static func letter_protection(defense: float) -> float:
	return minf(defense * LETTER_PROTECTION_PER_DEFENSE, LETTER_PROTECTION_MAX)


func letter_damage_multiplier() -> float:
	return 1.0 - letter_protection(armor_defense())


# True while a delivery mission level (Scenes/Levels/level_N_*.tscn) is the running scene.
func in_mission() -> bool:
	var scene: Node = get_tree().current_scene
	return active_quest != &"" and scene != null and scene.scene_file_path.get_file().begins_with("level_")


func armor_defense() -> float:
	var armor: ItemData = get_item(armor_id)
	return armor.defense if armor != null else 0.0


# Which sprite tier Rowan shows, 1-6 = Bronze, Iron, Silver, Mithral, Adamantite, Celestial.
# Tier 1 (Bronze: green tunic + bronze sword) is the default look, also for the starter gear
# (tier 0 items). The sheets are one baked weapon+armor look per tier, so a single upgraded
# item already changes his appearance: the look follows the HIGHER tier of the two pieces.
func look_tier() -> int:
	var weapon: ItemData = get_item(weapon_id)
	var armor: ItemData = get_item(armor_id)
	var weapon_tier: int = weapon.tier if weapon != null else 0
	var armor_tier: int = armor.tier if armor != null else 0
	return maxi(1, maxi(weapon_tier, armor_tier))


# Armor and weapon looks are separate: x = armor tier (the body), y = weapon tier (the sword and
# slash arc), both 1-6 (starter gear counts as tier 1). RowanSkin mixes the two sprites.
func look_pair() -> Vector2i:
	var weapon: ItemData = get_item(weapon_id)
	var armor: ItemData = get_item(armor_id)
	return Vector2i(maxi(1, armor.tier if armor != null else 0), maxi(1, weapon.tier if weapon != null else 0))


# ---------------------------------------------------------------- gear check (quest board)

const TIER_NAMES: Array[String] = ["Starter", "Bronze", "Iron", "Silver", "Mithral", "Adamantite", "Celestial"]


func weapon_tier() -> int:
	var weapon: ItemData = get_item(weapon_id)
	return weapon.tier if weapon != null else 0


func armor_tier() -> int:
	var armor: ItemData = get_item(armor_id)
	return armor.tier if armor != null else 0


# True when the quest is balanced around better gear (or more potions) than Rowan has now.
func is_underequipped(quest: QuestData) -> bool:
	return weapon_tier() < quest.recommended_weapon_tier \
			or armor_tier() < quest.recommended_armor_tier \
			or potions < quest.recommended_potions


# One short line for the Quest Board. Empty when the quest has no recommendation (Level 1).
func gear_advice(quest: QuestData) -> String:
	if quest.recommended_weapon_tier == 0 and quest.recommended_armor_tier == 0 and quest.recommended_potions == 0:
		return ""
	if not is_underequipped(quest):
		return "Gear check: you are ready for this road."
	var needs: Array[String] = []
	if weapon_tier() < quest.recommended_weapon_tier:
		needs.append("%s sword" % TIER_NAMES[quest.recommended_weapon_tier])
	if armor_tier() < quest.recommended_armor_tier:
		needs.append("%s armor" % TIER_NAMES[quest.recommended_armor_tier])
	if potions < quest.recommended_potions:
		needs.append("%d potions" % quest.recommended_potions)
	return "Gear check: under-equipped. Bram's shop: " + ", ".join(needs) + "."


# ---------------------------------------------------------------- skills

# Saves from before the rename still say "whirlwind"; it became the Wind Sword Slash.
func _skill_id_from_save(entry: Variant) -> StringName:
	var skill_id := StringName(str(entry))
	return &"wind_slash" if skill_id == &"whirlwind" else skill_id


func owns_skill(skill_id: StringName) -> bool:
	return owned_skills.has(skill_id)


# Returns "" on success, otherwise a short reason the shop can show.
func buy_skill(skill: SkillData) -> String:
	if skill == null:
		return "Unknown skill."
	if owns_skill(skill.id):
		return "You already know this skill."
	if not can_afford(skill.price):
		return "Not enough gold."
	gold -= skill.price
	gold_changed.emit(gold)
	owned_skills.append(skill.id)
	skills_changed.emit()
	return ""


func get_skill(skill_id: StringName) -> SkillData:
	return _skills.get(skill_id) as SkillData


func all_skills() -> Array[SkillData]:
	var result: Array[SkillData] = []
	for skill_id: StringName in _skill_order:
		result.append(_skills[skill_id])
	return result


func is_skill_unlocked(skill: SkillData) -> bool:
	return skill != null and level >= skill.unlock_level


# slot is 1-based (matches the skill1 / skill2 input actions).
func skill_in_slot(slot: int) -> SkillData:
	var index: int = slot - 1
	return get_skill(equipped_skills[index]) if index >= 0 and index < equipped_skills.size() else null


# Equipping a skill that sits in the other slot swaps the two, so a skill is never doubled.
func equip_skill(slot: int, skill_id: StringName) -> void:
	var index: int = slot - 1
	var skill: SkillData = get_skill(skill_id)
	if index < 0 or index >= SKILL_SLOTS or not owns_skill(skill_id) or not is_skill_unlocked(skill):
		return
	var other: int = equipped_skills.find(skill_id)
	if other != -1 and other != index:
		equipped_skills[other] = equipped_skills[index]
	equipped_skills[index] = skill_id
	skills_changed.emit()


func max_health() -> float:
	return BASE_HEALTH + (level - 1) * HEALTH_PER_LEVEL


# Pushes the saved stats into the live player. Safe to call whenever equipment changes.
func apply_to_player(player: Node) -> void:
	if player == null:
		return
	player.set("attack_damage", weapon_damage())
	player.set("armor_defense", armor_defense())
	player.set("max_health", max_health())
	player.set("potion_count", potions)
	var health: HealthComponent = player.get("health") as HealthComponent
	if health != null:
		health.max_health = max_health()
		health.current_health = health.max_health  # the guild fully heals you (GDD)
		health.health_changed.emit(health.current_health, health.max_health)
	if player.has_signal("potions_changed"):
		player.emit_signal("potions_changed", potions)


func _emit_all() -> void:
	gold_changed.emit(gold)
	gems_changed.emit(gems)
	xp_changed.emit(xp, level)
	potions_changed.emit(potions)
	equipment_changed.emit()
	skills_changed.emit()
	quest_changed.emit()
