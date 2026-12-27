extends "res://tests/files_test.gd"
## godot --headless --script res://tests/desktop_test.gd

func right_click(desk,p: Vector2):
	point(desk,p)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	root.push_input(right,true)
	right.pressed = false
	root.push_input(right,true)

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	var pc = game.player_pc
	var monitor = pc.get_parent().get_children().filter(func(n):return n.is_in_group("desk_slots") and n.device_type=="monitor")[0]
	monitor.use_screen()
	field.session.sync()
	var d = pc.desktop
	sign_in(d)
	var sh = d.shell
	var grid = sh.items
	var disk = sh.home.disk
	var config = disk.config
	var desktop := Files.desktop_folder(disk)
	right_click(d,grid.tile(12).get_center())
	hit(d,sh.context_item(1))
	type_text("Projekty")
	enter()
	var folder := Files.named(desktop,"Projekty")
	check(folder.get("cell")==12 and grid.grid[12]==folder,"Desktop folder created at pointer")
	check(Files.remove(pc,desktop)!="" and Files.rename_item(pc,desktop,"Folder")!="","Keep desktop folder mounted")
	shortcut(KEY_N)
	type_text("Opis")
	enter()
	var note := Files.named(desktop,"Opis.txt")
	check(note.get("kind")=="text","New desktop document")
	point(d,grid.tile(note.cell).get_center())
	button_down(true)
	point(d,grid.tile(18).get_center())
	button_down(false)
	check(note.cell==18 and sh.current==-1,"Move file icon")
	hit(d,grid.tile(18))
	click()
	type_text("Sieć")
	await process_frame
	check(note.text=="Sieć","Open desktop file and edit it")
	root.push_input(key_event(KEY_F4))
	right_click(d,grid.tile(18).get_center())
	hit(d,sh.context_item(1))
	hit(d,grid.tile(12))
	click()
	var files = sh.windows[sh.current]
	check(is_same(files.directory,folder),"Open a desktop folder")
	shortcut(KEY_V)
	check(Files.named(folder,"Opis.txt").text=="Sieć","Desktop and Explorer share clipboard")
	root.push_input(key_event(KEY_F4))
	shortcut(KEY_V)
	check(Files.named(desktop,"Opis (2).txt").text=="Sieć","Paste duplicate onto desktop")
	root.push_input(key_event(KEY_DELETE))
	enter()
	check(not Files.named(desktop,"Opis (2).txt"),"Delete desktop copy")
	right_click(d,sh.task(3).get_center())
	hit(d,sh.context_item(1))
	check(3 in sh.shortcuts,"Pin network settings")
	hit(d,sh.task(4))
	var settings = sh.windows[4]
	hit(d,placed(settings.settings_tab(3),settings))
	hit(d,placed(settings.row_rect(1),settings))
	check(not grid.grid and desktop.items.size()==2,"Hide desktop files without deleting")
	hit(d,placed(settings.row_rect(1),settings))
	hit(d,placed(settings.row_rect(3),settings))
	check(grid.grid.size()==2 and sh.last_time.length()==8,"Show files and clock seconds")
	hit(d,placed(settings.row_rect(6),settings))
	check(config.download_folder=="Pulpit","Change download location")
	hit(d,placed(settings.settings_tab(5),settings))
	hit(d,placed(settings.row_rect(1),settings))
	check(d.pointer.scale.x>1.0,"Pointer size updates immediately")
	hit(d,placed(settings.settings_tab(4),settings))
	hit(d,placed(settings.app_rect(3),settings))
	check(3 not in sh.shortcuts,"Unpin without uninstalling")
	hit(d,placed(settings.package_rect(),settings))
	var web = sh.windows[2]
	check(web.history[web.cursor]==web.PULS,"Find installer from settings")
	hit(d,placed(web.download_rect(),web))
	sh.tick(3)
	var downloaded = web.session.recent_download
	check(is_same(Files.locate(pc,downloaded).parent,desktop),"Browser puts package directly on desktop")
	shortcut(KEY_D)
	hit(d,grid.tile(downloaded.cell))
	click()
	var wizard = sh.windows[sh.current]
	hit(d,placed(wizard.install_rect(),wizard))
	approve(d)
	hit(d,placed(wizard.row_rect(0),wizard))
	check(not config.puls and not wizard.session.job,"Installer cancellation leaves OS intact")
	hit(d,placed(wizard.install_rect(),wizard))
	approve(d)
	Files.remove(pc,web.session.recent_download)
	sh.tick(4)
	check(not config.puls and not wizard.session.job,"Lost package stops installation")
	root.push_input(key_event(KEY_F4))
	hit(d,sh.task(2))
	hit(d,placed(web.download_rect(),web))
	sh.tick(3)
	shortcut(KEY_J)
	enter()
	wizard = sh.windows[sh.current]
	hit(d,placed(wizard.pin_rect(),wizard))
	hit(d,placed(wizard.install_rect(),wizard))
	approve(d)
	sh.tick(4)
	check(config.puls and sh.apps.find("Puls USB") not in sh.shortcuts,"Install without a desktop shortcut")
	Files.remove(pc,web.session.recent_download)
	field.session.close()
	pc.press_power()
	pc.press_power()
	await wait_phase(pc,pc.Phase.READY)
	pc.finish_bios(false)
	monitor.use_screen()
	field.session.sync()
	d = pc.desktop
	sign_in(d)
	sh = d.shell
	check(sh.apps.find("Puls USB")>=0 and d.pointer.scale.x>1.0 and sh.last_time.length()==8,"Restart keeps settings and installed app")
	check(sh.items.grid[18].text=="Sieć" and sh.items.grid[12].name=="Projekty","Restart keeps desktop contents and positions")
	hit(d,sh.task(4))
	settings = sh.windows[4]
	hit(d,placed(settings.settings_tab(4),settings))
	hit(d,placed(settings.package_rect(),settings))
	check(config.puls and settings.removing,"Confirm uninstall explicitly")
	hit(d,placed(settings.package_rect(),settings))
	approve(d)
	check(not config.puls and sh.apps.find("Puls USB")==-1,"Uninstall removes the application")
	var iso := Files.download(disk,"luna")
	sh.open_iso(iso)
	check(sh.current==2 and sh.windows[2].history.back()=="puls.com","ISO opens program website when writer is missing")
	field.session.close()
	pc.press_power()
	await create_timer(0.5).timeout
	print("Desktop, settings and packages failures = ",failures)
	await game.shutdown(failures)
