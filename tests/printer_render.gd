extends "res://tests/printer_test.gd"

func shot(label: String, eye: Vector3, target: Vector3):
	player.global_position = eye-Vector3.UP*player.cam.position.y
	player.cam.look_at(target)
	await process_frame
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	if img.get_width()>1080:
		img.resize(1080,roundi(1080.0*img.get_height()/img.get_width()))
	var data := Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.9))
	for off in range(0,data.length(),5000):
		print("RENDER_"+label+" "+data.substr(off,5000))

func run():
	await start_office()
	var hud = game.hud_hint.get_parent().get_parent()
	hud.hide()
	var disk = pc.startup.disk
	if not pc.desktop.shell:
		pc.desktop.auth.hide()
		pc.desktop.start_session(disk.config.admin)
	await shot("office",Vector3(0,1.58,-4.75),Vector3(0.12,0.87,-7.2))
	for p in [mono,color_unit]:
		var suffix = "color" if p.large else "mono"
		var pos = p.global_position
		pair("patch7",jack(pc,"RJ45"),jack(p,"RJ45"))
		pair("cord_pc",outlet,jack(p,"C14"))
		p.load_item("paper_a4")
		for code in p.levels:
			p.load_item(p.cartridge(code))
		Print.install(disk,p.ip)
		var printer = Print.find(disk,p.ip)
		Print.enqueue(disk,printer,"odbior.txt","BIURO   /   DZIAŁ IT\n\nProtokół odbioru sprzętu\n\nStanowisko 04   •   Łódź\n\nMonitor 27 cali                 2 szt.\nMysz bezprzewodowa      1 szt.\nKlawiatura USB                  1 szt.\nDrukarka   /   "+p.device_type+"\n\nUżytkownik sprawdził działanie urządzeń.\n\n\nPodpis   _______________________")
		Print.tick(pc,5)
		p._process(2)
		if p.large:
			p.from_tray()
			p.insert_original({"text":"Wykaz urządzeń","title":"Wykaz","channels":"C","number":2,"pages":3})
			p.insert_original({"text":"Podpis odbiorcy","title":"Podpis","channels":"K","number":3,"pages":3})
			p.levels.C = 157
			p.levels.M = 64
			p.levels.Y = 10
			p.levels.K = 106
			p.start_scan(pc)
			p._scan_step(6.1)
			p.start_scan()
			p._scan_step(0.65)
			await shot(suffix,pos+Vector3(0.45,1.68,0.59),pos+Vector3(0,1.09,0))
			p._scan_step(2.0)
			p._process(2.0)
			player.input_locked = false
			p.secondary_action()
			await shot("panel",pos+Vector3(0.74,1.47,1.05),pos+Vector3(0,0.66,0))
			p.panel.close()
			var desk = pc.desktop
			var file = Print.Media.Files.named(Print.Media.Files.named(disk.root,"Dokumenty"),"Skan.pdf")
			if file:
				var output := FileAccess.open(OS.get_environment("RUNNER_TEMP")+"/Vela.pdf",FileAccess.WRITE)
				output.store_buffer(file.data)
				output.close()
				desk.shell.open_pdf(file)
				desk.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				desk.shell.open_msc("wf.msc")
				var w = desk.shell.windows[desk.shell.current]
				var console = w.firewall
				for tag in ["overview","rules","wizard","apps","properties","settings"]:
					if tag=="rules":
						console.open(1)
					if tag=="wizard":
						console.editor.open(console.entries[0])
					if tag=="apps":
						console.open(3)
					if tag=="properties":
						console.open()
						console.profile = 1
					if tag=="settings":
						desk.shell.launch(4)
					await process_frame
					await RenderingServer.frame_post_draw
					var img = desk.get_texture().get_image()
					var data := Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.9))
					for off in range(0,data.length(),5000):
						print("RENDER_"+tag+" "+data.substr(off,5000))
			player.input_locked = true
			hud.hide()
		else:
			await shot(suffix,pos+Vector3(-0.31,0.48,0.64),pos+Vector3(0,0.108,0.077))
			await shot("paper",pos+Vector3(0,0.376,0.388),pos+Vector3(0,0.135,0.326))
			p.interact(player)
			await shot("reader",pos+Vector3(0,0.49,0.64),pos)
			p.reader.close()
			player.input_locked = true
			hud.hide()
			field.open(p)
			for i in 5:
				await process_frame
			await shot("ports",pos+Vector3(0,0.49,0.64),pos)
			field.view.close()
			player.input_locked = true
			hud.hide()
		unplug(jack(p,"RJ45"))
		unplug(jack(p,"C14"))
	print("Printer previews failures = ",failures)
	await game.shutdown(1 if failures else 0)
