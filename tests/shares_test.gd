extends "res://tests/accounts_test.gd"
## Two independent desktops, talking only over the simulated network.
const Shares := preload("res://scripts/network_shares.gd")
const Factory := preload("res://scripts/device_factory.gd")

func machine(os: String,hostname: String):
	var pc = Factory.make("pc_dt4")
	root.add_child(pc)
	Media.format_disk(pc.medium("nvme"),os,hostname,"technik")
	pc.install_into("nic","wifi_pcie")
	pc.startup = Media.boot(pc)
	pc.video_texture()
	pc.desktop.focus(true)
	sign_in(pc.desktop)
	return pc

func explorer(pc):
	var sh = pc.desktop.shell
	sh.launch(sh.apps.find("Pliki"))
	return sh.windows[sh.current]

func share_folder(pc,folder,level):
	var d = pc.desktop
	var f = null
	if d.shell:
		f = explorer(pc)
		f.browse(pc.startup.disk.root,folder)
	if d.unix:
		if f: check(f.tool_count()==8 and not f.allowed(8),"No graphical Samba publishing")
		if d.shell: d.shell.launch(d.shell.apps.find("Terminal"))
		if not d.system.config.files:
			d.system._execute("sudo apt install samba ufw")
			approve(d)
			d.system._execute("sudo systemctl enable --now smbd")
			approve(d)
			d.system._execute("sudo ufw enable")
			approve(d)
			d.system._execute("sudo ufw allow Samba")
			approve(d)
		d.system._execute('sudo net usershare add Dokumenty ~/Dokumenty "" technik:F,ola:'+("R" if level==1 else "F")+" guest_ok=n")
		approve(d)
		return
	button(d,f,f.tool_rect(8))
	var form = d.shell.sharing
	check(form.visible and form.users.size()>2 and form.users[2].login=="Wszyscy","Open local sharing dialog")
	tap(d,form.arrow(1))
	tap(d,form.level_rect(level))
	tap(d,form.save_rect())
	approve(d)
	check(not form.visible,"Elevated sharing commit")

func visit(pc):
	var f = explorer(pc)
	button(pc.desktop,f,f.place_rect(f.places().size()-1))
	check(f.network_view and f.entries().size()==1,"Discover peer on Office")
	button(pc.desktop,f,f.item_rect(0))
	return f

func scenario(server_os,client_os):
	var server = machine(server_os,"archiwum")
	var client = machine(client_os,"biuro")
	var disk = server.startup.disk
	var local = client.startup.disk
	var d = client.desktop
	var sh = d.shell
	var link = sh.shares
	var form = sh.sharing
	var folder = Files.named(disk.root,"Dokumenty")
	var memo = folder.items[0]
	memo.text = "shared"
	var sub = Files.folder("Dział")
	Files.put(server,folder,sub)
	Accounts.add(disk,"ola","ola-123",false)
	Accounts.add(local,"ola","wrong",false)
	var ola = disk.users.ola
	var f = visit(client)
	check(sh.permissions.visible and not form.visible,"No service before publishing")
	sh.permissions.close()
	share_folder(server,folder,1)
	check(disk.config.files and disk.config.firewall and disk.config.smb_rule,"Publish with scoped firewall exception")
	var share = disk.shares[0]
	var secret = Files.named(disk.root,"Obrazy")
	check(Shares.publish(server,secret,share.name,share.grants,true)!="","Duplicate name rejected")
	Shares.publish(server,secret,"Prywatne",{disk.users.technik.identity:2},true)
	local.config.dhcp = false
	local.config.ip = "10.0.0.21"
	check(link.authenticate(server,"ola","ola-123")!="" and not link.boot,"Mismatched subnets block local SMB")
	local.config.dhcp = true
	visit(client)
	check(form.visible and form.peer_id==server.get_instance_id(),"Open sign-in form")
	send_password(d,"ola")
	send_password(d,"wrong")
	check(form.visible and form.error!="" and form.password=="" and not link.boot,"Reject local password")
	send_password(d,"ola-123")
	check(not form.visible and f.exports_view and f.entries().size()==1,"Only explicitly granted shares")
	check(disk.config.admin=="technik" and local.config.admin=="technik","SMB does not switch the interactive profile")
	button(d,f,f.item_rect(0))
	check(f.mounted and is_same(f.directory,folder) and not f.allowed(7) and not f.allowed(8),"No re-sharing or remote ACL changes")
	if Accounts.is_unix(disk):
		sub.mode = 0b111000000
	else:
		sub.acl = {ola.identity:0}
	check(not Files.readable(Files.locate(client,sub)),"Share grant cannot override a private subfolder")
	sub.erase("mode")
	sub.erase("acl")
	check(not Files.locate(client,secret) and not Files.locate(client,disk.root),"No access outside the selected share")
	check(Files.put(client,sub,Files.folder("bad"))!="" and Files.remove(client,memo)!="","Read-only share blocks nested writes and deletion")
	f.browse(sub)
	f.up()
	check(is_same(f.directory,folder),"Navigate within export")
	f.up()
	check(f.exports_view and not f.directory,"Parent cannot escape to server home")
	button(d,f,f.item_rect(0))
	f.selected = memo
	f.open_item()
	check(d.editor.text=="shared" and d.read_only,"Open read-only remote text")
	f.tool(2)
	f.browse(local.root)
	f.tool(4)
	check(Files.named(local.root,memo.name).get("text")=="shared","Copy to local disk")
	share_folder(server,folder,2)
	var info = Files.locate(client,folder)
	if Accounts.is_unix(disk):
		check(not Files.writable(info),"POSIX mode restricts a write grant")
		folder.mode = 0b111111111
		memo.mode = 0b110110110
	else:
		folder.acl = {ola.identity:5}
		check(not Files.writable(Files.locate(client,folder)),"Windows ACL restricts a write grant")
		folder.acl.clear()
	sh.tick(1)
	check(not d.read_only,"Rights refresh on an already-open document")
	d.editor.text = "zmiana"
	d._save_note()
	check(memo.text=="zmiana","Network editor saves the original")
	var upload = Files.text_file("wykaz.txt")
	Files.put(client,local.root,upload)
	check(Files.paste(client,folder,upload,false)=="","Upload to write-enabled share")
	var copy = Files.named(folder,upload.name)
	check(copy.get("owner")==ola.identity,"Remote user owns uploads")
	check(Files.rename_item(client,copy,"nowy.txt")=="" and Files.remove(client,copy)=="","Rename and remove through SMB")
	check(Files.remove(client,folder)!="","Share root protected")
	server.desktop.sign_out()
	sign_in(server.desktop)
	Accounts.switch_profile(disk,"ola")
	check(Files.readable(Files.locate(client,memo)),"Exports survive an active profile switch")
	Accounts.switch_profile(disk,"technik")
	server.desktop.sign_out()
	check(Files.readable(Files.locate(client,memo)),"Sharing independent of host session")
	share.grants.erase(ola.identity)
	sh.tick(1)
	check(not d.note and not Files.locate(client,memo) and not link.accessible(),"Revocation closes the open document")
	share.grants[ola.identity] = 2
	check(link.enter(share),"Restore grant")
	disk.config.smb_rule = false
	check(not Files.locate(client,memo) and not link.boot,"Firewall blocks a live connection")
	disk.config.smb_rule = true
	check(link.authenticate(server,"ola","ola-123")=="" and link.enter(share),"Reconnect")
	server.bios_settings.radio = false
	check(not Files.locate(client,memo) and not link.boot,"Lost radio cuts access")
	server.bios_settings.radio = true
	link.authenticate(server,"ola","ola-123")
	Accounts.set_password(ola,"changed")
	check(not link.valid(),"Password reset expires session")
	link.authenticate(server,"ola","changed")
	Accounts.remove(disk,ola)
	Accounts.add(disk,"ola","changed",false)
	check(not link.valid() and link.authenticate(server,"ola","changed")=="" and not link.accessible(),"New account with identical login gets no grants")
	link.authenticate(server,"technik","test-34")
	visit(client)
	button(d,f,f.disconnect_rect())
	check(not link.boot and not f.exports_view,"Disconnect explicitly")
	link.authenticate(server,"technik","test-34")
	link.enter(share)
	Shares.unpublish(disk,folder)
	check(not Files.locate(client,memo) and Files.locate(server,memo),"Stop sharing without deleting files")
	client.queue_free()
	server.queue_free()
	await process_frame

func run():
	for os in Media.IMAGES:
		await scenario(os,"fen" if os.begins_with("luna") else "luna")
	print("Network shares failures = ",failures)
	quit(failures)
