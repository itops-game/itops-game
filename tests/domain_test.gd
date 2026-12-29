extends "res://tests/shares_test.gd"
const AD := preload("res://scripts/domain_directory.gd")
const Server := AD.Server

func pick(d,w,key,action := 0):
	var i = w.entries.find_custom(func(row): return row.key==key)
	check(i>=0,"Select "+key+" in "+w.section)
	if i<0:
		return
	w._select(i)
	button(d,w,w.action_rect(action))

func form(d,w,inputs):
	var f = w.directory_console
	check(f.visible and f.fields.size()==inputs.size(),"Form "+f.operation)
	for i in inputs.size():
		var entry = f.fields[i]
		if entry.has("options"):
			for n in entry.options.size():
				if entry.value==inputs[i]:
					break
				d.send(key_event(KEY_RIGHT),true,true,false)
		else:
			for c in inputs[i]:
				var e = key_event(KEY_A)
				e.unicode = c.unicode_at(0)
				d.send(e,true,true,false)
		check(entry.value==inputs[i],"Edit form field "+str(i))
		if i<inputs.size()-1:
			d.send(key_event(KEY_TAB),true,true,false)
	button(d,w,f.button(true))
	approve(d)
	check(not f.visible,"Commit "+w.section+" "+f.message)

func run():
	var dc = machine("fen_srv","DC01")
	var pc = machine("fen","PC01")
	var desk = dc.desktop
	var client = pc.desktop
	var disk = dc.startup.disk
	var local = pc.startup.disk
	var cfg = local.config
	for key in ["directory","dns_service"]:
		check(Server.configure(dc,key,Server.option(disk,key),"install")=="","Install controller")
	desk.send(key_event(KEY_F3),true,true,false)
	send_password(desk,"dsa.msc")
	var w = desk.shell.windows[desk.shell.current]
	check(w.section=="dsa.msc","Start opens dsa.msc")
	w.select_tab(2)
	pick(desk,w,"+")
	form(desk,w,["Firma",""])
	pick(desk,w,"+")
	form(desk,w,["Finanse","Firma"])
	check(AD.set_ou(disk,"Firma","Finanse",true)!="","Reject OU cycle")
	w.select_tab(0)
	pick(desk,w,"+")
	form(desk,w,["ola","Test-481","Test-481","Finanse"])
	var ola = disk.users.ola
	w.select_tab(1)
	pick(desk,w,"+")
	form(desk,w,["Ksiegowosc","Finanse"])
	pick(desk,w,"Ksiegowosc")
	form(desk,w,["ola","yes"])
	check("Ksiegowosc" in ola.groups,"Domain group membership")
	Accounts.add(local,"ola","Local-482",false)
	client.shell.open_connection()
	var link = client.shell.client()
	link.mode = 4
	link.fields = ["dc01","technik","test-34"]
	link.submit()
	approve(client)
	check(cfg.domain=="biuro.example" and local.realm in disk.ad.computers,"Register computer")
	w.select_tab(3)
	pick(desk,w,local.realm)
	form(desk,w,["Firma"])
	desk.shell.open_msc("gpmc.msc")
	pick(desk,w,"+")
	form(desk,w,["Finanse USB","Firma","@Ksiegowosc"])
	w.select_tab(2)
	pick(desk,w,"no_usb_write")
	approve(desk)
	w.select_tab(0)
	pick(desk,w,"+")
	form(desk,w,["Zabezpieczenia PC","Firma",""])
	w.select_tab(3)
	pick(desk,w,"force_nla")
	approve(desk)
	logout(client)
	check(cfg.force_nla,"Computer policy before sign-in")
	send_password(client,"BIURO\\ola")
	send_password(client,"Local-482")
	check(not client.shell and client.auth.error!="","Local password cannot sign into domain")
	send_password(client,"Test-481")
	check(client.shell and cfg.admin=="BIURO\\ola" and Accounts.current(local).identity==ola.identity,"NetBIOS domain logon")
	check(cfg.no_usb_write and local.gpo_sources.no_usb_write=="Finanse USB","Inherited policy with group filter")
	pc.install_into("usb3","flash")
	var root_dir = Files.root(pc.medium("usb3"))
	check(Files.put(pc,root_dir,Files.text_file("file.txt"))!="","Policy blocks writes")
	var profile = local.root
	check(not is_same(profile,local.users.ola.home) and not is_same(profile,ola.home),"Independent home")
	client.lock_screen()
	send_password(client,"Test-481")
	check(not client.auth.visible,"Unlock domain session")
	check(AD.policy(disk,"Wyjatek","Finanse",ola.identity)=="","User-specific exception")
	disk.ad.policies.back().rules.no_usb_write = false
	client.system._execute("gpupdate /force")
	check(not cfg.no_usb_write and Files.put(pc,root_dir,Files.text_file("file.txt"))=="","Child OU overrides parent")
	client.shell.open_msc("rsop.msc")
	check(client.shell.windows[client.shell.current].entries.size()==3,"Resultant policy")
	logout(client)
	check(not cfg.get("no_usb_write",false) and cfg.force_nla,"Clear only user policies")
	send_password(client,"ola@biuro.example")
	send_password(client,"Test-481")
	check(client.shell and is_same(local.root,profile),"UPN reuses the same home")
	logout(client)
	ola.disabled = true
	send_password(client,"ola")
	send_password(client,"Test-481")
	check(not client.shell and client.auth.error.contains("wyłączone"),"Disabled domain account refused")
	ola.disabled = false
	send_password(client,"Test-481")
	check(client.shell!=null,"Re-enabled domain account")
	logout(client)
	cfg.wifi = false
	send_password(client,"ola")
	send_password(client,"Test-481")
	check(client.shell!=null,"Cached sign-in")
	cfg.wifi = true
	var panel = settings(client).accounts
	panel.pick(6)
	panel.fields = ["Test-481","New-481","New-481"]
	panel.submit()
	check(Accounts.verify(ola,"New-481") and not Accounts.verify(ola,"Test-481"),"Password changed on controller")
	check(AD.authenticate(pc,"BIURO\\ola","New-481").error=="","Network logon with new password")
	disk.ad.policies[1].rules.no_cache = true
	AD.apply(pc)
	logout(client)
	cfg.wifi = false
	send_password(client,"ola")
	send_password(client,"New-481")
	check(not client.shell and client.auth.error!="","Enforce online-only policy")
	cfg.wifi = true
	client.send(key_event(KEY_RIGHT),true,true,false)
	sign_in(client)
	check(cfg.admin=="technik" and not cfg.get("no_usb_write",false),"Local fallback")
	for file in ["dnsmgmt.msc","dhcpmgmt.msc","rrasmgmt.msc","tsadmin.msc","iis.msc"]:
		desk.shell.open_msc(file)
		check(w.section==file and not w.entries.is_empty(),"Server snap-in "+file)
		client.shell.open_msc(file)
		check(not client.shell.windows.has(client.shell.apps.find("MMC")),"No server tools on client")
	AD.leave(pc)
	check(not cfg.has("force_nla") and not cfg.has("domain_id"),"Leave domain and restore local settings")
	pc.queue_free()
	dc.queue_free()
	await process_frame
	print("Domain logon and policies failures = ",failures)
	quit(failures)
