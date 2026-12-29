extends "res://tests/shares_test.gd"
## Multi-host SMB and firmware regression scenarios on virtual machines.

func navigate_to(d,value):
	var event = key_event(KEY_L)
	event.ctrl_pressed = true
	d.send(event,true,true,false)
	send_password(d,value)

func connections(os):
	var a = machine("fen_srv","nas-a")
	var b = machine("luna_srv","nas-b")
	var pc = machine(os,"biuro")
	var d = pc.desktop
	var disk = a.startup.disk
	var linux_disk = b.startup.disk
	var docs = Files.named(disk.root,"Dokumenty")
	var copies = Files.named(linux_disk.root,"Dokumenty")
	Accounts.add(disk,"ola","ola-123",false)
	Accounts.add(linux_disk,"jan","jan-123",false)
	check(Shares.publish(a,docs,"Dzial",{"@Wszyscy":1,"@Administratorzy":2},true)=="","Windows group grant")
	check(b.desktop.tty!=null,"SMB from console server")
	for line in ["sudo apt install samba ufw","sudo groupadd projekty","sudo usermod -aG projekty jan","sudo chgrp projekty ~/Dokumenty","sudo chmod 770 ~/Dokumenty","sudo systemctl enable --now smbd","sudo ufw allow Samba",'sudo net usershare add Kopie ~/Dokumenty "" @projekty:F guest_ok=n']:
		b.desktop.system._execute(line)
		approve(b.desktop)
	check(copies.get("file_group")=="projekty" and linux_disk.shares.size()==1,"POSIX group and Samba share")
	var f = explorer(pc)
	var smb = d.shell.shares
	navigate_to(d,"//nas-a/Dzial")
	send_password(d,"ola")
	send_password(d,"ola-123")
	check(f.mounted and is_same(f.directory,docs),"UNC login opens the requested folder")
	button(d,f,f.map_rect())
	f.selected = docs.items[0]
	f.tool(2)
	navigate_to(d,"smb://nas-b/Kopie")
	send_password(d,"jan")
	send_password(d,"jan-123")
	check(is_same(f.directory,copies) and smb.sessions.size()==2,"Two independent remote logins")
	f.tool(4)
	check(copies.items.size()==2,"Copy a file between active hosts")
	button(d,f,f.map_rect())
	f.browse({})
	check(smb.maps.size()==2 and f.entries().has(smb.maps[0]),"Mapped volumes in Computer")
	check(smb.maps[0].name==("/mnt/net1" if d.unix else "Z:"),"Native mount name")
	d.sign_out()
	pc.startup = Media.boot(pc)
	sign_in(d)
	smb = d.shell.shares
	f = explorer(pc)
	check(smb.sessions.size()==2 and smb.maps.all(func(m): return m.online),"Automatic restoration at sign-in")
	navigate_to(d,smb.maps[0].name+"/")
	check(is_same(f.directory,docs),"Navigate by mapped drive")
	button(d,f,f.disconnect_rect())
	d.shell.tick(1.0)
	check(smb.sessions.size()==1 and smb.maps[1].online and not smb.maps[0].online,"Disconnect one server only")
	f.open_drive(smb.maps[0])
	check(is_same(f.directory,docs),"Manual reconnect")
	linux_disk.config.files = false
	d.shell.tick(1.0)
	check(smb.maps[0].online and not smb.maps[1].online,"Unavailable drive stays mapped")
	linux_disk.config.files = true
	d.shell.tick(1.0)
	check(smb.maps[1].online,"Restore service")
	Accounts.set_password(disk.users.ola,"zmiana")
	d.shell.tick(1.0)
	check(not smb.maps[0].online and smb.maps[1].online,"Password change revokes only the affected ticket")
	Accounts.membership(linux_disk,linux_disk.users.jan,"projekty",false)
	d.shell.tick(1.0)
	check(not smb.maps[1].online,"Group removal immediately revokes access")
	smb.unmount(smb.maps[0])
	check(smb.maps.size()==1,"Remove a single mapping")
	for machine_node in [a,b,pc]:
		machine_node.queue_free()
	await process_frame

func password_input(view,value):
	for c in value:
		view.handle(KEY_A,c.unicode_at(0))
	view.handle(KEY_ENTER)

func firmware_lock():
	var unit = Factory.make("pc_dt4")
	root.add_child(unit)
	var firmware = preload("res://scripts/bios.gd")
	var view = firmware.new()
	unit.add_child(view)
	view.enter()
	view.page = view.tabs.find("Ochrona")
	view.refresh()
	view.handle(KEY_ENTER)
	password_input(view,"demo")
	password_input(view,"demo")
	check(view.draft.has("lock") and not unit.bios_settings.has("lock"),"Staged password")
	unit.bios_settings = view.draft.duplicate()
	view.free()
	view = firmware.new()
	unit.add_child(view)
	view.enter()
	view.handle(KEY_F10)
	password_input(view,"wrong")
	check(view.password_step=="unlock" and not view.dialog,"Locked BIOS ignores shortcuts")
	password_input(view,"demo")
	view.handle(KEY_F9)
	view.handle(KEY_ENTER)
	check(not view.password_step and view.draft.has("lock"),"Defaults preserve password")
	view.page = view.tabs.find("Ochrona")
	view.row = 1
	view.refresh()
	view.handle(KEY_ENTER)
	password_input(view,"demo")
	check(not view.draft.has("lock"),"Remove after verifying password")
	unit.queue_free()

func run():
	for os in ["fen","luna"]:
		await connections(os)
	firmware_lock()
	await process_frame
	print("SMB connections and firmware failures = ",failures)
	quit(failures)
