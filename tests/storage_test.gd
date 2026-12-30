extends "res://tests/shares_test.gd"
const Ops := preload("res://scripts/file_operations.gd")

func chord(shell,code):
	var event = key_event(code)
	event.ctrl_pressed = true
	shell.key(event)

func run():
	var pc = machine("fen","biuro")
	var d = pc.desktop
	var sh = d.shell
	var disk = pc.startup.disk
	check(disk.gb>0 and Files.available_bytes(disk)<disk.gb*1e9,"Factory drive has capacity and OS footprint")
	disk.gb -= 7
	var data = {"gb":7,"partition":2,"fs":"NTFS","label":"Projekty","root":Files.folder("Dane")}
	disk.volumes = [data]
	var folder = Files.folder("Obrazy ISO")
	check(not Files.put(pc,data.root,folder),"Create folder on second partition")
	sh.launch(2)
	var web = sh.windows[2]
	web._visit("fenora.com")
	button(d,web,web.save_rect())
	var picker = web.picker
	check(web.choosing(),"Choose download destination")
	button(d,web,picker.place_rect(0))
	var index = picker.entries().find_custom(func(item):return is_same(item,data.root))
	check(index>=0,"Data drive visible in picker")
	button(d,web,picker.item_rect(index))
	sh.key(key_event(KEY_ENTER))
	button(d,web,picker.item_rect(0))
	sh.key(key_event(KEY_ENTER))
	check(is_same(picker.directory,folder),"Browse subfolder on second drive")
	button(d,web,picker.action_rect())
	sh.tick(web.session.job.duration+1.0)
	check(not web.choosing() and folder.items.size()==1 and Files.available_bytes(data)==1200000000,"Downloaded ISO counted on destination")
	button(d,web,web.downloads_rect())
	var f = sh.windows[sh.current]
	check(is_same(f.directory,folder) and is_same(f.selected,folder.items[0]),"Open actual download location")
	var one = Files.text_file("instrukcja.txt")
	one.text = "Instalacja"
	Files.put(pc,folder,one)
	Files.put(pc,folder,Files.text_file("licencja.txt"))
	button(d,f,f.second_rect())
	var g = sh.windows[sh.SECOND]
	check(g!=f and not g.get_rect().intersects(f.get_rect()),"Independent tiled windows")
	button(d,g,g.place_rect(3))
	var docs = g.directory
	var start = f.position+f.item_rect(0).position+Vector2(7,4)
	var end = f.position+f.item_rect(2).get_center()
	sh.press(start)
	sh.motion(end)
	sh.release_pointer(end)
	check(f.picked().size()==3 and is_same(g.directory,docs),"Marquee across three files")
	sh.press(end,true)
	sh.release_pointer(end)
	check(f.picked().size()==2,"Ctrl toggles one entry")
	sh.press(start)
	sh.release_pointer(start)
	sh.press(end,false,true)
	sh.release_pointer(end)
	check(f.picked().size()==3,"Shift extends range")
	var drop = g.position+g.item_rect(3).get_center()
	sh.press(start)
	sh.motion(drop)
	sh.release_pointer(drop)
	check(sh.copying.get("files",[]).size()==3 and not sh.clipboard,"Drag a batch between panes")
	tap(d,sh.copy_cancel())
	sh.launch(f.id)
	chord(sh,KEY_A)
	chord(sh,KEY_C)
	button(d,g,g.place_rect(3))
	chord(sh,KEY_V)
	check(sh.copying and not Files.named(docs,one.name),"Delayed batch")
	sh.tick(1.0)
	check(sh.copying.elapsed>0 and sh.copying.elapsed<sh.copying.duration,"Time advances with progress")
	tap(d,sh.copy_cancel())
	check(not sh.copying and not Files.named(docs,one.name),"No partial files on cancellation")
	chord(sh,KEY_V)
	sh.tick(10)
	check(Files.named(docs,one.name).text==one.text and docs.items.size()==4 and folder.items.size()==3,"Commit batch after waiting")
	button(d,f,f.item_rect(0))
	chord(sh,KEY_A)
	sh.key(key_event(KEY_DELETE))
	sh.key(key_event(KEY_ENTER))
	check(not folder.items and Ops.bin(pc).size()==3 and Files.available_bytes(data)<1200000000,"Trash retains original bytes")
	sh.show_desktop()
	tap(d,sh.items.tile(sh.items.bin_cell()))
	var bin_view = sh.windows[sh.BIN]
	chord(sh,KEY_A)
	button(d,bin_view,bin_view.bin_button(0))
	check(not Ops.bin(pc) and folder.items.size()==3,"Restore multiple items to original disk")
	sh.hide_app(sh.BIN,true)
	sh.launch(f.id)
	chord(sh,KEY_A)
	sh.key(key_event(KEY_DELETE))
	sh.key(key_event(KEY_ENTER))
	sh.launch(sh.BIN)
	bin_view = sh.windows[sh.BIN]
	button(d,bin_view,bin_view.bin_button(2))
	sh.key(key_event(KEY_ENTER))
	check(not Ops.bin(pc) and Files.available_bytes(data)==7000000000,"Empty bin reclaims bytes")
	sh.launch(2)
	web.show_office("word")
	button(d,web,web.save_rect())
	picker.browse(folder)
	button(d,web,picker.action_rect())
	sh.tick(3)
	check(folder.items[0].package=="word","Alternate installer destination")
	var old = disk.gb
	disk.gb = 18
	sh.open_package(folder.items[0])
	var installer = sh.windows[sh.current].session
	installer.install_package(folder.items[0],false,true)
	check(not installer.job and "miejsca" in installer.message,"Insufficient system disk space blocks install from other drive")
	disk.gb = old
	sh.launch(2)
	web._visit("fenora.com/server")
	web.session.download("fen_srv","",folder)
	disk.volumes.clear()
	sh.tick(6)
	check(folder.items.size()==1 and not web.session.job,"Unavailable target cannot silently redirect a download")
	var linux = machine("luna","stacja")
	var os = linux.startup.disk
	os.gb = 10
	var cli = preload("res://scripts/linux_terminal.gd")
	check("miejsca" in cli.packages(linux,["install","nginx"]) and not os.lunaris.installed,"apt checks disk capacity")
	os.gb = 12
	var before = Files.available_bytes(os)
	cli.packages(linux,["install","nginx"])
	check(Files.available_bytes(os)<before,"Installed package reduces free bytes")
	cli.packages(linux,["remove","nginx"])
	check(Files.available_bytes(os)==before,"Remove package releases capacity")
	var pane = explorer(linux)
	button(linux.desktop,pane,pane.second_rect())
	var second = linux.desktop.shell.windows[100]
	check(second.position.x>=pane.get_rect().end.x,"Lunaris split panes")
	linux.desktop.shell.hide_app(pane.id,true)
	button(linux.desktop,second,second.second_rect())
	check(linux.desktop.shell.apps.find("Pliki") in linux.desktop.shell.windows,"Restore closed first pane")
	linux.desktop.shell.launch(2)
	var browser = linux.desktop.shell.windows[2]
	browser._visit(browser.PULS)
	chord(linux.desktop.shell,KEY_S)
	button(linux.desktop,browser,browser.picker.place_rect(3))
	button(linux.desktop,browser,browser.picker.action_rect())
	linux.desktop.shell.tick(4)
	check(browser.session.recent_download.get("format")=="deb" and Files.named(Files.named(os.root,"Dokumenty"),browser.session.recent_download.name),"Lunaris custom download")
	pc.queue_free()
	linux.queue_free()
	await process_frame
	print("Storage failures = ",failures)
	quit(failures)
