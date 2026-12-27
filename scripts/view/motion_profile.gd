extends RefCounted
## Native, cosmetic-only motion curves. Positions and camera offsets depend on
## elapsed time, not render frame count, animation assets or the rules engine.

const CAMERA_IMPACT_SECONDS := 0.32
const CAMERA_ATTACK_SECONDS := 0.035
const CAMERA_MAX_OFFSET := 0.10
const KNIGHT_MAX_APEX := 1.25

static func travel_duration(distance: float, knight: bool, run: bool, speed: float) -> float:
	return clampf(0.28 + distance * (0.115 if knight or run else 0.15), 0.34, 1.05) / maxf(speed, 0.01)

static func travel_position(from: Vector3, to: Vector3, progress: float, knight: bool, reduced: bool) -> Vector3:
	var u := clampf(progress, 0.0, 1.0)
	if knight and not reduced:
		# Ballistic arc: a constant horizontal rate and constant downward
		# acceleration, hitting the board at exactly the last sample.
		var apex := minf(KNIGHT_MAX_APEX, 0.35 + from.distance_to(to) * 0.28)
		return from.lerp(to, u) + Vector3.UP * (4.0 * apex * u * (1.0 - u))
	# Reduced motion stays grounded; other moves retain their sine ease.
	var k := smoothstep(0.0, 1.0, u) if reduced else 0.5 - 0.5 * cos(PI * u)
	return from.lerp(to, k)

static func impact_offset(elapsed: float, power: float) -> Vector2:
	if elapsed <= 0.0 or elapsed >= CAMERA_IMPACT_SECONDS:
		return Vector2.ZERO
	# Smooth onset and decay; sample the same continuous damped motion on
	# every device. This uses world-space camera offsets, not random pixels.
	var envelope := smoothstep(0.0, CAMERA_ATTACK_SECONDS, elapsed) * (1.0 - smoothstep(CAMERA_ATTACK_SECONDS, CAMERA_IMPACT_SECONDS, elapsed))
	var oscillation := Vector2(sin(TAU * 9.0 * elapsed), 0.45 * sin(TAU * 12.0 * elapsed))
	return oscillation.limit_length(1.0) * CAMERA_MAX_OFFSET * clampf(power, 0.0, 1.0) * envelope
