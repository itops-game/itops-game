extends "res://tests/shares_test.gd"
const Roles := preload("res://scripts/server_roles.gd")

func launch(d,mode,target,user,password):
	d.shell.open_connection()
	var client = d.shell.client()
	button(d,client,client.tab_rect(mode))
	send_password(d,target)
	send_password(d,user)
	send_password(d,password)
	return client

func run():
	var pc = machine("fen","biuro")
	var srv = machine("fen_srv","host")
	var d = pc.desktop
	var remote = srv.desktop
	var sh = remote.shell
	var disk = srv.startup.disk
	var cfg = disk.config
	cfg.dhcp = false
	cfg.ip = "192.168.10.13"
	sh.launch(sh.apps.find("Role serwera"))
	var manager = sh.windows[sh.current]
	button(remote,manager,manager.top_tool(0))
	send_password(remote,"srv-01")
	approve(remote)
	check(cfg.host=="srv-01","Rename via manager")
	sh.launch(manager.id)
	for k in Roles.CATALOG:
		button(remote,manager,manager.nav(Roles.CATALOG.keys().find(k)))
		button(remote,manager,manager.action(0))
		button(remote,manager,manager.action(0))
		approve(remote)
		check(cfg.get(k,false) and k in disk.installed_roles,"Install "+k)
	check(Roles.Net.address(pc)=="192.168.10.100","Automatic DHCP lease")
	check(Roles.renew(pc)=="192.168.10.100","DHCP address from server scope")
	check(Roles.resolve(pc,"srv-01.biuro.example")==srv,"Directory and DNS")
	check(Roles.site(pc,"intranet.example").get("name")=="srv-01","Published HTTP page")
	var w = launch(d,0,"srv-01","technik","bad")
	check(not w.links and not w.fields[2],"Reject password and clear secret")
	Accounts.add(disk,"ola","ola-123",false)
	w = launch(d,0,cfg.ip,"ola","ola-123")
	check(not w.links,"Deny unprivileged user")
	w = launch(d,0,"SRV-01","biuro\\technik","test-34")
	check(w.links.has("remote") and remote.controller_id,"Connect to server by hostname")
	if w.links.has("remote"):
		var point = w.position+w.screen().position+sh.task(0).get_center()/Vector2(1280,720)*w.screen().size
		tap(d,Rect2(point-Vector2.ONE,Vector2(2,2)))
		check(sh.current==0,"Click remote taskbar")
		send_password(d,"Notatka")
		await process_frame
		check(remote.editor.text.contains("Notatka") and not d.editor.text.contains("Notatka"),"Keyboard routed to remote editor")
		button(d,w,w.leave_rect())
		check(remote.auth.visible and not remote.controller_id,"Lock remote console on disconnect")
	Accounts.membership(disk,disk.users.ola,Accounts.REMOTE_GROUP,true)
	w = launch(d,0,cfg.ip,"ola","ola-123")
	check(w.links.has("remote") and cfg.admin=="ola","Connect by IPv4 with authorised account")
	Accounts.membership(disk,disk.users.ola,Accounts.REMOTE_GROUP,false)
	w._process(0.5)
	check(not w.links.has("remote"),"Revoking rights disconnects")
	for mode in [1,2,3]:
		w = launch(d,mode,"srv-01","technik","test-34")
		var kind = w.TYPES[mode]
		check(w.links.has(kind),"Connect to "+kind)
		if mode>1 and w.links.has(kind):
			var root_dir = w.volume(kind).root
			check(Files.put(pc,root_dir,Files.text_file("file.txt"))=="","Write through "+kind)
			check(Files.named(root_dir,"file.txt") and Files.readable(Files.locate(pc,root_dir)),"Read through "+kind)
		w.drop(kind)
	w = launch(d,4,"srv-01","technik","test-34")
	approve(d)
	var station = machine("fen","remote-pc")
	check(Roles.resolve(station,"biuro.biuro.example")==pc,"Domain computer registered with DNS")
	var other = station.startup.disk.config
	other.dhcp = false
	other.ip = "192.168.20.50"
	other.gateway = "192.168.20.13"
	var local = pc.startup.disk.config
	local.dhcp = false
	local.ip = "192.168.10.51"
	local.gateway = cfg.ip
	check(Roles.MSC.remote_setting(pc,true)=="","Enable remote access on workstation")
	check(Roles.available(station,pc,"remote"),"Route between connected /24 networks")
	check(Roles.configure(srv,"routing","","stop")=="" and not Roles.available(station,pc,"remote"),"No route when stopped")
	check(Roles.configure(srv,"web","","stop")=="" and not Roles.site(pc,"intranet.example"),"HTTP stopped")
	station.queue_free()
	pc.queue_free()
	srv.queue_free()
	await process_frame
	print("Remote desktop and roles failures = ",failures)
	quit(failures)
