extends "res://tests/screen_test.gd"
## godot --headless --script res://tests/files_test.gd
const Media := preload("res://scripts/os_media.gd")
const Files := Media.Files

func shortcut(code: Key,shift := false):
	var input := key_event(code)
	input.ctrl_pressed = true
	input.shift_pressed = shift
	root.push_input(input)

func enter():
	root.push_input(key_event(KEY_ENTER))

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
	game.held_device = "flash"
	check(field.attach(jack(pc,"USB-A",3))=="","Plug flash into office PC")
	var monitor = pc.get_parent().get_children().filter(func(n):return n.is_in_group("desk_slots") and n.device_type=="monitor")[0]
	monitor.use_screen()
	field.session.sync()
	var d = pc.desktop
	sign_in(d)
	var sh = d.shell
	var file_id = sh.apps.find("Pliki")
	check(sh.apps.find("Puls USB")==-1,"Puls USB is not preinstalled")
	hit(d,sh.shortcut(1))
	var hardware = sh.windows[1]
	var count := Media.disks(pc).size()+Media.sticks(pc).size()
	hit(d,placed(hardware.drive_rect(count-1,count),hardware))
	var f = sh.windows[file_id]
	check(is_same(f.directory,pc.medium("usb3").root),"Browse USB from computer overview")
	hit(d,placed(f.place_rect(3),f))
	var docs = f.directory
	point(d,f.position+Vector2(317,315))
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	root.push_input(right,true)
	check(f.popup.has_area(),"Open file manager context menu")
	hit(d,placed(f.popup_item(0),f))
	type_text("Kopie")
	enter()
	var folder = Files.named(docs,"Kopie")
	check(is_same(f.selected,folder) and folder.get("kind")=="folder","Create directory")
	enter()
	shortcut(KEY_N)
	type_text("Raport")
	enter()
	var report = Files.named(folder,"Raport.txt")
	enter()
	type_text("Treść")
	await process_frame
	check(report.get("text")=="Treść","Edit a file in Notepad")
	root.push_input(key_event(KEY_F4))
	root.push_input(key_event(KEY_BACKSPACE))
	shortcut(KEY_C)
	enter()
	shortcut(KEY_V)
	check(folder.items.size()==1 and f.notice!="","Prevent recursive paste")
	root.push_input(key_event(KEY_BACKSPACE))
	shortcut(KEY_V)
	var duplicate = Files.named(docs,"Kopie (2)")
	check(duplicate==f.selected and Files.named(duplicate,"Raport.txt")==report and not is_same(duplicate.items[0],report),"Deep copy folder")
	root.push_input(key_event(KEY_F2))
	type_text("Archiwum")
	enter()
	check(duplicate.name=="Archiwum","Rename copy")
	root.push_input(key_event(KEY_DELETE))
	hit(d,placed(f.dialog_button(false),f))
	check(Files.named(docs,"Archiwum")==duplicate,"Cancel deletion")
	root.push_input(key_event(KEY_DELETE))
	hit(d,placed(f.dialog_button(true),f))
	check(not Files.named(docs,"Archiwum") and Files.named(folder,"Raport.txt")==report,"Delete copy only")
	hit(d,sh.task(3))
	var network = sh.windows[3]
	hit(d,placed(network.wifi_rect(),network))
	hit(d,sh.task(2))
	var web = sh.windows[2]
	check(web.session.net=="","An offline browser offers network settings")
	hit(d,placed(web.download_rect(),web))
	hit(d,placed(network.wifi_rect(),network))
	hit(d,sh.task(2))
	shortcut(KEY_L)
	type_text("lunaris.com/server")
	enter()
	check(web.history[web.cursor]=="lunaris.com/server","Resolve typed address")
	hit(d,placed(web.nav_rect(0),web))
	check(web.history[web.cursor]==web.HOME,"Browser back")
	hit(d,placed(web.tools_rect(),web))
	check(web.history[web.cursor]==web.PULS,"Open Puls website from download center")
	hit(d,placed(web.download_rect(),web))
	sh.tick(3)
	shortcut(KEY_J)
	check(f.selected.get("kind")=="installer","Downloaded package in Downloads")
	enter()
	var setup = sh.windows[sh.current]
	hit(d,placed(setup.install_rect(),setup))
	approve(d)
	sh.tick(3)
	var usb_id = sh.apps.find("Puls USB")
	check(usb_id>=0 and usb_id in sh.shortcuts and sh.current==usb_id,"Install and launch Puls USB")
	hit(d,sh.task(2))
	hit(d,placed(web.nav_rect(3),web))
	hit(d,placed(web.site_rect(2),web))
	check(not web.session.job,"Product page before download")
	hit(d,placed(web.download_rect(),web))
	sh.tick(web.session.job.duration+1.0)
	hit(d,placed(web.downloads_rect(),web))
	var iso = f.selected
	check(sh.current==file_id and iso.get("image")=="fen_srv" and f.directory.name=="Pobrane","Find downloaded ISO")
	shortcut(KEY_X)
	hit(d,placed(f.place_rect(3),f))
	shortcut(KEY_V)
	check(is_same(f.selected,iso) and is_same(Files.locate(pc,iso).parent,docs),"Move ISO to Documents")
	shortcut(KEY_C)
	hit(d,placed(f.place_rect(6),f))
	shortcut(KEY_V)
	var stick = pc.medium("usb3")
	check(sh.copying and not stick.root.items,"Large copy waits before committing")
	sh.tick(30)
	check(f.selected==iso and not is_same(iso,f.selected) and not Media.boot_usb(pc),"Ordinary copy does not make USB bootable")
	enter()
	var u = sh.windows[usb_id]
	hit(d,placed(u.start_rect(),u))
	check(not u.session.confirm,"Never erase source medium")
	hit(d,placed(u.pick_rect(),u))
	hit(d,placed(u.place_rect(3),u))
	hit(d,placed(u.item_rect(1),u))
	hit(d,placed(u.action_rect(),u))
	check(not u.picking and is_same(u.session.source_file,iso),"Select moved ISO with file picker")
	hit(d,placed(u.start_rect(),u))
	hit(d,placed(u.row_rect(1),u))
	approve(d)
	check(u.session.job.get("kind")=="burn","Confirm writing USB")
	hit(d,sh.task(file_id))
	hit(d,placed(f.place_rect(3),f))
	hit(d,placed(f.item_rect(1),f))
	root.push_input(key_event(KEY_DELETE))
	enter()
	sh.tick(5.0)
	check(not u.session.job and not Media.boot_usb(pc) and stick.root.items.size()==1,"Losing the source cancels write without erasing USB")
	hit(d,sh.task(2))
	hit(d,placed(web.download_rect(),web))
	sh.tick(web.session.job.duration+1.0)
	shortcut(KEY_J)
	enter()
	check(sh.current==usb_id and is_same(u.session.source_file,web.session.recent_download),"Open ISO directly in writer")
	hit(d,placed(u.start_rect(),u))
	hit(d,placed(u.row_rect(1),u))
	approve(d)
	sh.tick(5.0)
	check(Media.boot_usb(pc)=="usb3" and not Files.named(stick.root,iso.name),"Write a bootable stick")
	Files.remove(pc,Files.named(stick.root,"EFI"))
	check(not Media.boot_usb(pc),"Missing bootloader prevents startup")
	field.session.close()
	pc.press_power()
	await create_timer(0.5).timeout
	print("Files, browser and USB failures = ",failures)
	await game.shutdown(failures)
