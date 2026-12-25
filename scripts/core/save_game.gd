extends Node
## Autoload `Save`: three campaign slots, settings and battles in progress.
## Every file is written to a temporary file, checked, then renamed, and the previous version is
## kept as a backup. Loading takes the newest copy whose checksum is right, so a crash or a damaged
## file never loses more than the last write and never stops the game.

signal setting_changed(key, value)

const SCHEMA = 2
const SLOTS = 3
const MAX_BYTES = 8 * 1024 * 1024

## Default, then the allowed values: a list, or [min, max] for numbers.
const SETTINGS = {
	"language": ["auto", ["auto", "en", "es"]],
	"volume_master": [1.0, [0.0, 1.0]],
	"volume_music": [0.7, [0.0, 1.0]],
	"volume_effects": [0.9, [0.0, 1.0]],
	"volume_voice": [0.9, [0.0, 1.0]],
	"volume_ambient": [0.6, [0.0, 1.0]],
	"quality": ["auto", ["auto", "low", "medium", "high"]],
	"move_hints": [true, []],
	"board_rotation": [false, []],
	"drag": [true, []],
	"cinematic_camera": [true, []],
	"animation_speed": [1.0, [0.5, 4.0]],
	"reduced_motion": [false, []],
	"haptics": [true, []],
	"colorblind_markers": [false, []],
	"text_size": [1.0, [0.8, 1.6]],
	"active_slot": [-1, [-1, SLOTS - 1]],
}

## Folder of the save files; tests point it somewhere else and call reload().
var folder = "user://save"
var settings: Dictionary = {}
## What had to be repaired since the start: [{"file","from"}] with from = backup, temp or default.
var recovered: Array = []
var last_error = OK
var revisions: Dictionary = {}

func _init() -> void:
	settings = default_settings()

func _ready() -> void:
	reload()

func reload() -> void:
	recovered.clear()
	revisions.clear()
	settings = clean_settings(_read("settings"))
	_apply_language()

# Settings

static func default_settings() -> Dictionary:
	var out = {}
	for key in SETTINGS:
		out[key] = SETTINGS[key][0]
	return out

## Keeps every valid value and replaces the rest with the default.
static func clean_settings(raw) -> Dictionary:
	var out = default_settings()
	if raw is Dictionary:
		for key in SETTINGS:
			if raw.has(key):
				out[key] = _clean_setting(key, raw[key])
	return out

static func _clean_setting(key: String, value):
	var fallback = SETTINGS[key][0]
	var allowed = SETTINGS[key][1]
	match typeof(fallback):
		TYPE_BOOL:
			return value if value is bool else fallback
		TYPE_STRING:
			return value if value is String and value in allowed else fallback
	if not (value is int or value is float) or is_nan(value):
		return fallback
	var number = clampf(value, allowed[0], allowed[1])
	return int(number) if fallback is int else number

func get_setting(key: String):
	return settings.get(key)

func set_setting(key: String, value) -> bool:
	if not SETTINGS.has(key):
		return false
	settings[key] = _clean_setting(key, value)
	if key == "language":
		_apply_language()
	setting_changed.emit(key, settings[key])
	return _write("settings", settings)

func reset_settings() -> bool:
	var slot = settings.active_slot
	settings = default_settings()
	settings.active_slot = slot
	_apply_language()
	for key in settings:
		setting_changed.emit(key, settings[key])
	return _write("settings", settings)

func _apply_language() -> void:
	var language = settings.language
	if language == "auto":
		language = "es" if OS.get_locale_language() == "es" else "en"
	TranslationServer.set_locale(language)

# Slots

func has_slot(index: int) -> bool:
	return _valid(index) and not load_slot(index).is_empty()

## A clean slot for Progress, or {} when the slot is empty.
func load_slot(index: int) -> Dictionary:
	if not _valid(index):
		return {}
	var raw = _read("slot_%d" % index)
	return Progress.sanitize(raw) if raw is Dictionary and not raw.is_empty() else {}

func save_slot(index: int, slot: Dictionary) -> bool:
	if not _valid(index) or slot.is_empty():
		return false
	slot.updated = int(Time.get_unix_time_from_system())
	return _write("slot_%d" % index, slot)

func create_slot(index: int, title: String, hardcore: bool = false) -> Dictionary:
	if not _valid(index):
		return {}
	clear_match("slot_%d" % index)
	var slot = Progress.new_slot(title, hardcore)
	slot.created = int(Time.get_unix_time_from_system())
	return slot if save_slot(index, slot) else {}

func delete_slot(index: int) -> void:
	if not _valid(index):
		return
	_erase("slot_%d" % index)
	clear_match("slot_%d" % index)
	if settings.active_slot == index:
		set_setting("active_slot", -1)

## One entry per slot for the slot list, {} for an empty one.
func summaries() -> Array:
	var out = []
	for i in range(SLOTS):
		var slot = load_slot(i)
		out.append(Progress.summary(slot) if slot else {})
		if slot:
			out[i].resume = not load_match("slot_%d" % i).is_empty()
	return out

func _valid(index: int) -> bool:
	return index >= 0 and index < SLOTS

# Battles in progress. `key` is "quick" or "slot_0" … "slot_2".
# data: {"mode","level","fantasy" (bool),"snapshot","tracker", …anything else that is JSON safe}

func save_match(key: String, data: Dictionary) -> bool:
	return _match_key(key) and _write("match_" + key, data)

## {} when there is nothing to resume or it cannot be understood.
func load_match(key: String) -> Dictionary:
	if not _match_key(key):
		return {}
	var data = _read("match_" + key)
	if data is Dictionary and data.get("snapshot") is Dictionary and not data.snapshot.is_empty():
		return data
	return {}

func clear_match(key: String) -> void:
	if _match_key(key):
		_erase("match_" + key)

func _match_key(key: String) -> bool:
	return key == "quick" or key in ["slot_0", "slot_1", "slot_2"]

# Files

func _path(file: String, extension: String = "json") -> String:
	return "%s/%s.%s" % [folder, file, extension]

func _write(file: String, data: Dictionary) -> bool:
	var error = folder_result(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder)))
	if error != OK:
		return _failed(file, error)
	var revision = maxi(revisions.get(file, 0), _newest(file).get("revision", 0)) + 1
	var body = JSON.stringify(data, "", false, true)
	var text = JSON.stringify({"schema": SCHEMA, "revision": revision, "sum": body.sha256_text(), "body": body})
	var temp = _path(file, "tmp")
	var out = FileAccess.open(temp, FileAccess.WRITE)
	if out == null:
		return _failed(file, FileAccess.get_open_error())
	out.store_string(text)
	out.flush()
	error = out.get_error()
	out.close()
	if error != OK or _load_copy(temp).get("revision", -1) != revision:
		return _failed(file, error if error != OK else ERR_FILE_CORRUPT)
	var main = _path(file)
	if FileAccess.file_exists(main):
		# Only a good file may replace the backup.
		if _load_copy(main):
			error = DirAccess.rename_absolute(main, _path(file, "bak"))
		else:
			error = DirAccess.rename_absolute(main, _path(file, "broken"))
		if error != OK:
			return _failed(file, error)
	error = DirAccess.rename_absolute(temp, main)
	if error != OK:
		return _failed(file, error)
	revisions[file] = revision
	last_error = OK
	return true

## Android answers "already exists" for a folder that is there; desktops answer OK.
static func folder_result(error: int) -> int:
	return OK if error == ERR_ALREADY_EXISTS else error

func _failed(file: String, error: int) -> bool:
	last_error = error
	push_warning("Save: could not write %s (%s)" % [file, error_string(error)])
	return false

func _newest(file: String) -> Dictionary:
	var best = {}
	for extension in ["json", "tmp", "bak"]:
		var copy = _load_copy(_path(file, extension))
		if copy and copy.revision > best.get("revision", -1):
			best = copy
			best.from = {"json": "main", "tmp": "temp", "bak": "backup"}[extension]
	return best

## The data of the newest good copy after migration, or {}.
func _read(file: String) -> Dictionary:
	var best = _newest(file)
	if best.is_empty():
		if FileAccess.file_exists(_path(file)) or FileAccess.file_exists(_path(file, "bak")):
			recovered.append({"file": file, "from": "default"})
		return {}
	revisions[file] = best.revision
	if best.from != "main":
		recovered.append({"file": file, "from": best.from})
	return migrate(file, best.data, best.schema)

## {"schema","revision","data"} or {} if the file is missing, cut short or altered.
func _load_copy(path: String) -> Dictionary:
	var input = FileAccess.open(path, FileAccess.READ)
	if input == null or input.get_length() > MAX_BYTES:
		return {}
	var bytes = input.get_buffer(input.get_length())
	input.close()
	# Damaged text would otherwise print engine errors while it is decoded.
	if bytes.is_empty() or bytes[0] != 123 or bytes[-1] != 125 or bytes.has(0):
		return {}
	var parser = JSON.new()
	if parser.parse(bytes.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {}
	var file = parser.data
	if not (file.get("body") is String and file.get("sum") is String and file.get("schema") is float and file.get("revision") is float):
		return {}
	if file.body.sha256_text() != file.sum or parser.parse(file.body) != OK or not parser.data is Dictionary:
		return {}
	return {"schema": int(file.schema), "revision": int(file.revision), "data": whole_numbers(parser.data)}

## JSON has only floats; turn whole ones back into integers so rules code can index with them.
static func whole_numbers(value):
	match typeof(value):
		TYPE_FLOAT:
			return int(value) if value == floorf(value) and absf(value) < 9.0e15 else value
		TYPE_ARRAY:
			return value.map(whole_numbers)
		TYPE_DICTIONARY:
			var out = {}
			for key in value:
				out[key] = whole_numbers(value[key])
			return out
	return value

func _erase(file: String) -> void:
	for extension in ["json", "tmp", "bak", "broken"]:
		var path = _path(file, extension)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	revisions.erase(file)

# Migration: one step per schema version. Add a step here whenever SCHEMA goes up.

static func migrate(file: String, data: Dictionary, schema: int) -> Dictionary:
	while schema < SCHEMA:
		match schema:
			1:
				data = _from_1(file, data)
		schema += 1
	return data

## Schema 1 had one "volume" setting, and a level was just its number of stars.
static func _from_1(file: String, data: Dictionary) -> Dictionary:
	var out = data.duplicate(true)
	if file == "settings" and out.has("volume"):
		out.volume_master = out.volume
		out.erase("volume")
	elif file.begins_with("slot_") and out.get("levels") is Dictionary:
		for id in out.levels:
			if out.levels[id] is int:
				var stars = out.levels[id]
				out.levels[id] = {"won": true, "stars": [stars > 0, stars > 1, stars > 2], "hidden": false, "wins": 1, "tries": 1, "best_turns": 0}
	return out
