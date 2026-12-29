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

func desktop_shot(desk,tag):
	desk.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await process_frame
	await RenderingServer.frame_post_draw
	var data := Marshalls.raw_to_base64(desk.get_texture().get_image().save_jpg_to_buffer(0.9))
	for off in range(0,data.length(),5000):
		print("RENDER_"+tag+" "+data.substr(off,5000))

func installed_view(machine,key):
	var desk = machine.desktop
	var sh = desk.shell
	sh.launch(2)
	var web = sh.windows[2]
	web.show_office(key)
	if key!="excel":
		await desktop_shot(desk,"download-"+key)
	var pkg = Print.Media.Files.download(machine.startup.disk,key)
	sh.open_package(pkg)
	if key=="word":
		await desktop_shot(desk,"installer")
	desk.system.install_package(pkg,false,true)
	sh.tick(4)
	check(sh.apps[sh.current]==sh.Software.PRODUCTS[key].name,"Installed "+key)
	if key!="onlyoffice":
		var w = sh.windows[sh.current]
		await desktop_shot(desk,"activate-"+key)
		sh.office_clipboard = sh.Software.product_key(w.session.config,key)
		w.license_action(1)
		w.license_action(2)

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
				var sh = desk.shell
				pc.set_meta("internet",true)
				Print.Media.Accounts.add(disk,"ola","Test-Office7",false)
				Print.Media.Accounts.add(disk,"jan","Test-Office8",false)
				Print.Media.Accounts.membership(disk,disk.users.ola,Print.Media.Accounts.REMOTE_GROUP,true)
				sh.Session.MSC.remote_setting(pc,true)
				sh.launch(4)
				sh.windows[4].select_tab(7)
				await desktop_shot(desk,"remote")
				sh.open_msc("secpol.msc")
				await desktop_shot(desk,"security")
				sh.open_msc("gpedit.msc")
				await desktop_shot(desk,"group")
				sh.launch(2)
				sh.windows[2].show_office("onlyoffice")
				await desktop_shot(desk,"suite-exe")
				for tag in ["word","excel"]:
					await installed_view(pc,tag)
					var w = sh.windows[sh.current]
					if tag=="word":
						w.insert_text("Raport z przeglądu stanowisk\nBiuro w Łodzi    /    Zespół IT\n\nPodsumowanie\nSprawdzono cztery stanowiska i wymieniono dwa monitory. Wszystkie komputery mają dostęp do drukarki oraz udziału sieciowego.\n\nNastępny przegląd zaplanowano na maj.")
						w.blocks[0].merge({"pt":21,"bold":true,"color":1},true)
						w.blocks[1].italic = true
						w.blocks[3].merge({"pt":15,"bold":true,"color":1},true)
						w.cursor = Vector2i.ZERO
						w.save_as()
						w.filename = "Przegląd"
					else:
						var entries = [["Stanowisko","Dział","Monitory","Cena","Wartość"],["PC-01","Finanse","2","850","=C2*D2"],["PC-02","Obsługa","1","920","=C3*D3"],["PC-03","Zarząd","2","1120","=C4*D4"],["PC-04","Logistyka","1","850","=C5*D5"],["Razem","","=SUMA(C2:C5)","","=SUMA(E2:E5)"]]
						for y in entries.size():
							for x in entries[y].size():
								w.grid.cells[w.Grid.cell_id(x,y)] = {"text":entries[y][x],"bold":y in [0,5],"format":1 if x>2 else 0,"fill":2 if y in [0,5] else 0}
						w.cursor = Vector2i(4,5)
						w.save_as()
						w.filename = "Sprzęt"
					w.save(true)
					var saved := FileAccess.open(OS.get_environment("RUNNER_TEMP")+"/Office."+w.kind,FileAccess.WRITE)
					saved.store_buffer(w.file.data)
					saved.close()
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
	var linux_pc = preload("res://scripts/device_factory.gd").make("pc_dt4")
	root.add_child(linux_pc)
	Print.Media.format_disk(linux_pc.medium("nvme"),"luna","linux-01","technik")
	linux_pc.startup = Print.Media.boot(linux_pc)
	linux_pc.video_texture()
	var linux_desk = linux_pc.desktop
	linux_desk.auth.hide()
	linux_desk.start_session("technik")
	linux_pc.set_meta("internet",true)
	await installed_view(linux_pc,"onlyoffice")
	linux_desk.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await process_frame
	await RenderingServer.frame_post_draw
	var linux_data := Marshalls.raw_to_base64(linux_desk.get_texture().get_image().save_jpg_to_buffer(0.9))
	for off in range(0,linux_data.length(),5000):
		print("RENDER_onlyoffice "+linux_data.substr(off,5000))
	linux_pc.queue_free()
	await process_frame
	var roles = preload("res://scripts/server_roles.gd")
	var peers = []
	for n in ["srv-01","biuro"]:
		var unit = preload("res://scripts/device_factory.gd").make("pc_dt4")
		root.add_child(unit)
		peers.append(unit)
		var media = unit.medium("nvme")
		Print.Media.format_disk(media,"fen_srv" if n=="srv-01" else "fen",n,"technik")
		Print.Media.Accounts.set_password(media.users.technik,"test-34")
		unit.install_into("nic","wifi_pcie")
		unit.startup = Print.Media.boot(unit)
		unit.video_texture()
		unit.desktop.auth._close()
		unit.desktop.start_session("technik")
	var target = peers[0]
	var view = peers[1].desktop
	target.startup.disk.config.dhcp = false
	target.startup.disk.config.ip = "192.168.10.13"
	for name in ["rds","dns_service","dhcp_service","directory","web","files"]:
		roles.configure(target,name,roles.option(target.startup.disk,name),"install")
	var remote_shell = target.desktop.shell
	remote_shell.launch(remote_shell.apps.find("Role serwera"))
	remote_shell.windows[remote_shell.current].select_role(2)
	await desktop_shot(target.desktop,"roles")
	view.shell.open_connection("srv-01")
	var rdp = view.shell.client()
	rdp.fields[1] = "technik"
	await desktop_shot(view,"mstsc")
	rdp.fields[2] = "test-34"
	rdp.submit()
	check(rdp.links.has("remote"),"Remote monitor connected")
	await desktop_shot(view,"remote-view")
	rdp.drop("remote")
	target.desktop.auth._close()
	var directory = preload("res://scripts/domain_directory.gd")
	var dc = target.startup.disk
	directory.set_ou(dc,"Firma","")
	directory.set_ou(dc,"Księgowość","Firma")
	directory.create_user(dc,"anna","Demo-01","Księgowość")
	directory.create_user(dc,"tomasz","Demo-02","Firma")
	directory.create_group(dc,"Finanse","Księgowość")
	directory.Accounts.membership(dc,dc.users.anna,"Finanse",true)
	directory.policy(dc,"Ochrona nośników","Firma","@Finanse")
	dc.ad.policies[0].rules.no_usb_write = true
	remote_shell.open_msc("dsa.msc")
	var mmc = remote_shell.windows[remote_shell.current]
	mmc._select(2)
	await desktop_shot(target.desktop,"ad-users")
	mmc._select(0)
	mmc.perform(0)
	await desktop_shot(target.desktop,"ad-form")
	mmc.open_page("gpmc.msc")
	mmc.select_tab(2)
	mmc._select(5)
	await desktop_shot(target.desktop,"ad-gpo")
	dc.ad.policies[0].rules.merge({"wallpaper":3,"drive_Z":"\\\\srv-01\\Finanse","printer_192.168.10.16":"Domyślna"})
	mmc.select_tab(4)
	mmc._select(3)
	await desktop_shot(target.desktop,"ad-resources")
	directory.policy(dc,"Stacje biurowe","","")
	dc.ad.policies[1].rules = {"redirect_docs":"\\\\srv-01\\Dane","redirect_desktop":"\\\\srv-01\\Dane","roaming":"\\\\srv-01\\Profile","deploy_word":"\\\\srv-01\\Programy\\Word-Setup-x64.exe","deploy_excel":"\\\\srv-01\\Programy"}
	mmc.select_tab(0)
	mmc._select(2)
	mmc.select_tab(5)
	mmc._select(4)
	await desktop_shot(target.desktop,"ad-deploy")
	mmc._select(2)
	mmc.perform(0)
	await desktop_shot(target.desktop,"ad-roaming")
	mmc.directory_console.cancel()
	directory.Replica.sync(target)
	var sample_files = preload("res://scripts/virtual_files.gd")
	for pair in [["startup","start.cmd"],["logon","powitanie.cmd"],["logoff","koniec.cmd"],["shutdown","stop.cmd"]]:
		var sample_file = sample_files.text_file(pair[1])
		sample_file.text = "@echo off\necho %DATE% %TIME% %COMPUTERNAME% %USERNAME% %EVENT% >> "+("Wspólne" if pair[0] in ["startup","shutdown"] else "Dokumenty")+"\\sesje.log\n"
		sample_files.put(target,dc.netlogon,sample_file)
		dc.ad.policies[1].rules[pair[0]] = [pair[1]]
	directory.Replica.sync(target)
	mmc.select_tab(6)
	mmc._select(1)
	await desktop_shot(target.desktop,"ad-scripts")
	remote_shell.browse_folder(dc.netlogon)
	await desktop_shot(target.desktop,"ad-netlogon")
	remote_shell.open_msc("dssite.msc")
	var extra = preload("res://scripts/device_factory.gd").make("pc_dt4")
	root.add_child(extra)
	peers.append(extra)
	var system_disk = extra.medium("nvme")
	Print.Media.format_disk(system_disk,"fen_srv","srv-02","technik")
	extra.install_into("nic","wifi_pcie")
	extra.startup = Print.Media.boot(extra)
	extra.video_texture()
	extra.desktop.auth._close()
	extra.desktop.start_session("technik")
	check(directory.Replica.promote(extra,"srv-01","technik","test-34")=="","Promote second DC")
	mmc.open_page("dssite.msc")
	mmc._select(1)
	await desktop_shot(target.desktop,"ad-sites")
	rdp.join_domain(target,dc.realm,dc.users.technik.identity)
	view.sign_out()
	view.auth.domain_login = "anna@biuro.example"
	view.auth.typing_login = false
	view.auth.queue_redraw()
	await desktop_shot(view,"ad-login")
	for node in peers:
		node.queue_free()
	await process_frame
	print("Printer previews failures = ",failures)
	await game.shutdown(1 if failures else 0)
