extends "res://tests/shares_test.gd"
## Exercise the same keyboard, mouse and authorization paths as the player.
const Printers := preload("res://scripts/printers.gd")
const Tools := preload("res://scripts/msc.gd")

func exercise_tools(os):
	var pc = machine(os,"test-01")
	var d = pc.desktop
	var sh = d.shell
	var disk = pc.startup.disk
	# This fixture supplies two live neighbours. printer_test exercises actual leads.
	var ids := []
	for copier in [false,true]:
		var unit = preload("res://scripts/office_printer.gd").place(pc,Vector3.ZERO,copier)
		unit.load_item("paper_a4")
		unit.load_item(unit.cartridge())
		unit.set_meta("powered",true)
		unit.set_meta("links",{"lan":true})
		ids.append(unit.get_instance_id())
	pc.set_meta("links",{"lan":true})
	pc.set_meta("lan_neighbors",ids)
	var w = settings(d)
	button(d,w,w.settings_tab(5))
	button(d,w,w.device_button(0))
	var p = w.printers
	check(p.visible and Printers.discover(pc).size()==2,"Discover office printers")
	button(d,w,p.discover_rect(0))
	button(d,w,p.install_rect())
	check(d.auth.visible and not disk.printers,"Installation requires authorization")
	approve(d)
	check(disk.printers.size()==1,"Install printer")
	if not disk.printers:
		pc.queue_free()
		return
	var printer = disk.printers[0]
	var browser = explorer(pc)
	browser.show_network()
	for entry in browser.nearby:
		if entry.has("printer_id") and entry.info==printer.ip:
			browser.selected = entry
			browser.open_item()
			break
	check(sh.current==4 and not p.adding and p.current_ip==printer.ip and not sh.sharing.visible,"Network opens printer instead of SMB")
	check(Printers.problem(disk,printer.ip)!="" and Printers.problem(disk,"300.0.0.1")!="","Reject duplicate or invalid addresses")
	button(d,w,p.add_rect())
	send_password(d,"192.168.10.99")
	approve(d)
	check(disk.printers.size()==2 and not Printers.reachable(pc,p.current_ip),"Manual installation can be offline")
	button(d,w,p.row(0))
	button(d,w,p.option(0))
	check(disk.users.technik.get("printer","")==printer.ip,"Choose default by account")
	button(d,w,p.option(2))
	approve(d)
	button(d,w,p.option(1))
	sh.tick(7)
	check(printer.paused and printer.queue.size()==1 and Printers.remove(disk,printer.ip)!="","Paused queue retains jobs")
	button(d,w,p.cancel_rect(0))
	check(not printer.queue,"Cancel own job")
	button(d,w,p.option(2))
	approve(d)
	sh.launch(0)
	d.editor.text = "Raport"
	var print_key = key_event(KEY_P)
	print_key.ctrl_pressed = true
	d.send(print_key,true,true,false)
	check(sh.printing.visible and not printer.queue,"Editor opens print options")
	d.send(key_event(KEY_ENTER),true,true,false)
	pc.bios_settings.lan = false
	sh.tick(7)
	check(sh.current==4 and printer.queue.size()==1 and not printer.pages,"Offline printing waits for connection")
	pc.bios_settings.lan = true
	sh.tick(7)
	check(printer.pages==1 and not printer.queue,"Spooler completes pending job after reconnection")
	button(d,w,p.back_rect())
	button(d,w,w.device_button(1))
	var m = sh.windows[sh.current]
	check(m.get("section")=="devmgmt.msc","Open devices from Settings")
	if m.get("section")!="devmgmt.msc":
		pc.queue_free()
		return
	check(m.entries.any(func(row): return row.key=="printer_"+printer.ip),"Printer in device manager")
	sh.launch(4)
	button(d,w,w.device_button(2))
	check(m.section=="diskmgmt.msc","Open disks from Settings")
	var docs = Files.named(disk.root,"Dokumenty")
	var initial = Tools.volume_size(pc,"nvme",disk)
	m._select(0)
	button(d,m,m.action_rect(1))
	var v = m.wizard
	send_password(d,"99999")
	check(v.visible and not d.auth.visible and not disk.get("volumes",[]),"Reject oversized volume")
	button(d,m,v.input_rect(0))
	send_password(d,"64")
	approve(d)
	check(disk.get("volumes",[]).size()==1 and disk.gb==initial-64 and is_same(Files.named(disk.root,"Dokumenty"),docs),"Shrink system volume in place")
	if disk.get("volumes",[]):
		var data = disk.volumes[0]
		check(data.gb==64 and data.fs==("ext4" if d.unix else "NTFS"),"Native filesystem")
		check(Files.put(pc,data.root,Files.text_file("plan.txt"))=="","New volume is writable")
		var source = {"medium":disk,"slot":"nvme","volume":data}
		check(Tools.split_volume(pc,source,64,"Bad","exFAT")!="","Protect existing data")
		check(Tools.split_volume(pc,source,8,"Archiwum","exFAT")=="" and data.gb==56 and Files.named(data.root,"plan.txt"),"Split a data volume")
		check(Tools.split_volume(pc,source,8,"Test","exFAT")=="" and Tools.max_volume(pc,source)==0,"Limit partitions")
	sh.launch(2)
	sh.hide_app(2)
	var hotkey = key_event(KEY_ESCAPE)
	hotkey.ctrl_pressed = true
	hotkey.shift_pressed = true
	d.send(hotkey,true,true,false)
	check(sh.current==sh.apps.find("Zadania"),"Task manager shortcut")
	if sh.current==sh.apps.find("Zadania"):
		var t = sh.windows[sh.current]
		var i = t.processes.find_custom(func(row): return row.index==2)
		check(i>=0 and t.processes[i].state=="W tle","Find minimized app")
		button(d,t,t.line_rect(i))
		button(d,t,t.action_rect(1))
		check(2 in sh.order and t.confirm_id==2,"Confirm before ending")
		button(d,t,t.action_rect(1))
		check(2 not in sh.order and not sh.windows.has(2),"End chosen process")
		button(d,t,t.tab_rect(1))
		sh.tick(0.6)
		check(t.stats and t.installed>0 and t.cpu_history.size()>=2,"Resource sampling")
	pc.queue_free()
	await process_frame

func run():
	for os in ["fen","luna"]:
		await exercise_tools(os)
	print("System tools failures = ",failures)
	quit(failures)
