extends Node2D
## Training Yard (GDD Section IV, "Training Level"). Walks the player through four steps:
##   MOVE   walk to a floor marker
##   TALK   talk to Instructor Tilda (she hands over the practice letter)
##   ATTACK destroy three straw dummies
##   DELIVER give the practice letter to the practice gate
## All scene wiring is done here; the pieces (dummy, NPC, marker, delivery zone, dialogue box,
## HUD) only emit signals.

signal training_completed

enum Step { MOVE, TALK, ATTACK, DELIVER, DONE }

const ROOM_SIZE: Vector2i = Vector2i(480, 320)
const SPAWN_POSITION: Vector2 = Vector2(56, 252)
const STEP_TEXTS: Array[String] = [
	"Reach the marker",
	"Talk to Tilda",
	"Smash 3 dummies",
	"Deliver letter",
]

# Where the player goes when training ends (the Guild Office hub).
@export_file("*.tscn") var return_scene: String = "res://Scenes/Levels/guild_office.tscn"
@export var return_delay: float = 3.0
## Spawn marker in the destination scene (SpawnPoints/<name>). The guild office has
## "training_door", so the player steps out of the door they originally walked through.
@export var return_spawn: StringName = &"training_door"
@export var dialogue: DialogueSet

@onready var _player: CharacterBody2D = $Objects/Player
@onready var _tilda: Npc = $Objects/TildaBrandt
@onready var _gate: DeliveryZone = $Objects/PracticeGate
@onready var _move_marker: ObjectiveMarker = $Markers/MoveMarker
@onready var _hud: TrainingHud = $TrainingHud
@onready var _dialogue_box: DialogueBox = $DialogueBox  # last child on purpose, see DialogueBox

var _step: Step = Step.MOVE
var _dummies_total: int = 0
var _dummies_left: int = 0
var _next_step_after_dialogue: int = -1


func _ready() -> void:
	AudioManager.stop_music()  # music is only for the main menu and the guild lobby
	AudioManager.play_ambience([&"forest"])  # quiet looping bed for this area
	_setup_player()
	# Dummies are flat children of the y-sorted Objects node (so they sort against Rowan) and
	# tagged with the "training_dummies" group in the scene instead of living under one parent.
	var dummies: Array[Node] = get_tree().get_nodes_in_group(&"training_dummies")
	_dummies_total = dummies.size()  # dummies free themselves when destroyed
	_dummies_left = _dummies_total
	for dummy: Node in dummies:
		(dummy as StrawDummy).destroyed.connect(_on_dummy_destroyed)
	_move_marker.reached.connect(_on_move_marker_reached)
	_tilda.talked.connect(_on_tilda_talked)
	_gate.letter_delivered.connect(_on_letter_delivered)
	_gate.delivery_refused.connect(_on_delivery_refused)
	_dialogue_box.opened.connect(_on_dialogue_opened)
	_dialogue_box.finished.connect(_on_dialogue_finished)

	for i: int in STEP_TEXTS.size():
		_hud.set_step(i, STEP_TEXTS[i], false)
	_begin_step(Step.MOVE)


func _setup_player() -> void:
	_player.global_position = SPAWN_POSITION
	# Layer 2 = Player, mask 1 = World (walls, trees, dummies), same as the Guild Office.
	_player.collision_layer = 2
	_player.collision_mask = 1
	var cam: Camera2D = _player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = ROOM_SIZE.x
		cam.limit_bottom = ROOM_SIZE.y
		cam.reset_smoothing()  # skip the slide from the editor position on frame one


func _begin_step(step: Step) -> void:
	_step = step
	match step:
		Step.MOVE:
			_hud.set_objective("Walk to the glowing ring")
			_move_marker.set_active(true)
		Step.TALK:
			_hud.set_step(0, STEP_TEXTS[0], true)
			_hud.set_objective("Talk to Tilda (press E)")
		Step.ATTACK:
			_hud.set_step(1, STEP_TEXTS[1], true)
			_gate.carrying_letter = true  # Tilda handed it over in her intro lines
			_update_attack_objective()
			if _dummies_left <= 0:  # all were already smashed before the step began
				_begin_step(Step.DELIVER)
		Step.DELIVER:
			_hud.set_step(2, STEP_TEXTS[2], true)
			_hud.set_objective("Deliver the letter to the gate")
			_hud.show_banner("Dummies down!")
		Step.DONE:
			_hud.set_step(3, STEP_TEXTS[3], true)
			_hud.set_objective("Training complete")
			_hud.show_banner("Training complete!", return_delay)
			training_completed.emit()
			GameState.training_done = true  # the lobby stops suggesting the tutorial
			_return_to_guild()


func _update_attack_objective() -> void:
	_hud.set_objective("Smash the dummies (%d/%d)" % [_dummies_total - _dummies_left, _dummies_total])


func _say(key: StringName) -> void:
	if dialogue == null:
		push_warning("Training Yard has no DialogueSet assigned.")
		return
	_dialogue_box.show_dialogue(dialogue.speaker, dialogue.get_lines(key))


func _return_to_guild() -> void:
	await get_tree().create_timer(return_delay).timeout
	if not is_inside_tree():
		return
	if return_scene.is_empty() or not ResourceLoader.exists(return_scene):
		push_warning("Training Yard has no valid return_scene.")
		return
	SpawnRouter.next_spawn = return_spawn
	get_tree().change_scene_to_file(return_scene)


func _on_move_marker_reached() -> void:
	_begin_step(Step.TALK)


func _on_tilda_talked(_npc: Npc) -> void:
	match _step:
		Step.MOVE:
			_say(&"too_early")
		Step.TALK:
			_next_step_after_dialogue = Step.ATTACK
			_say(&"intro")
		Step.ATTACK:
			_say(&"attack_hint")
		Step.DELIVER:
			_say(&"deliver_hint")
		Step.DONE:
			_say(&"done")


func _on_dummy_destroyed(_dummy: StrawDummy) -> void:
	_dummies_left -= 1
	# A dummy smashed before the ATTACK step still counts; the step skips ahead when it begins.
	if _step != Step.ATTACK:
		return
	_update_attack_objective()
	if _dummies_left <= 0:
		_begin_step(Step.DELIVER)


func _on_letter_delivered() -> void:
	_begin_step(Step.DONE)


func _on_delivery_refused() -> void:
	_hud.show_banner("Talk to Tilda to get the letter first.", 2.0)


# The player reads Input directly, so the simplest reliable way to hold Rowan still during a
# conversation is to pause his physics processing.
func _on_dialogue_opened() -> void:
	_player.set_physics_process(false)
	_player.velocity = Vector2.ZERO
	var anim: AnimatedSprite2D = _player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	var facing: Variant = _player.get("facing")
	if anim != null and facing is String and anim.sprite_frames.has_animation("idle_" + facing):
		anim.play("idle_" + facing)


func _on_dialogue_finished() -> void:
	_player.set_physics_process(true)
	if _next_step_after_dialogue >= 0:
		var next: int = _next_step_after_dialogue
		_next_step_after_dialogue = -1
		_begin_step(next as Step)
