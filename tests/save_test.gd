extends SceneTree
## Save files: round trip, resume, crashes, damage and migration. Uses its own folder.

const SaveGame = preload("res://scripts/core/save_game.gd")
const FOLDER = "user://save_test"

var failures = 0
var opened: Array = []

func check(ok: bool, label: String) -> bool:
	if not ok:
		failures += 1
		printerr("FAILED: " + label)
	return ok

func same(actual, expected, label: String) -> bool:
	return check(typeof(actual) == typeof(expected) and actual == expected, "%s: expected %s, got %s" % [label, expected, actual])

## A new instance reads everything from disk, like a restarted game.
func fresh() -> Node:
	var save = SaveGame.new()
	opened.append(save)
	save.folder = FOLDER
	save.reload()
	return save

func wipe() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + "/" + file)

func put(file: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var out = FileAccess.open(FOLDER + "/" + file, FileAccess.WRITE)
	out.store_string(text)
	out.close()

func envelope(data: Dictionary, schema: int, revision: int = 1) -> String:
	var body = JSON.stringify(data)
	return JSON.stringify({"schema": schema, "revision": revision, "sum": body.sha256_text(), "body": body})

func _initialize():
	wipe()
	test_settings()
	test_slots()
	test_resume()
	test_crash_and_damage()
	test_random_damage()
	test_migration()
	test_hostile_values()
	wipe()
	for save in opened:
		save.free()
	print("Save test failures: ", failures)
	quit(1 if failures else 0)

func test_settings() -> void:
	# On Android, making a folder that exists reports an error; every save after the first used to fail there.
	check(SaveGame.folder_result(ERR_ALREADY_EXISTS) == OK, "an existing save folder is fine")
	check(SaveGame.folder_result(ERR_CANT_CREATE) != OK, "a folder that cannot be made is an error")
	var save = fresh()
	same(save.settings, SaveGame.default_settings(), "defaults without files")
	same(save.recovered, [], "nothing to recover on first start")
	check(save.set_setting("volume_music", 0.25), "setting is written")
	save.set_setting("language", "es")
	same(TranslationServer.get_locale(), "es", "language applies at once")
	save.set_setting("animation_speed", 99)
	save.set_setting("quality", "ultra")
	same(save.set_setting("unknown", 1), false, "unknown setting")
	var again = fresh()
	same(again.get_setting("volume_music"), 0.25, "volume survives")
	same(again.get_setting("language"), "es", "language survives")
	same(again.get_setting("animation_speed"), 4.0, "numbers are limited")
	same(again.get_setting("quality"), "auto", "bad choice falls back")
	again.set_setting("volume_music", 1.0)
	same(fresh().get_setting("volume_music"), 1.0, "whole numbers stay floats")
	again.reset_settings()
	same(fresh().get_setting("language"), "auto", "reset")

func test_slots() -> void:
	wipe()
	var save = fresh()
	same(save.summaries(), [{}, {}, {}], "three empty slots")
	same(save.load_slot(7), {}, "no such slot")
	same(save.save_slot(-1, Progress.new_slot()), false, "no such slot to write")
	var slot = save.create_slot(1, "Ana ñandú “x”", true)
	Progress._earn(slot, 2000, 2000)
	Progress.buy_skill(slot, "legion_pawn_tempered_shield")
	Progress.buy_item(slot, "siege_maul")
	Progress.equip(slot, "undead", "rook", "siege_maul")
	Progress.buy_cosmetic(slot, "weapon_gilded")
	Progress.choose_cosmetic(slot, "legion", "weapon_gilded")
	Progress.buy_cosmetic(slot, "wood")
	Progress.choose_cosmetic(slot, "", "wood")
	Progress.finish_tutorial(slot, "king")
	Progress.finish(slot, "legion_03", {"outcome": "win", "stars": [true, true, false], "hidden": true, "facts": {"turns": 8, "lost_officers": {"rook": 1}}})
	check(save.save_slot(1, slot), "slot is written")
	var loaded = fresh().load_slot(1)
	for key in slot:
		same(var_to_str(loaded.get(key)), var_to_str(slot[key]), "slot field " + key)
	same(loaded.armies.legion.fallen, {"rook": 1}, "hardcore loss survives")
	var list = fresh().summaries()
	same([list[0], list[1].won, list[1].stars, list[1].hardcore, list[1].resume], [{}, 1, 2, true, false], "slot summary")
	save.delete_slot(1)
	same(fresh().load_slot(1), {}, "deleted slot stays deleted")

func test_resume() -> void:
	wipe()
	var save = fresh()
	save.create_slot(0, "A")
	for id in ["legion_02", "undead_15"]:
		var l = Progress.level(id)
		var game = Progress.create_match(Progress.new_slot(), id)
		var tracker = Objectives.create(game, l)
		for i in range(6):
			var by = game.position.turn if game is ChessMatch else game.turn
			var list = game.position.legal_moves() if game is ChessMatch else game.legal_actions()
			if list.is_empty():
				break
			var action = list[(i * 7) % list.size()]
			tracker.record(by, action, game.play_events(action) if game is ChessMatch else game.play(action))
		check(save.save_match("slot_0", {"mode": "campaign", "level": id, "fantasy": l.fantasy, "snapshot": game.snapshot(), "tracker": tracker.to_dict()}), "battle is written")
		var data = fresh().load_match("slot_0")
		if not check(not data.is_empty(), id + " battle is found"):
			continue
		var back
		if data.fantasy:
			back = FantasyMatch.restore(data.snapshot)
		else:
			back = ChessMatch.restore(data.snapshot)
		if not check(back != null, id + " battle is restored"):
			continue
		same(var_to_str(back.snapshot()), var_to_str(game.snapshot()), id + " snapshot is identical")
		same(var_to_str(Objectives.from_dict(data.tracker).facts()), var_to_str(tracker.facts()), id + " tracker is identical")
		same(fresh().summaries()[0].resume, true, "slot shows a battle to resume")
	save.clear_match("slot_0")
	same(fresh().load_match("slot_0"), {}, "cleared battle")
	same(save.save_match("../x", {"snapshot": {"a": 1}}), false, "odd keys are refused")
	put("match_quick.json", envelope({"snapshot": 3}, 2))
	same(fresh().load_match("quick"), {}, "battle without a snapshot is ignored")

func named(title: String) -> Dictionary:
	return Progress.new_slot(title)

func test_crash_and_damage() -> void:
	wipe()
	var save = fresh()
	save.save_slot(0, named("one"))
	save.save_slot(0, named("two"))
	var good = FileAccess.get_file_as_string(FOLDER + "/slot_0.json")
	# Main file cut in half: the backup answers.
	put("slot_0.json", good.left(good.length() / 2))
	var reader = fresh()
	same(reader.load_slot(0).name, "one", "backup replaces a cut file")
	same(reader.recovered, [{"file": "slot_0", "from": "backup"}], "recovery is reported")
	# Saving after that keeps the good backup and sets the damaged file aside.
	check(reader.save_slot(0, named("three")), "save after damage")
	check(FileAccess.file_exists(FOLDER + "/slot_0.broken"), "damaged file is kept aside")
	same(fresh().load_slot(0).name, "three", "new save wins")
	put("slot_0.json", "")
	same(fresh().load_slot(0).name, "one", "backup was not replaced by the damaged file")
	# Crash after the temporary file was finished, before the rename.
	wipe()
	save = fresh()
	save.save_slot(0, named("old"))
	DirAccess.rename_absolute(FOLDER + "/slot_0.json", FOLDER + "/slot_0.bak")
	put("slot_0.tmp", envelope(named("new"), 2, 99))
	same(fresh().load_slot(0).name, "new", "finished temporary file is used")
	# Crash while writing the temporary file.
	wipe()
	save = fresh()
	save.save_slot(0, named("old"))
	put("slot_0.tmp", envelope(named("new"), 2, 99).left(80))
	same(fresh().load_slot(0).name, "old", "unfinished temporary file is ignored")
	# One changed character is noticed.
	put("slot_0.json", FileAccess.get_file_as_string(FOLDER + "/slot_0.json").replace("old", "odd"))
	same(fresh().load_slot(0), {}, "changed text fails the checksum")
	same(fresh().settings, SaveGame.default_settings(), "other files are not affected")

func test_random_damage() -> void:
	wipe()
	var save = fresh()
	save.save_slot(2, named("first"))
	save.save_slot(2, named("second"))
	var bytes = FileAccess.get_file_as_bytes(FOLDER + "/slot_2.json")
	var random = RandomNumberGenerator.new()
	random.seed = 11
	var from_main = 0
	for i in range(200):
		var broken = bytes.duplicate()
		match i % 3:
			0: broken.resize(random.randi() % bytes.size())
			1: broken[random.randi() % bytes.size()] = random.randi() % 128
			2:
				for j in range(20):
					broken[random.randi() % bytes.size()] = 1 + random.randi() % 127
		var out = FileAccess.open(FOLDER + "/slot_2.json", FileAccess.WRITE)
		out.store_buffer(broken)
		out.close()
		var slot = fresh().load_slot(2)
		if not check(slot.get("name") in ["first", "second"], "damage %d is survived" % i):
			break
		from_main += int(slot.name == "second")
	print("Random damage: 200 files, %d still valid, %d restored from backup" % [from_main, 200 - from_main])

func test_migration() -> void:
	wipe()
	put("settings.json", envelope({"language": "es", "volume": 0.4, "drag": false}, 1))
	var old = {"name": "Old", "gold": 340, "xp": 20, "levels": {"legion_01": 3, "legion_02": 1, "gone_99": 2}, "stats": {"wins": 4}}
	put("slot_0.json", envelope(old, 1))
	var save = fresh()
	same([save.get_setting("language"), save.get_setting("volume_master"), save.get_setting("drag"), save.get_setting("haptics")], ["es", 0.4, false, true], "old settings")
	var slot = save.load_slot(0)
	same([slot.name, slot.gold, slot.stats.wins], ["Old", 340, 4], "old slot")
	same(slot.levels.legion_01.stars, [true, true, true], "three stars carried over")
	same(slot.levels.legion_02.stars, [true, false, false], "one star carried over")
	same(slot.levels.size(), 2, "levels that no longer exist are dropped")
	check(Progress.unlocked(slot, "legion_03"), "old progress opens levels")
	save.save_slot(0, slot)
	same(int(JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "/slot_0.json")).schema), SaveGame.SCHEMA, "written back in the new schema")
	put("slot_1.json", envelope(named("future"), 99))
	same(fresh().load_slot(1).name, "future", "a newer schema is read as far as it is understood")

func test_hostile_values() -> void:
	wipe()
	var cases = [
		{"name": 5, "gold": "many", "levels": [1, 2], "armies": 7, "items": {"siege_maul": -4}, "stats": null},
		{"gold": -50, "xp": 1e300, "levels": {"legion_01": {"stars": "x", "won": 1}}, "achievements": {"nope": 1}, "cosmetics": [1, null, "zzz"]},
		{"armies": {"legion": {"skills": {"pawn": ["legion_pawn_shield_captain", 4]}, "equipment": {"pawn": {"weapon": "kingsbane"}}, "look": {"material": "magic"}, "fallen": {"queen": 50}}}, "hardcore": true},
	]
	for i in range(cases.size()):
		put("slot_0.json", envelope(cases[i], 2))
		var slot = fresh().load_slot(0)
		check(slot.gold >= 0 and slot.xp >= 0, "case %d money" % i)
		for l in Progress.levels():
			check(Progress.create_match(slot, l.id) != null, "case %d still plays %s" % [i, l.id])
		same(slot.armies.legion.skills, {}, "case %d has no unearned skills" % i)
		same(slot.armies.legion.equipment, {}, "case %d wears nothing it does not own" % i)
	same(fresh().load_slot(0).armies.legion.fallen, {"queen": 1}, "losses are limited to the roster")
	put("settings.json", envelope({"volume_music": "loud", "drag": 1, "language": ["es"], "text_size": 40, "active_slot": 2.0}, 2))
	var s = fresh().settings
	same([s.volume_music, s.drag, s.language, s.text_size, s.active_slot], [0.7, true, "auto", 1.6, 2], "settings are cleaned")
