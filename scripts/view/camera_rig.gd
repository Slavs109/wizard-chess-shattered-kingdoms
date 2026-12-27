class_name CameraRig
extends Node3D
## Orbit camera: drag to turn, pinch to zoom, twist to rotate. The board can never leave the screen.
const MotionProfile = preload("res://scripts/view/motion_profile.gd")
const PITCH = Vector2(24.0, 82.0)
const PRESETS = [Vector2(0.0, 57.0), Vector2(0.0, 80.0), Vector2(38.0, 32.0)]
var cam = Camera3D.new()
var yaw = 0.0
var pitch = 57.0
var zoom = 1.0
var home_yaw = 0.0
var preset = 0
var shake = 0.0
var shake_started_usec := 0
var reduced = false:
	set(value):
		reduced = value
		if reduced:
			clear_shake()
var film = false
var margin = Vector4(0.03, 0.09, 0.03, 0.12) # left, top, right, bottom share kept free for the interface
var tween: Tween
var fit = 12.0
var fit_key = Vector4.ZERO

func _init():
	cam.fov = 38.0
	cam.near = 0.1
	cam.far = 160.0
	add_child(cam)

func _ready():
	cam.current = true
	apply()

func place(y: float, p: float, d: float):
	var a = deg_to_rad(y)
	var b = deg_to_rad(p)
	cam.position = Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b)) * d
	cam.look_at_from_position(cam.position, Vector3(0, 0.1, 0))

func fits() -> bool:
	var s = get_viewport().get_visible_rect().size
	var area = Rect2(s.x * margin.x, s.y * margin.y, s.x * (1.0 - margin.x - margin.z), s.y * (1.0 - margin.y - margin.w))
	for x in [-4.15, 4.15]:
		for z in [-4.15, 4.15]:
			for y in [-0.1, 0.9]:
				var p = Vector3(x, y, z)
				if cam.is_position_behind(p) or not area.has_point(cam.unproject_position(p)):
					return false
	return true

func apply():
	if film or not is_inside_tree():
		return
	var s = get_viewport().get_visible_rect().size
	# a tall phone fixes the sideways angle instead, so the camera stays inside the arena
	cam.keep_aspect = Camera3D.KEEP_WIDTH if s.x < s.y else Camera3D.KEEP_HEIGHT
	cam.fov = 37.0 if s.x < s.y else 38.0
	var key = Vector4(yaw, pitch, s.x, s.y)
	if key != fit_key:
		fit_key = key
		var low = 6.0
		var high = 70.0
		for i in 12:
			var mid = (low + high) / 2.0
			place(yaw, pitch, mid)
			if fits():
				high = mid
			else:
				low = mid
		fit = high
	place(yaw, pitch, fit * zoom)

func orbit(d: Vector2):
	yaw -= d.x * 0.25
	pitch = clampf(pitch + d.y * 0.18, PITCH.x, PITCH.y)
	apply()

func scale_by(f: float):
	zoom = clampf(zoom * f, 0.45, 1.35)
	apply()

func go(to_yaw: float, to_pitch: float, to_zoom := 1.0, time := 0.4):
	if tween:
		tween.kill()
	film = false
	var y0 = yaw
	var y1 = y0 + wrapf(to_yaw - y0, -180.0, 180.0)
	var p0 = pitch
	var z0 = zoom
	if reduced:
		time = 0.01
	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(t):
		yaw = lerpf(y0, y1, t)
		pitch = lerpf(p0, to_pitch, t)
		zoom = lerpf(z0, to_zoom, t)
		apply(), 0.0, 1.0, time)

func reset():
	go(home_yaw + PRESETS[preset].x, PRESETS[preset].y)

func next_preset():
	preset = (preset + 1) % PRESETS.size()
	reset()

func turn_to(color: int):
	home_yaw = 0.0 if color > 0 else 180.0
	reset()

## A close side view of a duel. The board view returns with `cut_back`.
func close_up(a: Vector3, b: Vector3, tall: float, time := 0.45) -> Vector3:
	film = true
	var mid = (a + b) / 2.0 + Vector3(0, tall * 0.45, 0)
	var along = (b - a).normalized() if a.distance_to(b) > 0.1 else Vector3.FORWARD
	var side = along.cross(Vector3.UP)
	if side.dot(cam.global_position - mid) < 0.0:
		side = -side
	var portrait = get_viewport().get_visible_rect().size.aspect() < 1.0
	var goal = mid + (side * 0.86 - along * 0.5).normalized() * (3.6 if portrait else 3.1) + Vector3(0, 1.1, 0)
	var from = cam.global_transform
	var to = Transform3D(Basis(), goal).looking_at(mid, Vector3.UP)
	if tween:
		tween.kill()
	tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(func(t): cam.global_transform = from.interpolate_with(to, t), 0.0, 1.0, time)
	return goal

func cut_back(time := 0.4):
	if not film:
		return
	var from = cam.global_transform
	film = false
	apply()
	var to = cam.global_transform
	film = true
	if tween:
		tween.kill()
	tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(t): cam.global_transform = from.interpolate_with(to, t), 0.0, 1.0, time)
	tween.tween_callback(func():
		film = false
		apply())

func clear_shake():
	shake = 0.0
	shake_started_usec = 0
	cam.h_offset = 0.0
	cam.v_offset = 0.0

func kick(power: float):
	if reduced or power <= 0.0:
		return
	var now := Time.get_ticks_usec()
	var elapsed := (now - shake_started_usec) / 1000000.0
	if shake == 0.0 or elapsed >= MotionProfile.CAMERA_IMPACT_SECONDS:
		shake_started_usec = now
		shake = clampf(power, 0.0, 1.0)
	else:
		# A barrage must not indefinitely restart the camera impact; keep the
		# strongest kick within the current short motion window.
		shake = maxf(shake, clampf(power, 0.0, 1.0))

func _process(_dt):
	if reduced:
		clear_shake()
		return
	if shake <= 0.0:
		return
	var elapsed := (Time.get_ticks_usec() - shake_started_usec) / 1000000.0
	if elapsed >= MotionProfile.CAMERA_IMPACT_SECONDS:
		clear_shake()
		return
	# Real-time sampling keeps the same impact response during cinematic
	# slow motion, frame drops, or playback speed changes.
	var offset := MotionProfile.impact_offset(elapsed, shake)
	cam.h_offset = offset.x
	cam.v_offset = offset.y
