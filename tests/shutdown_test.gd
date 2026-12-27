extends SceneTree
## Exercise the same close request as the desktop window manager.
func _initialize():
	run.call_deferred()

func run():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 120:
		await process_frame
	var audio = game.player_pc._audio
	if not audio or not audio.idle.playing:
		push_error("Expected the office PC fan to be running before close")
		quit(1)
		return
	root.close_requested.emit()
	if audio.running or audio.idle.playing or audio.boot.playing or audio.post.playing:
		push_error("Machine audio did not stop on close request")
		quit(1)
		return
	print("Main scene and clean shutdown failures = 0")
	var deadline := Time.get_ticks_msec()+1500
	while Time.get_ticks_msec()<deadline:
		await process_frame
	if is_instance_valid(game):
		push_error("Game failed to close")
		quit(1)
