extends Node
## Autoload `Sound`. Adapted from the shared studio module (game-core/godot/audio/sound.gd).
## Added: calm and battle stems in lockstep, buses, voices, panning, ducking, focus handling, variants.
## Volumes: Sound.levels = {"Music": 0..1, "Effects": 0..1, "Ambience": 0..1, "Voices": 0..1}

const DIR := "res://assets/audio/"
const ARENAS := ["royal", "crypt", "forest", "volcano", "temple", "citadel"]
const STINGS := ["victory", "defeat", "story"]
const CLASSES := ["", "pawn", "knight", "bishop", "rook", "queen", "king"]
## Main strike sound for each attack style.
const ATTACK := {"pawn": "spear_thrust", "knight": "lance_charge", "bishop": "staff_cast", "rook": "hammer", "queen": "magic_bolt", "king": "sword_hit"}
const CLASS_PITCH := {"pawn": 1.09, "knight": 1.0, "bishop": 0.96, "rook": 0.87}
const PANS := [-0.7, -0.35, 0.0, 0.35, 0.7]
const DUCK_DB := -15.0
const FADE := 1.4
const SILENT := -60.0

var levels := {"Music": 0.8, "Effects": 0.9, "Ambience": 0.8, "Voices": 0.9}
## False without a display. Tests may set it to true to run the real mixer.
var active := true
var decks: Array[AudioStreamPlayer] = []
var beds: Array[AudioStreamPlayer] = []
var pool: Array[AudioStreamPlayer] = []
var throats: Array[AudioStreamPlayer] = []
var sting_player: AudioStreamPlayer
var current := ""
var environment := ""

var _deck := 0
var _bed := 0
var _deck_gain: Array[float] = [0.0, 0.0]
var _bed_gain: Array[float] = [0.0, 0.0]
var _heat := 0.0
var _heat_goal := 0.0
var _duck := 0.0
var _next := 0
var _next_throat := 0
var _paused := false
var _cache := {}
var _requested := {}
var _variants := {}
var _last := {}
var _stamp := {}
var _warned := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	active = DisplayServer.get_name() != "headless"
	_make_buses()
	for i in 2:
		decks.append(_player("Music"))
		beds.append(_player("Ambience"))
	for i in 14:
		pool.append(_player("Effects"))
	for i in 4:
		throats.append(_player("Voices"))
	sting_player = _player("Master")


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _make_buses() -> void:
	for id in ["Music", "Ambience", "Effects", "Voices"]:
		_bus(id, "Master")
	for id in ["Effects", "Voices"]:
		for i in PANS.size():
			if PANS[i] != 0.0 and AudioServer.get_bus_index(id + str(i)) < 0:
				var at := _bus(id + str(i), id)
				var e := AudioEffectPanner.new()
				e.pan = PANS[i]
				AudioServer.add_bus_effect(at, e)
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limit)


func _bus(id: String, send: String) -> int:
	var at := AudioServer.get_bus_index(id)
	if at < 0:
		AudioServer.add_bus()
		at = AudioServer.bus_count - 1
		AudioServer.set_bus_name(at, id)
		AudioServer.set_bus_send(at, send)
	return at


# ---------------------------------------------------------------- loading

func _path(key: String) -> String:
	return DIR + key + ".ogg"


func has(key: String) -> bool:
	return ResourceLoader.exists(_path(key))


func sample(key: String) -> AudioStream:
	if _cache.has(key):
		return _cache[key]
	var out: AudioStream = null
	var path := _path(key)
	if _requested.has(key):
		_requested.erase(key)
		out = ResourceLoader.load_threaded_get(path) as AudioStream
	elif ResourceLoader.exists(path):
		out = ResourceLoader.load(path) as AudioStream
	if out == null:
		_warn(key)
	elif out is AudioStreamOggVorbis:
		out.loop = key.begins_with("music_") or key.begins_with("amb_")
	_cache[key] = out
	return out


func _warn(key: String) -> void:
	if not _warned.has(key):
		_warned[key] = true
		push_warning("Sound: missing audio '%s'" % key)


## Load in the background, for example behind a loading screen. Accepts full keys such as "sfx_hammer_1".
func warm(keys: Array) -> void:
	if not active:
		return
	for key in keys:
		if not _cache.has(key) and not _requested.has(key) and has(key):
			if ResourceLoader.load_threaded_request(_path(key)) == OK:
				_requested[key] = true


## Queue everything one battle needs.
func warm_arena(arena: String) -> void:
	warm(["music_%s_calm" % arena, "music_%s_battle" % arena, "amb_" + arena])
	for key in ATTACK.values() + ["step", "step_heavy", "move", "capture", "stone_shatter", "stone_crack", "rubble"]:
		warm(variants("sfx_" + key))


## All files for a key: "sfx_step" gives ["sfx_step_1", "sfx_step_2", "sfx_step_3"].
func variants(base: String) -> Array:
	if not _variants.has(base):
		var out := []
		if has(base):
			out.append(base)
		var i := 1
		while has("%s_%d" % [base, i]):
			out.append("%s_%d" % [base, i])
			i += 1
		_variants[base] = out
	return _variants[base]


## Random take that differs from the previous one.
func pick(base: String) -> String:
	var all := variants(base)
	if all.is_empty():
		_warn(base)
		return ""
	var i := randi() % all.size()
	if all.size() > 1 and i == _last.get(base, -1):
		i = (i + 1 + randi() % (all.size() - 1)) % all.size()
	_last[base] = i
	return all[i]


# ---------------------------------------------------------------- music and ambience

## Arena id (two stems), "menu", "map", or "" to fade out.
func music(track: String) -> void:
	if track == current:
		return
	current = track
	if not active:
		return
	_deck = 1 - _deck
	var p := decks[_deck]
	p.stop()
	p.stream = _score(track) if track != "" else null
	_deck_gain[_deck] = 0.0
	p.volume_db = SILENT
	if p.stream != null:
		p.play()
		p.stream_paused = _paused


func _score(track: String) -> AudioStream:
	# Music is large, so keep only what the two decks need.
	for key in _cache.keys():
		if key.begins_with("music_") and not key.begins_with("music_" + track) and not _on_deck(key):
			_cache.erase(key)
	if not has("music_%s_calm" % track):
		return sample("music_" + track)
	var pair := AudioStreamSynchronized.new()
	pair.stream_count = 2
	pair.set_sync_stream(0, sample("music_%s_calm" % track))
	pair.set_sync_stream(1, sample("music_%s_battle" % track))
	_balance(pair)
	return pair


func _on_deck(key: String) -> bool:
	for p in decks:
		if p.stream != null and p.playing:
			if p.stream == _cache[key]:
				return true
			if p.stream is AudioStreamSynchronized:
				for i in p.stream.stream_count:
					if p.stream.get_sync_stream(i) == _cache[key]:
						return true
	return false


## 0 = calm stem, 1 = battle stem. Moves smoothly unless `now` is true.
func intensity(amount: float, now := false) -> void:
	_heat_goal = clampf(amount, 0.0, 1.0)
	if now:
		_heat = _heat_goal
		for p in decks:
			if p.stream is AudioStreamSynchronized:
				_balance(p.stream)


func _balance(pair: AudioStreamSynchronized) -> void:
	# Equal power: the stems are separate performances of the same bars.
	pair.set_sync_stream_volume(0, maxf(SILENT, linear_to_db(cos(_heat * PI / 2.0))))
	pair.set_sync_stream_volume(1, maxf(SILENT, linear_to_db(sin(_heat * PI / 2.0))))


## Arena id, "menu", or "" to fade out.
func ambience(id: String) -> void:
	if id == environment:
		return
	environment = id
	if not active:
		return
	_bed = 1 - _bed
	var p := beds[_bed]
	p.stop()
	p.stream = sample("amb_" + id) if id != "" else null
	_bed_gain[_bed] = 0.0
	p.volume_db = SILENT
	if p.stream != null:
		p.play()
		p.stream_paused = _paused


# ---------------------------------------------------------------- one shots

func cue(key: String, loud := 1.0, pitch := 1.0) -> void:
	_shot(key, loud, pitch, 0.0)


## Same as cue, placed left or right as the active camera sees the position.
func cue_at(key: String, position: Vector3, loud := 1.0, pitch := 1.0) -> void:
	_shot(key, loud * _distance_gain(position), pitch, pan_of(position))


func _shot(key: String, loud: float, pitch: float, pan: float) -> void:
	if not active or _paused or key == "" or loud <= 0.0:
		return
	if key in STINGS:
		sting(key)
		return
	if levels.get("Effects", 1.0) <= 0.0 or _too_soon(key):
		return
	var file := pick("sfx_" + key)
	if file == "":
		return
	var p := _free(pool, _next)
	_next = (pool.find(p) + 1) % pool.size()
	var spread := 0.08 if key.begins_with("step") or key == "gallop" else 0.03
	if key.begins_with("ui_") or key in ["star", "level_up", "check", "heal"]:
		spread = 0.0
	_fire(p, file, "Effects", loud, pitch * randf_range(1.0 - spread, 1.0 + spread), pan)


## army "legion"/"undead"; kind_class a class id or kind number; what "grunt"/"cry"/"death".
func voice(army: String, kind_class: Variant, what: String, position: Variant = null, loud := 1.0) -> void:
	if not active or _paused or levels.get("Voices", 1.0) <= 0.0:
		return
	var id: String = CLASSES[clampi(int(kind_class), 0, 6)] if kind_class is int or kind_class is float else str(kind_class)
	var base := "voice_%s_%s" % [army, what]
	if id in ["king", "queen"]:
		base = "voice_%s_%s_%s" % [army, id, what]
	if _too_soon(base):
		return
	var file := pick(base)
	if file == "":
		return
	var p := _free(throats, _next_throat)
	_next_throat = (throats.find(p) + 1) % throats.size()
	var pan := 0.0
	if position is Vector3:
		pan = pan_of(position)
		loud *= _distance_gain(position)
	_fire(p, file, "Voices", loud, CLASS_PITCH.get(id, 1.0) * randf_range(0.97, 1.03), pan)


## "victory", "defeat" or "story". Music and ambience step back while it plays.
func sting(id: String) -> void:
	if not active or _paused:
		return
	sting_player.stream = sample("sting_" + id)
	if sting_player.stream != null:
		sting_player.volume_db = _db(levels.get("Music", 1.0))
		sting_player.play()


func _fire(p: AudioStreamPlayer, file: String, bus: String, loud: float, pitch: float, pan: float) -> void:
	p.stop()
	p.stream = sample(file)
	if p.stream == null:
		return
	var slot := clampi(int(round((pan + 0.7) / 0.35)), 0, PANS.size() - 1)
	p.bus = bus if PANS[slot] == 0.0 else bus + str(slot)
	p.volume_db = _db(loud)
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.play()


func _free(group: Array[AudioStreamPlayer], from: int) -> AudioStreamPlayer:
	for i in group.size():
		var p := group[(from + i) % group.size()]
		if not p.playing:
			return p
	return group[from]


## Drops exact doubles in the same few frames, which would only add up to a louder click.
func _too_soon(key: String) -> bool:
	var now := Time.get_ticks_msec()
	var early: bool = now - int(_stamp.get(key, -1000)) < 35
	if not early:
		_stamp[key] = now
	return early


func pan_of(position: Vector3) -> float:
	var x := position.x / 4.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var seen := cam.global_transform.affine_inverse() * position
		x = seen.x / maxf(1.0, absf(seen.z)) * 1.6
	return clampf(x, -1.0, 1.0) * 0.7


func _distance_gain(position: Vector3) -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return 1.0
	return clampf(12.0 / maxf(1.0, cam.global_position.distance_to(position)), 0.45, 1.0)


# ---------------------------------------------------------------- mixing

func set_levels(values: Dictionary) -> void:
	for key in values:
		if levels.has(key):
			levels[key] = clampf(float(values[key]), 0.0, 1.0)


func _db(linear: float) -> float:
	return maxf(SILENT, linear_to_db(maxf(linear, 0.0001)))


func _process(dt: float) -> void:
	if not active or _paused:
		return
	_duck = move_toward(_duck, 1.0 if sting_player.playing else 0.0, dt * (6.0 if sting_player.playing else 0.7))
	for id in levels:
		var at := AudioServer.get_bus_index(id)
		if at >= 0:
			var duck: float = _duck * DUCK_DB if id in ["Music", "Ambience"] else 0.0
			AudioServer.set_bus_volume_db(at, _db(levels[id]) + duck)
			AudioServer.set_bus_mute(at, levels[id] <= 0.0)
	_fade(decks, _deck_gain, _deck, dt)
	_fade(beds, _bed_gain, _bed, dt)
	if _heat != _heat_goal:
		_heat = move_toward(_heat, _heat_goal, dt / 2.0)
		for p in decks:
			if p.stream is AudioStreamSynchronized:
				_balance(p.stream)


func _fade(pair: Array[AudioStreamPlayer], gains: Array[float], front: int, dt: float) -> void:
	for i in 2:
		gains[i] = move_toward(gains[i], 1.0 if i == front else 0.0, dt / FADE)
		pair[i].volume_db = _db(sin(gains[i] * PI / 2.0))
		if i != front and gains[i] <= 0.0 and pair[i].stream != null:
			pair[i].stop()
			pair[i].stream = null


func _all() -> Array[AudioStreamPlayer]:
	var out: Array[AudioStreamPlayer] = []
	out.append_array(decks)
	out.append_array(beds)
	out.append_array(pool)
	out.append_array(throats)
	out.append(sting_player)
	return out


func pause() -> void:
	if _paused or sting_player == null:
		return
	_paused = true
	for p in _all():
		p.stream_paused = true


func resume() -> void:
	if not _paused:
		return
	_paused = false
	for p in _all():
		p.stream_paused = false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			pause()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			resume()


func shutdown() -> void:
	if sting_player == null:
		return
	for p in _all():
		p.stop()
		p.stream = null
	for key in _requested:
		ResourceLoader.load_threaded_get(_path(key))
	_requested.clear()
	_cache.clear()
	current = ""
	environment = ""


func _exit_tree() -> void:
	shutdown()
