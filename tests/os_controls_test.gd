extends "res://tests/accounts_test.gd"
## godot --headless --script res://tests/os_controls_test.gd
const Rights := Files.Rights

func right(desk,rect: Rect2):
	desk.pointer.position = rect.get_center()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	desk.send(click,true,true,false)
	click.pressed = false
	desk.send(click,true,true,false)

func check_networks(pc,d):
	var sh = d.shell
	var fly = sh.network
	tap(d,sh.tray())
	check(fly.visible and fly.networks.is_empty(),"No radio, no Wi-Fi list")
	check(pc.install_into("usb3","wifi_usb"),"Attach USB Wi-Fi")
	pc.bios_settings.usb3 = false
	check(not Media.has_radio(pc),"Disabled USB adapter port")
	pc.bios_settings.usb3 = true
	pc.bios_settings.radio = false
	check(not Media.has_radio(pc),"Disabled Wi-Fi controller")
	pc.bios_settings.radio = true
	sh.tick(0)
	check(fly.networks.has("Office") and sh.home.net.contains("Wi-Fi"),"Refresh after radio insertion")
	button(d,fly,fly.network_rect(0))
	check(sh.home.net=="" and sh.home.config.ssid=="","Disconnect")
	button(d,fly,fly.network_rect(0))
	var ap = preload("res://scripts/access_point.gd").new()
	root.add_child(ap)
	ap.device_type = "ap_nuvio"
	ap.set_meta("powered",true)
	sh.tick(0)
	check(fly.networks.has("Nuvio Halo"),"Powered AP in list")
	button(d,fly,fly.network_rect(1))
	check(sh.home.config.ssid=="Nuvio Halo" and sh.home.net=="","AP without uplink has no Internet")
	ap.set_meta("internet",true)
	sh.tick(0)
	check(sh.home.net=="Wi-Fi • Nuvio Halo","Restored AP link")
	pc.set_meta("links",{"lan":true})
	check(Media.lan_up(pc),"Active local Ethernet shows LAN even before router")
	pc.set_meta("internet",true)
	sh.tick(0)
	check(sh.home.net=="Ethernet","Ethernet preferred")
	pc.set_meta("internet",false)
	pc.set_meta("links",{})
	ap.set_meta("powered",false)
	sh.tick(0)
	check(not fly.networks.has("Nuvio Halo") and sh.home.net=="","Powered-off AP removed")
	ap.queue_free()
	button(d,fly,fly.network_rect(0))
	pc._slots.usb3.faulty = true
	sh.tick(0)
	check(not fly.networks and not Media.has_radio(pc),"Faulty radio excluded")
	pc._slots.usb3.faulty = false
	pc.take_out("usb3")
	sh.tick(0)
	check(fly.networks.is_empty(),"Remove adapter while panel open")
	right(d,sh.tray())
	check(not fly.visible and sh.context_entries==["Ustawienia sieci"],"Network context menu")
	tap(d,sh.context_item(0))
	check(sh.current==3,"Network settings")
	check(pc.install_into("nic","wifi_pcie") and Media.uplink(pc,sh.home.config).contains("Wi-Fi"),"PCIe Wi-Fi")
	right(d,sh.tray())
	tap(d,sh.context_item(1))
	check(fly.visible and fly.networks.has("Office"),"Wireless list from tray menu")
	fly.toggle()

func check_search(pc,d):
	var sh = d.shell
	d.send(key_event(KEY_F3),true,true,false)
	send_password(d,"nieistniejacy")
	check(sh.menu and sh.results().is_empty(),"Enter ignores empty search")
	tap(d,Rect2(sh.search_box().end-Vector2(36,35),Vector2(20,20)))
	send_password(d,"pLiKi")
	check(sh.current==sh.apps.find("Pliki") and not sh.menu,"Open filtered file manager")
	var f = sh.windows[sh.current]
	var other = preload("res://scripts/device_factory.gd").make("pc_dt4")
	root.add_child(other)
	Media.format_disk(other.medium("nvme"),"luna_srv","storage-01","technik")
	other.startup = Media.boot(other)
	other.install_into("nic","wifi_pcie")
	pc.install_into("usb3","wifi_usb")
	button(d,f,f.place_rect(f.places().size()-1))
	check(f.network_view and f.entries().size()==1 and f.entries()[0].name=="storage-01","Wi-Fi discovers a second system on Office")
	other.bios_settings.radio = false
	sh.tick(1.1)
	check(f.entries().is_empty(),"Disconnect removes the host")
	f.up()
	check(not f.network_view,"Back to drives")
	pc.take_out("usb3")
	other.queue_free()
	sh.hide_app(sh.current,true)

func check_pins(d):
	var sh = d.shell
	right(d,sh.task(0))
	tap(d,sh.context_item(2))
	check(not sh.task(0).has_area(),"Unpin closed application")
	sh.launch(0)
	check(sh.task(0).has_area(),"Running task still visible")
	sh.hide_app(0,true)
	check(not sh.task(0).has_area(),"Unpinned task disappears when closed")
	tap(d,sh.start_button())
	right(d,sh.menu_item(0))
	tap(d,sh.context_item(2))
	check(sh.task(0).has_area(),"Pin from menu")
	right(d,sh.task(2))
	tap(d,sh.context_item(2))

func check_formats(pc,d):
	var sh = d.shell
	sh.launch(2)
	var web = sh.windows[2]
	button(d,web,web.tools_rect())
	check(web.selected_format()==("deb" if d.unix else "exe"),"Native download selected")
	button(d,web,web.format_rect(0 if d.unix else 1))
	button(d,web,web.download_rect())
	sh.tick(3)
	var foreign_file = web.session.recent_download
	sh.open_package(foreign_file)
	check(sh.permissions.error!="" and sh.current==2,"Foreign package blocked")
	sh.permissions.close()
	Files.rename_item(pc,foreign_file,"Fake.deb" if d.unix else "Fake.exe")
	check(Rights.package_error(Files.locate(pc,foreign_file))!="","Renaming a package cannot change its format")
	var native_file := Files.download(sh.home.disk,"puls")
	sh.open_package(native_file)
	check(sh.apps[sh.current]=="Instalator","Open native installer")
	sh.hide_app(sh.current,true)
	var run := Files.download(sh.home.disk,"puls","run")
	check(Rights.package_error(Files.locate(pc,run))!="","RUN needs execution permission")
	if d.unix:
		sh.permissions.open(run)
		tap(d,sh.permissions.bit_rect(2))
		tap(d,sh.permissions.save_rect())
		sh.launch(sh.apps.find("Terminal"))
		var terminal = sh.windows[sh.current].session
		terminal._execute("chmod 600 Pobrane/"+run.name)
		check(Rights.package_error(Files.locate(pc,run))!="","chmod removes execution permission")
		terminal._execute("chmod u+x Pobrane/"+run.name)
		sh.open_package(run)
		check(sh.apps[sh.current]=="Instalator","Execute permission enables native RUN")
		sh.hide_app(sh.current,true)
	else:
		sh.permissions.open(native_file)
		tap(d,sh.permissions.bit_rect(2))
		tap(d,sh.permissions.save_rect())
		check(Rights.package_error(Files.locate(pc,native_file))!="","Windows execute ACL enforced")

func check_rights(pc,d):
	var sh = d.shell
	var disk = sh.home.disk
	var shared = disk.shared
	var folder := Files.folder("Praca")
	var text_file := Files.text_file("Dane.txt")
	Files.put(pc,shared,folder)
	Files.put(pc,folder,text_file)
	sh.browse_folder(folder)
	var f = sh.windows[sh.current]
	var dialog = sh.permissions
	right(d,placed_rect(f,f.item_rect(0)))
	button(d,f,f.popup_item(7))
	check(dialog.visible and is_same(dialog.target,text_file),"Properties for selected file")
	tap(d,dialog.bit_rect(1))
	tap(d,dialog.save_rect())
	sh.open_note(text_file)
	check(d.read_only and not d.editor.editable,"Write denied in editor")
	dialog.open(text_file)
	tap(d,dialog.bit_rect(0))
	tap(d,dialog.save_rect())
	check(not d.note and not Files.readable(Files.locate(pc,text_file)),"Revoke read from open editor")
	check(Files.paste(pc,disk.root,folder,false)!="","Cannot copy inaccessible descendants")
	dialog.open(text_file)
	tap(d,dialog.reset_rect())
	tap(d,dialog.save_rect())
	check(Files.readable(Files.locate(pc,text_file)),"Restore defaults")
	var downloads := Files.named(disk.root,"Pobrane")
	dialog.open(downloads)
	tap(d,dialog.bit_rect(1))
	tap(d,dialog.save_rect())
	check(not Files.download(disk,"fen"),"Downloads obey folder write permission")
	dialog.open(folder)
	tap(d,dialog.bit_rect(2))
	tap(d,dialog.save_rect())
	check(not Files.readable(Files.locate(pc,text_file)),"Ancestor search permission enforced")
	dialog.open(folder)
	tap(d,dialog.reset_rect())
	tap(d,dialog.save_rect())
	Accounts.add(disk,"ola","secret",false)
	dialog.open(text_file)
	if d.unix:
		tap(d,dialog.bit_rect(6))
	else:
		tap(d,dialog.arrow(1))
		tap(d,dialog.bit_rect(0))
	tap(d,dialog.save_rect())
	check(Files.readable(Files.locate(pc,text_file)),"Owner retains read")
	logout(d)
	d.send(key_event(KEY_RIGHT),true,true,false)
	sign_in(d,"secret")
	check(not Files.readable(Files.locate(pc,text_file)),"Apply account or other permissions to second login")
	check(d.shell.task(2).has_area(),"Other account has independent pins")
	d.shell.permissions.open(text_file)
	tap(d,d.shell.permissions.save_rect())
	check(d.auth.mode==("denied" if d.unix else "uac"),"Non-owner must elevate to edit rights")
	d.send(key_event(KEY_TAB),true,true,false)
	d.shell.permissions.close()
	logout(d)
	d.send(key_event(KEY_LEFT),true,true,false)
	sign_in(d)
	check(not d.shell.task(2).has_area(),"Pin preference survives sign-out")

func placed_rect(window,r: Rect2) -> Rect2:
	return Rect2(window.position+r.position,r.size)

func run():
	for os in ["fen","luna","fen_srv","luna_srv"]:
		var pc = preload("res://scripts/device_factory.gd").make("pc_dt5")
		root.add_child(pc)
		Media.format_disk(pc.medium("nvme"),os,"pc-test","technik")
		pc.startup = Media.boot(pc)
		pc.video_texture()
		var desk = pc.desktop
		desk.focus(true)
		sign_in(desk)
		if desk.text_mode:
			pc.install_into("usb3","wifi_usb")
			graphical_server(desk)
			pc.take_out("usb3")
		check_networks(pc,desk)
		check_search(pc,desk)
		check_pins(desk)
		check_formats(pc,desk)
		check_rights(pc,desk)
		pc.queue_free()
		await process_frame
	print("OS controls failures = ",failures)
	quit(failures)
