extends "res://tests/render_check.gd"

func run():
	var a = machine("fen_srv","srv-01")
	var d = a.desktop
	d.set_devices(true,true)
	var disk = a.startup.disk
	Accounts.add(disk,"ola","ola-123",false)
	share_folder(a,Files.named(disk.root,"Dokumenty"),1)
	d.shell.launch(d.shell.apps.find("Konsola"))
	send_password(d,"services.msc")
	var w = d.shell.windows[d.shell.current]
	check(w.app=="MMC","Launch management console")
	button(d,w,w.action_rect(2))
	approve(d)
	for s in w.Tools.Snap:
		w.open_page(s)
		await shot(d,s.get_slice(".",0))
	d.shell.hide_app(w.id,true)
	disk.config.puls = true
	d.shell.tick(1.0)
	d.shell.toggle_menu()
	await shot(d,"menu")
	send_password(d,"devmgmt.msc")
	check(d.shell.windows[d.shell.current].section=="devmgmt.msc","Menu start")
	var pc = machine("fen","biuro")
	pc.desktop.shell.open_msc("services.msc")
	await shot(pc.desktop,"light")
	pc.queue_free()
	a.queue_free()
	await process_frame
	print("MSC previews failures = ",failures)
	quit(failures)
