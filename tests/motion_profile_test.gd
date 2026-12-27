extends Node
## Numeric motion and camera-regression checks, independent of frame pacing.
const MotionProfile = preload("res://scripts/view/motion_profile.gd")
var failures := 0

func expect(ok: bool, what: String):
	if not ok:
		failures += 1
		push_error("FAILED: " + what)

func _ready():
	await get_tree().process_frame
	var origin := Vector3(-1.5, 0, -0.5)
	var goal := Vector3(0.5, 0, 0.5)
	var apex := minf(MotionProfile.KNIGHT_MAX_APEX, 0.35 + origin.distance_to(goal) * 0.28)
	for reduced in [false, true]:
		for knight in [false, true]:
			for fps in [30, 60, 120]:
				var previous := origin
				var max_height := 0.0
				for frame in range(fps + 1):
					var u: float = float(frame) / float(fps)
					var sample := MotionProfile.travel_position(origin, goal, u, knight, reduced)
					max_height = maxf(max_height, sample.y)
					expect(sample.y >= 0 and sample.y <= MotionProfile.KNIGHT_MAX_APEX + 0.0001, "bounded travel height")
					expect(sample.x >= previous.x - 0.0001 and sample.x <= goal.x + 0.0001, "monotonic grounded path")
					previous = sample
				expect(previous.is_equal_approx(goal), "exact landing")
				expect(is_equal_approx(max_height, apex if knight and not reduced else 0.0), "expected apex at each sampling rate")
			expect(MotionProfile.travel_position(origin, goal, -0.1, knight, reduced) == origin, "clamped start")
			expect(MotionProfile.travel_position(origin, goal, 1.1, knight, reduced) == goal, "clamped end")
	var t := MotionProfile.travel_duration(origin.distance_to(goal), true, false, 1.0)
	expect(is_equal_approx(MotionProfile.travel_duration(origin.distance_to(goal), true, false, 2.0), t / 2.0), "speed scales timeline")
	var previous := MotionProfile.travel_position(origin, goal, 0.4, true, false).y
	var current := MotionProfile.travel_position(origin, goal, 0.5, true, false).y
	var next := MotionProfile.travel_position(origin, goal, 0.6, true, false).y
	expect(is_equal_approx(next - 2.0 * current + previous, -8.0 * apex * 0.01), "constant vertical acceleration")
	for fps in [30, 60, 120]:
		var strongest := 0.0
		for frame in range(fps + 1):
			var elapsed: float = float(frame) / float(fps)
			var offset := MotionProfile.impact_offset(elapsed, 2.0)
			strongest = maxf(strongest, offset.length())
			expect(offset.length() <= MotionProfile.CAMERA_MAX_OFFSET + 0.0001, "bounded camera kick")
			expect(elapsed < MotionProfile.CAMERA_IMPACT_SECONDS or offset == Vector2.ZERO, "camera settles")
		expect(strongest > 0.0, "visible impact cue on every frame rate")
	var rig := CameraRig.new()
	add_child(rig)
	rig.kick(0.8)
	var started := rig.shake_started_usec
	rig.kick(1.0)
	expect(rig.shake_started_usec == started and is_equal_approx(rig.shake, 1.0), "overlapping impacts do not extend shake")
	rig.cam.h_offset = 0.08
	rig.cam.v_offset = 0.05
	rig.reduced = true
	expect(rig.shake == 0.0 and rig.cam.h_offset == 0.0 and rig.cam.v_offset == 0.0, "reduced motion clears camera immediately")
	rig.kick(1.0)
	expect(rig.shake == 0.0, "reduced motion blocks new kick")
	rig.queue_free()
	await get_tree().process_frame
	# Exercise the real BattleView and existing rig asset, not just the math.
	for reduced in [false, true]:
		var v := BattleView.new()
		add_child(v)
		v.setup("royal", "", {}, {"quality": 0, "cinematic": false, "reduced": reduced})
		v.populate([{"square": 1, "kind": 2, "color": 1}])
		var knight: PieceActor = v.actors[1]
		var heights: Array[float] = []
		var sample := func(): heights.append(knight.position.y)
		get_tree().process_frame.connect(sample)
		await v.perform([{"t": "move", "from": 1, "to": 18}])
		get_tree().process_frame.disconnect(sample)
		expect(v.actors.has(18) and not v.actors.has(1), "real knight move rekeys actor")
		expect(knight.position.is_equal_approx(v.square_pos(18)), "real knight plants at target")
		var max_height: float = heights.max() if not heights.is_empty() else -1.0
		expect(absf(max_height) < 0.0001 if reduced else max_height > 0.4, "real knight matches motion setting")
		if reduced:
			var summon_heights: Array[float] = []
			var sample_summon := func():
				if v.actors.has(20):
					summon_heights.append(v.actors[20].position.y)
			get_tree().process_frame.connect(sample_summon)
			await v.perform([{"t": "summon", "at": 20, "kind": 1, "color": 1}])
			get_tree().process_frame.disconnect(sample_summon)
			expect(not summon_heights.is_empty() and absf(summon_heights.max()) < 0.0001 and absf(summon_heights.min()) < 0.0001, "reduced-motion summon stays grounded")
		v.queue_free()
		await get_tree().process_frame
	print("motion profile failures: ", failures)
	get_tree().quit(1 if failures > 0 else 0)
