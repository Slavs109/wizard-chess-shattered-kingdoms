extends SceneTree
## godot --headless --path . -s res://tests/audio_test.gd      (after an --import)

const ARENAS := ["royal", "crypt", "forest", "volcano", "temple", "citadel"]
const TRIPLE := ["step", "step_heavy", "gallop", "snort", "sword_swing", "sword_hit", "hammer", "spear_thrust", "lance_charge", "staff_cast",
	"magic_bolt", "magic_impact", "explosion", "stone_crack", "stone_shatter", "rubble", "shield_block", "move", "capture", "coin", "star", "page"]
const SINGLE := ["heal", "mana", "freeze", "fire", "poison", "summon", "push", "hazard", "ui_click", "ui_back", "select", "illegal", "check", "unlock", "level_up"]
const LIMIT := 28 * 1024 * 1024
var failures := 0
var checks := 0


func ok(good: bool, label: String) -> void:
	checks += 1
	if not good:
		failures += 1
		printerr("FAIL ", label)


func stream(key: String) -> AudioStream:
	var path := "res://assets/audio/%s.ogg" % key
	if not ResourceLoader.exists(path):
		ok(false, key + " exists and is imported")
		return null
	var s := load(path) as AudioStream
	ok(s != null and s.get_length() > 0.02, key + " loads")
	return s


func looped(key: String, low: float, high: float) -> float:
	var s := stream(key)
	if s == null:
		return -1.0
	ok(s is AudioStreamOggVorbis and s.loop, key + " loops through its import settings")
	ok(s.get_length() >= low and s.get_length() <= high, "%s length %.2f" % [key, s.get_length()])
	return s.get_length()


func _initialize() -> void:
	run()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func run() -> void:
	files()
	await engine()
	print("audio checks: %d" % checks)
	print("audio failures: %d" % failures)
	quit(1 if failures else 0)


func files() -> void:
	for a in ARENAS:
		var calm := looped("music_%s_calm" % a, 60, 110)
		var battle := looped("music_%s_battle" % a, 60, 110)
		ok(calm > 0 and calm == battle, "%s stems have identical length (%f, %f)" % [a, calm, battle])
		looped("amb_" + a, 20, 30)
	looped("music_menu", 60, 110)
	looped("music_map", 60, 110)
	looped("amb_menu", 20, 30)
	var shots := ["sting_victory", "sting_defeat", "sting_story"]
	for k in SINGLE:
		shots.append("sfx_" + k)
	for k in TRIPLE:
		for i in 3:
			shots.append("sfx_%s_%d" % [k, i + 1])
	for army in ["legion", "undead"]:
		for rank in ["", "king_", "queen_"]:
			for what in ["grunt", "cry", "death"]:
				for i in 3:
					shots.append("voice_%s_%s%s_%d" % [army, rank, what, i + 1])
	for k in shots:
		var s := stream(k)
		ok(s == null or not s.loop, k + " does not loop")
	var total := 0
	var d := DirAccess.open("res://assets/audio")
	ok(d != null, "audio folder opens")
	if d != null:
		for f in d.get_files():
			if f.ends_with(".ogg"):
				total += FileAccess.get_file_as_bytes("res://assets/audio/" + f).size()
	ok(total > 0 and total < LIMIT, "total size %d" % total)
	print("audio bytes: %d" % total)


func peak() -> float:
	return maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0))


func engine() -> void:
	var sound = load("res://scripts/core/sound.gd").new()
	root.add_child(sound)
	await process_frame
	# Without a display everything is accepted and nothing plays.
	ok(sound.active == (DisplayServer.get_name() != "headless"), "headless detection")
	sound.active = false
	sound.music("royal")
	sound.intensity(1.0)
	sound.ambience("royal")
	sound.cue("hammer")
	sound.cue_at("hammer", Vector3(3, 0, 0))
	sound.voice("legion", "king", "cry")
	await process_frame
	ok(not sound.decks[0].playing and not sound.decks[1].playing and not sound.pool[0].playing, "inactive is silent")
	sound.current = ""
	sound.environment = ""
	sound._heat_goal = 0.0
	# Now run the real mixer on whatever driver there is.
	sound.active = true
	sound.music("royal")
	sound.ambience("royal")
	var deck: AudioStreamPlayer = sound.decks[sound._deck]
	ok(deck.playing and deck.stream is AudioStreamSynchronized, "arena music runs both stems")
	await wait(0.6)
	ok(peak() > -60.0, "mixer output is audible (%.1f dB)" % peak())
	ok(deck.stream.get_sync_stream_volume(1) <= -59.0, "battle stem silent when calm")
	sound.intensity(1.0, true)
	ok(deck.stream.get_sync_stream_volume(0) <= -59.0 and deck.stream.get_sync_stream_volume(1) > -0.1, "battle stem at full intensity")
	sound.intensity(0.5, true)
	ok(absf(deck.stream.get_sync_stream_volume(0) + 3.01) < 0.1, "equal power in the middle")
	# Cross the loop point.
	deck.play(deck.stream.get_sync_stream(0).get_length() - 0.3)
	await wait(0.9)
	ok(deck.playing and peak() > -60.0, "music continues over the loop point")
	sound.music("menu")
	sound.ambience("menu")
	await wait(1.8)
	ok(not deck.playing and sound.decks[sound._deck].playing, "track change fades the old deck out")
	# Variants never repeat back to back.
	var before := ""
	var same := 0
	for i in 60:
		var now: String = sound.pick("sfx_step")
		same += int(now == before)
		before = now
	ok(same == 0, "no immediate repeats")
	ok(sound.variants("sfx_step").size() == 3 and sound.variants("sfx_heal").size() == 1, "variant discovery")
	for key in TRIPLE + SINGLE:
		sound.cue_at(key, Vector3(randf_range(-4, 4), 0, 0), 0.5)
	for army in ["legion", "undead"]:
		for id in ["pawn", "knight", "bishop", "rook", "queen", "king", 6]:
			for what in ["grunt", "cry", "death"]:
				sound.voice(army, id, what, Vector3.ZERO)
	ok(sound._warned.is_empty(), "every cue and voice resolves: %s" % [sound._warned.keys()])
	ok(sound.pan_of(Vector3(-4, 0, 0)) < -0.5 and sound.pan_of(Vector3(4, 0, 0)) > 0.5, "panning sides")
	print("one deliberate missing-audio warning follows")
	sound.cue("no_such_sound")
	sound._stamp.clear()
	sound.cue("no_such_sound")
	ok(sound._warned.size() == 1, "missing file warns once")
	# Ducking.
	var music_bus := AudioServer.get_bus_index("Music")
	sound.set_levels({"Music": 1.0, "Effects": 0.0})
	sound.cue("victory")
	await wait(0.5)
	ok(AudioServer.get_bus_volume_db(music_bus) < -12.0, "music ducks under a sting")
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")), "zero volume mutes")
	sound.sting_player.stop()
	await wait(1.7)
	ok(AudioServer.get_bus_volume_db(music_bus) > -0.5, "music returns after a sting")
	# Focus.
	sound.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(sound.decks[sound._deck].stream_paused, "focus loss pauses")
	sound.set_levels({"Effects": 1.0})
	sound.cue("hammer")
	sound.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	sound.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	ok(not sound.decks[sound._deck].stream_paused and sound.decks[sound._deck].playing, "resume continues")
	sound.warm_arena("crypt")
	sound.music("crypt")
	await wait(0.3)
	sound.shutdown()
	sound.queue_free()
	await wait(0.2)
