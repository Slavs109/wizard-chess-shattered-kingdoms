extends Node3D

var game = ChessMatch.new()
var camera: Camera3D
var pieces: Node3D
var markers: Node3D
var selected = -1
var yaw = 0.0
var distance = 12.0
var dragging = false
var label: Label
var promotion_panel: HBoxContainer
var pending: Array = []
var busy = false

func material(color: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.75
	return m

func box(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color):
	var node = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = dimensions
	node.mesh = mesh
	node.material_override = material(color)
	parent.add_child(node)
	node.position = pos
	return node

func square(i: int) -> Vector3:
	return Vector3(i%8-3.5,0,i/8-3.5)

func _ready():
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#171b24")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#c3c9e1")
	env.environment.ambient_light_energy = 0.65
	add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-35,0)
	sun.shadow_enabled = true
	add_child(sun)
	box(self,Vector3(0,-0.32,0),Vector3(8.5,0.5,8.5),Color("#45372a"))
	for i in range(64):
		var p = square(i)
		box(self,p,Vector3(0.99,0.15,0.99),Color("#bcb39b") if (i%8+i/8)%2 == 0 else Color("#555968"))
	pieces = Node3D.new()
	add_child(pieces)
	markers = Node3D.new()
	add_child(markers)
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	update_camera()
	var ui = CanvasLayer.new()
	add_child(ui)
	var panel = VBoxContainer.new()
	panel.position = Vector2(16,16)
	ui.add_child(panel)
	label = Label.new()
	panel.add_child(label)
	var undo = Button.new()
	undo.text = "Undo / Deshacer"
	undo.pressed.connect(func(): 
		if not busy and game.undo():
			selected = -1
			pending.clear()
			promotion_panel.hide()
			refresh())
	panel.add_child(undo)
	var reset = Button.new()
	reset.text = "Restart / Reiniciar"
	reset.pressed.connect(func():
		if not busy:
			game = ChessMatch.new()
			selected = -1
			pending.clear()
			promotion_panel.hide()
			refresh())
	panel.add_child(reset)
	promotion_panel = HBoxContainer.new()
	panel.add_child(promotion_panel)
	for kind in [2,3,4,5]:
		var button = Button.new()
		button.text = ["","","N","B","R","Q"][kind]
		button.pressed.connect(promote.bind(kind))
		promotion_panel.add_child(button)
	promotion_panel.hide()
	refresh()

func update_camera():
	camera.position = Vector3(sin(yaw)*distance*0.65,distance*0.85,cos(yaw)*distance*0.65)
	camera.look_at(Vector3.ZERO)

func clear(parent: Node3D):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func refresh():
	clear(pieces)
	clear(markers)
	for i in range(64):
		var piece = game.position.board[i]
		if piece == 0:
			continue
		var root = Node3D.new()
		pieces.add_child(root)
		root.position = square(i)
		var c = Color("#e3dac2") if piece > 0 else Color("#34394a")
		box(root,Vector3(0,0.15,0),Vector3(0.7,0.16,0.7),c)
		var h = 0.35+absi(piece)*0.12
		box(root,Vector3(0,0.23+h/2,0),Vector3(0.43,h,0.43),c)
		var tag = Label3D.new()
		tag.text = ["","P","N","B","R","Q","K"][absi(piece)]
		tag.position = Vector3(0,h+0.48,0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 48
		root.add_child(tag)
	if selected >= 0:
		for m in game.position.legal_moves():
			if m.from == selected:
				box(markers,square(m.to)+Vector3(0,0.09,0),Vector3(0.35,0.03,0.35),Color("#69bc83"))
	var status = game.status()
	label.text = status if status != "" else ("White / Blancas" if game.position.turn == 1 else "Black / Negras")

func select_at(screen: Vector2):
	if busy or not pending.is_empty() or game.status() != "":
		return
	var origin = camera.project_ray_origin(screen)
	var direction = camera.project_ray_normal(screen)
	var hit = Plane(Vector3.UP,0.08).intersects_ray(origin,direction)
	if hit == null:
		return
	var x = floori(hit.x+4)
	var z = floori(hit.z+4)
	if x < 0 or x > 7 or z < 0 or z > 7:
		return
	var i = z*8+x
	if game.position.board[i]*game.position.turn > 0:
		selected = i
		refresh()
		return
	var choices = []
	for m in game.position.legal_moves():
		if m.from == selected and m.to == i:
			choices.append(m)
	if choices.size() > 1:
		pending = choices
		promotion_panel.show()
	elif choices.size() == 1:
		game.play(choices[0])
		selected = -1
		refresh()

func promote(kind: int):
	for m in pending:
		if m.promotion == kind:
			game.play(m)
			break
	pending.clear()
	promotion_panel.hide()
	selected = -1
	refresh()

func _unhandled_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			select_at(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			distance = clampf(distance + (-0.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8),7,20)
			update_camera()
	elif event is InputEventMouseMotion and dragging:
		yaw -= event.relative.x*0.01
		update_camera()
	elif event is InputEventScreenTouch and event.pressed:
		select_at(event.position)
