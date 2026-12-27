extends "res://tests/connections_test.gd"

func shot(view, tag):
	if view.has_method("_sync_view"):
		view._sync_view()
	else:
		view.redraw()
	for i in 4:
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	var frame = view.get_texture().get_image()
	check(frame and not frame.is_empty(),"No pixels: "+tag)
	frame.resize(960,540,Image.INTERPOLATE_LANCZOS)
	var encoded = Marshalls.raw_to_base64(frame.save_jpg_to_buffer(0.9))
	for i in range(0,encoded.length(),2800):
		print("RENDER_",tag," ",encoded.substr(i,2800))

func run():
	var a = machine("fen_srv","nas-a")
	var b = machine("luna_srv","nas-b")
	var pc = machine("fen","biuro")
	var disk = a.startup.disk
	Accounts.add(disk,"ola","ola-123",false)
	Accounts.add(b.startup.disk,"ola","ola-123",false)
	var docs = Files.named(disk.root,"Dokumenty")
	var copies = Files.named(b.startup.disk.root,"Dokumenty")
	var d = a.desktop
	d.set_devices(true,true)
	var w = settings(d)
	button(d,w,w.accounts.control(8))
	button(d,w,w.accounts.control(1))
	check(w.accounts.login=="ola" and w.accounts.form=="groups","Choose another user's groups")
	await shot(d,"groups")
	button(d,w,w.accounts.control(2))
	var f = explorer(a)
	f.browse(disk.root,docs)
	button(d,f,f.tool_rect(8))
	tap(d,d.shell.sharing.arrow(1))
	tap(d,d.shell.sharing.arrow(1))
	tap(d,d.shell.sharing.level_rect(1))
	await shot(d,"share")
	tap(d,d.shell.sharing.save_rect())
	approve(d)
	check(disk.shares.size()==1,"Share via Windows dialog")
	d = b.desktop
	d.set_devices(true,true)
	d.shell.launch(d.shell.apps.find("Terminal"))
	for line in ["sudo systemctl enable --now smbd","sudo ufw allow Samba",'sudo net usershare add Kopie ~/Dokumenty "" @users:R guest_ok=n']:
		send_password(d,line)
		approve(d)
	send_password(d,"net usershare info")
	await shot(d,"terminal")
	check(b.startup.disk.shares.size()==1,"Share via typed commands")
	d = pc.desktop
	d.set_devices(true,true)
	f = explorer(pc)
	for path_name in ["//nas-a/Dokumenty","smb://nas-b/Kopie"]:
		navigate_to(d,path_name)
		send_password(d,"ola")
		send_password(d,"ola-123")
		check(f.mounted,"Open "+path_name)
		if path_name.ends_with("Kopie"):
			await shot(d,"map")
		button(d,f,f.map_rect())
	f.show_network()
	await shot(d,"network")
	f.browse({})
	await shot(d,"drives")
	d.shell.launch(1)
	await shot(d,"hardware")
	check(d.shell.shares.maps.size()==2,"Both drives mapped")
	var bios_view = preload("res://scripts/bios.gd").new()
	pc.add_child(bios_view)
	bios_view.enter()
	bios_view.page = bios_view.tabs.find("Ochrona")
	bios_view.refresh()
	await shot(bios_view,"security")
	bios_view.handle(KEY_ENTER)
	await shot(bios_view,"password")
	for unit in [pc,a,b]:
		unit.queue_free()
	await process_frame
	await process_frame
	print("Rendered screens failures = ",failures)
	quit(failures)
