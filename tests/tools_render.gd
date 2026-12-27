extends "res://tests/render_check.gd"

func run():
	var a = machine("fen","biuro")
	var d = a.desktop
	d.set_devices(true,true)
	var sh = d.shell
	sh.launch(4)
	var w = sh.windows[4]
	button(d,w,w.settings_tab(5))
	await shot(d,"devices")
	button(d,w,w.device_button(0))
	var p = w.printers
	button(d,w,p.discover_rect(0))
	await shot(d,"discovery")
	button(d,w,p.install_rect())
	approve(d)
	button(d,w,p.option(1))
	await shot(d,"printers")
	sh.open_devices("devmgmt.msc")
	await shot(d,"manager")
	sh.open_devices("diskmgmt.msc")
	var m = sh.windows[sh.current]
	m._select(0)
	button(d,m,m.action_rect(1))
	await shot(d,"wizard")
	sh.launch(2)
	sh.launch(sh.apps.find("Zadania"))
	var t = sh.windows[sh.current]
	await shot(d,"tasks")
	button(d,t,t.tab_rect(1))
	for i in 12:
		sh.tick(0.6)
	await shot(d,"graph")
	var pc = machine("luna","linux")
	pc.desktop.shell.open_devices("diskmgmt.msc")
	await shot(pc.desktop,"linux")
	pc.queue_free()
	a.queue_free()
	await process_frame
	print("System tools previews failures = ",failures)
	quit(failures)
