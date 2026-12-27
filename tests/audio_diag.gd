extends SceneTree
func _initialize():
	call_deferred("start")

func start():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 120:
		await process_frame
	var audio = game.player_pc._audio
	print("PCM playing ",audio.idle.playing, " frames ",Engine.get_frames_drawn())
	var mode = OS.get_cmdline_user_args()[0]
	if mode=="stop":
		audio.set_running(false)
	elif mode=="free":
		game.queue_free()
	elif mode=="clear":
		audio.set_running(false)
		audio.idle.stream = null
	elif mode=="wait":
		audio.set_running(false)
		for i in 6:
			await process_frame
	elif mode=="drain":
		game.queue_free()
		await process_frame
		var start_time = Time.get_ticks_msec()
		while Time.get_ticks_msec()-start_time<80:
			await process_frame
	elif mode=="grace":
		audio.set_running(false)
		var start_time = Time.get_ticks_msec()
		while Time.get_ticks_msec()-start_time<80:
			await process_frame
	print("done ",mode)
	quit()
