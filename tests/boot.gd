extends SceneTree
## Runs a test that needs the autoloads: RUN=res://tests/view_test.gd godot --headless --script tests/boot.gd
func _initialize():
	await process_frame
	var script = load(OS.get_environment("RUN"))
	if script == null or not script.can_instantiate():
		push_error("Test does not compile")
		quit(1)
		return
	root.add_child(script.new())
