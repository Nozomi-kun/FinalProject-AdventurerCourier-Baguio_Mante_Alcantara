extends Node
## Autoload "AudioManager". Two jobs, both usable from any script without a node reference:
##   1. Music: one looping theme at a time with a crossfade. Only the main menu and the guild
##      lobby have music; every other scene calls stop_music() so the road stays quiet.
##   2. SFX: AudioManager.play_sfx(&"sword_swing"). A small player pool on the "SFX" bus, random
##      variants, slight pitch jitter and a per-sound spam guard.
##   3. Ambience: play_ambience([&"wind", &"cave"]) loops quiet background beds for a level (no
##      music). They share the "SFX" bus, so the sound toggle/slider also controls them.
## It lives outside any scene so audio keeps going across scene changes, and it runs while the
## tree is paused so menu sounds work inside the pause menu and shops.

const SILENT_DB: float = -60.0
const DEFAULT_FADE: float = 1.2

# ---- music --------------------------------------------------------------------------------
# Swap a theme by changing one path here; nothing else needs to know the file names.
const TRACKS: Dictionary[StringName, String] = {
	&"menu": "res://Assets/Audio/Music/theme_menu.ogg",
	&"guild": "res://Assets/Audio/Music/theme_guild.ogg",
}

# ---- sound effects ------------------------------------------------------------------------
const SFX_DIR: String = "res://Assets/Audio/SFX/"
const SFX_VOICES: int = 14

# id -> variants (files are <id>_1.ogg ... <id>_N.ogg), db = base volume, pitch = random +/-
# spread, gap = minimum seconds between two plays of the same id (stops machine-gun stacking).
# This table is the one place to rebalance the mix. Missing keys fall back to the defaults.
const SFX: Dictionary[StringName, Dictionary] = {
	# player
	&"sword_swing":    {"variants": 3, "db": -4.0, "pitch": 0.08},
	&"dodge":          {"variants": 2, "db": -5.0, "pitch": 0.05},
	&"player_hurt":    {"variants": 4, "db": -3.0, "pitch": 0.05, "gap": 0.1},
	&"potion_drink":   {"variants": 3, "db": -4.0},
	&"skill_slash":    {"variants": 2, "db": -4.0, "pitch": 0.05},
	&"skill_bash":     {"variants": 2, "db": -3.0},
	&"fireball_cast":  {"variants": 2, "db": -5.0},
	&"lightning_cast":{"variants": 4, "db": -5.0, "pitch": 0.06, "gap": 0.07},
	&"fireball_hit":   {"variants": 4, "db": -4.0, "gap": 0.08},
	# combat feedback
	&"hit_flesh":      {"variants": 4, "db": -5.0, "pitch": 0.08, "gap": 0.05},
	&"hit_armor":      {"variants": 4, "db": -5.0, "pitch": 0.08, "gap": 0.05},
	&"dummy_hit":      {"variants": 4, "db": -4.0, "pitch": 0.06, "gap": 0.05},
	# enemies
	&"goblin_aggro":   {"variants": 4, "db": -7.0, "pitch": 0.1, "gap": 0.6},
	&"goblin_attack":  {"variants": 4, "db": -7.0, "pitch": 0.1, "gap": 0.15},
	&"goblin_death":   {"variants": 2, "db": -5.0, "pitch": 0.1, "gap": 0.1},
	&"wolf_growl":     {"variants": 3, "db": -6.0, "pitch": 0.08, "gap": 0.3},
	&"wolf_death":     {"variants": 1, "db": -5.0, "pitch": 0.1, "gap": 0.1},
	&"skeleton_aggro": {"variants": 4, "db": -7.0, "pitch": 0.08, "gap": 0.6},
	&"skeleton_attack":{"variants": 4, "db": -6.0, "pitch": 0.06, "gap": 0.15},
	&"skeleton_death": {"variants": 1, "db": -5.0, "pitch": 0.1, "gap": 0.1},
	# world
	&"barricade_up":   {"variants": 3, "db": -4.0, "gap": 0.3},
	&"barricade_down": {"variants": 2, "db": -4.0, "gap": 0.3},
	&"chest_open":     {"variants": 2, "db": -4.0},
	&"gate_open":      {"variants": 3, "db": -3.0},
	&"door_open":      {"variants": 3, "db": -4.0},
	&"lever":          {"variants": 3, "db": -4.0},
	&"secret_reveal":  {"variants": 2, "db": -3.0},
	&"item_pickup":    {"variants": 4, "db": -5.0},
	&"coin":           {"variants": 4, "db": -6.0, "pitch": 0.05, "gap": 0.05},
	# progression and UI
	&"level_up":       {"variants": 1, "db": -2.0},
	&"quest_accept":   {"variants": 1, "db": -3.0},
	&"quest_complete": {"variants": 1, "db": -2.0},
	&"mission_fail":   {"variants": 1, "db": -3.0},
	&"equip":          {"variants": 2, "db": -4.0},
	&"ui_click":       {"variants": 3, "db": -6.0, "pitch": 0.03, "gap": 0.04},
	&"ui_open":        {"variants": 2, "db": -6.0},
	# footsteps: play_footstep(surface) picks step_<surface>
	&"step_wood":      {"variants": 8, "db": -16.0, "pitch": 0.1, "gap": 0.1},
	&"step_grass":     {"variants": 8, "db": -15.0, "pitch": 0.1, "gap": 0.1},
	&"step_dirt":      {"variants": 8, "db": -15.0, "pitch": 0.1, "gap": 0.1},
	&"step_stone":     {"variants": 8, "db": -16.0, "pitch": 0.1, "gap": 0.1},
}
# ---- ambience -----------------------------------------------------------------------------
# Looping beds built by tools/build_ambience.py. Value = base volume in dB; kept low so footsteps,
# combat and dialogue stay on top.
const AMBIENCE_DIR: String = "res://Assets/Audio/Ambience/"
const AMBIENCE: Dictionary[StringName, float] = {
	&"forest": -17.0,
	&"town": -17.0,
	&"wind": -16.0,
	&"wind_deep": -15.0,
	&"cave": -19.0,
	&"fire": -19.0,
	&"river": -20.0,
	&"night": -19.0,
}
const AMBIENCE_VOICES: int = 3
const AMBIENCE_FADE: float = 2.0
const DEFAULT_PITCH_SPREAD: float = 0.0
const DEFAULT_GAP: float = 0.02
const FALLBACK_SURFACE: StringName = &"dirt"

var current_track: StringName = &""

var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
var _tween: Tween

var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _streams: Dictionary = {}      # id -> Array[AudioStream], loaded once in _ready
var _last_played: Dictionary = {}  # id -> msec of the last play, for the spam guard

var _ambience_players: Array[AudioStreamPlayer] = []
var _ambience_tween: Tween


func _ready() -> void:
	# Keep fading and playing while the pause menu has the tree paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Creates the Music/SFX buses (if missing) and applies the saved volume sliders.
	GameSettings.ensure_loaded()
	# Two players so the old theme can fade out while the new one fades in.
	for i: int in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Music"
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)
	for i: int in SFX_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)
	for i: int in AMBIENCE_VOICES:
		var bed := AudioStreamPlayer.new()
		bed.bus = &"SFX"
		bed.volume_db = SILENT_DB
		add_child(bed)
		_ambience_players.append(bed)
	_load_sfx()
	# Every button in the game clicks without each scene wiring it by hand.
	get_tree().node_added.connect(_on_node_added)
	# Level-ups come from GameState from several places (training, missions), so one listener
	# here covers all of them. GameState is listed before this autoload in Project Settings.
	GameState.leveled_up.connect(func(_level: int) -> void: play_sfx(&"level_up"))


# ==== music ====================================================================================

func play_track(track: StringName, fade: float = DEFAULT_FADE) -> void:
	stop_ambience(fade)  # menu and guild have music only; the level's bed must not follow Rowan home
	# Pause-menu mute is temporary for gameplay. Hubs restore their music when entered,
	# while the saved music slider can still disable music completely.
	if track == &"menu" or track == &"guild":
		var music_bus: int = AudioServer.get_bus_index("Music")
		if music_bus >= 0 and int(GameSettings.get_value("music")) > 0:
			AudioServer.set_bus_mute(music_bus, false)
	# Re-requesting the running theme is a no-op, so scenes can call this freely in _ready().
	if track == current_track and _players[_active].playing:
		return
	var path: String = TRACKS.get(track, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("AudioManager: unknown or missing track '%s'" % track)
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		# Set in code so it works without hand-editing the .ogg import settings.
		(stream as AudioStreamOggVorbis).loop = true

	var old_player: AudioStreamPlayer = _players[_active]
	_active = 1 - _active
	var new_player: AudioStreamPlayer = _players[_active]
	new_player.stream = stream
	new_player.volume_db = SILENT_DB
	new_player.play()
	current_track = track

	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(new_player, "volume_db", 0.0, fade)
	if old_player.playing:
		_tween.tween_property(old_player, "volume_db", SILENT_DB, fade)
	_tween.chain().tween_callback(old_player.stop)


func stop_music(fade: float = DEFAULT_FADE) -> void:
	current_track = &""
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	for player: AudioStreamPlayer in _players:
		if player.playing:
			_tween.tween_property(player, "volume_db", SILENT_DB, fade)
	_tween.chain().tween_callback(func() -> void:
		for player: AudioStreamPlayer in _players:
			player.stop())


# ==== ambience =================================================================================

## Fades in up to AMBIENCE_VOICES looping beds (ids from AMBIENCE) and fades out whatever was
## playing. Call it from a level's _ready() right after stop_music().
func play_ambience(layers: Array[StringName], fade: float = AMBIENCE_FADE) -> void:
	if _ambience_tween != null:
		_ambience_tween.kill()
	_ambience_tween = create_tween().set_parallel(true)
	var index: int = 0
	for layer: StringName in layers:
		var path: String = "%s%s.ogg" % [AMBIENCE_DIR, layer]
		if index >= _ambience_players.size() or not AMBIENCE.has(layer) or not ResourceLoader.exists(path):
			push_warning("AudioManager: unknown or missing ambience '%s'" % layer)
			continue
		var bed: AudioStreamPlayer = _ambience_players[index]
		index += 1
		var stream: AudioStream = load(path) as AudioStream
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true  # set in code, no import tweaking needed
		if bed.stream != stream or not bed.playing:
			bed.stream = stream
			bed.volume_db = SILENT_DB
			bed.play()
		_ambience_tween.tween_property(bed, "volume_db", AMBIENCE[layer], fade)
	# Beds not claimed by this call fade out.
	for i: int in range(index, _ambience_players.size()):
		var unused: AudioStreamPlayer = _ambience_players[i]
		if unused.playing:
			_ambience_tween.tween_property(unused, "volume_db", SILENT_DB, fade)
	_ambience_tween.chain().tween_callback(_stop_silent_beds)


func stop_ambience(fade: float = AMBIENCE_FADE) -> void:
	if _ambience_tween != null:
		_ambience_tween.kill()
	_ambience_tween = create_tween().set_parallel(true)
	for bed: AudioStreamPlayer in _ambience_players:
		if bed.playing:
			_ambience_tween.tween_property(bed, "volume_db", SILENT_DB, fade)
	_ambience_tween.chain().tween_callback(_stop_silent_beds)


func _stop_silent_beds() -> void:
	for bed: AudioStreamPlayer in _ambience_players:
		if bed.volume_db <= SILENT_DB + 0.5:
			bed.stop()


# ==== sound effects ============================================================================

## Plays one random variant of `id`. `db_offset` and `pitch` adjust this single play
## (e.g. play_sfx(&"player_hurt", -2.0, 0.75) for a deeper death grunt).
func play_sfx(id: StringName, db_offset: float = 0.0, pitch: float = 1.0) -> void:
	var variants: Array = _streams.get(id, [])
	if variants.is_empty():
		return  # unknown id or file not imported yet: stay silent instead of spamming errors
	var config: Dictionary = SFX[id]
	var now: int = Time.get_ticks_msec()
	var gap: float = float(config.get("gap", DEFAULT_GAP))
	if now - int(_last_played.get(id, -100000)) < int(gap * 1000.0):
		return
	_last_played[id] = now

	var voice: AudioStreamPlayer = _free_voice()
	voice.stream = variants[randi() % variants.size()]
	voice.volume_db = float(config.get("db", 0.0)) + db_offset
	var spread: float = float(config.get("pitch", DEFAULT_PITCH_SPREAD))
	voice.pitch_scale = maxf(pitch * (1.0 + randf_range(-spread, spread)), 0.1)
	voice.play()


## Footstep for a ground type: &"wood", &"grass", &"dirt" or &"stone".
func play_footstep(surface: StringName) -> void:
	var id: StringName = StringName("step_" + String(surface))
	play_sfx(id if _streams.has(id) else StringName("step_" + String(FALLBACK_SURFACE)))


func _load_sfx() -> void:
	for id: StringName in SFX:
		var variants: Array[AudioStream] = []
		for i: int in range(1, int(SFX[id]["variants"]) + 1):
			var path: String = "%s%s_%d.ogg" % [SFX_DIR, id, i]
			if ResourceLoader.exists(path):
				variants.append(load(path) as AudioStream)
			else:
				push_warning("AudioManager: missing sound file %s" % path)
		if not variants.is_empty():
			_streams[id] = variants


# Prefers an idle voice; if all are busy it steals the oldest one so important sounds
# (hurt, level up) are never dropped during a busy fight.
func _free_voice() -> AudioStreamPlayer:
	for voice: AudioStreamPlayer in _voices:
		if not voice.playing:
			return voice
	_next_voice = (_next_voice + 1) % _voices.size()
	return _voices[_next_voice]


func _on_node_added(node: Node) -> void:
	var button: BaseButton = node as BaseButton
	if button == null or button.has_meta(&"silent"):
		return
	# Tab-style toggle buttons are included on purpose: switching tabs should click too.
	if not button.pressed.is_connected(_on_button_pressed):
		button.pressed.connect(_on_button_pressed)


func _on_button_pressed() -> void:
	play_sfx(&"ui_click")
