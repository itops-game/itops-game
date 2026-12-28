extends "res://tests/shares_test.gd"
const Print := preload("res://scripts/printers.gd")
const FW := preload("res://scripts/fenora_firewall.gd")
const Discovery := preload("res://scripts/network_discovery.gd")

func run():
	var pc = machine("fen","recepcja")
	var host_pc = machine("fen_srv","serwer")
	var client = pc.startup.disk
	var disk = host_pc.startup.disk
	var d = pc.desktop
	var sh = d.shell
	var cfg = FW.policy(client)
	var target = FW.policy(disk)
	check(FW.active(pc)==1 and FW.enabled(pc),"Private office")
	check(FW.valid_ports("80,443,9000-9010") and not FW.valid_ports("800-700") and not FW.valid_ports("65536"),"Port validation")
	check(FW.valid_ips("192.0.2.0/24,LocalSubnet") and not FW.valid_ips("1.2.3.4/33") and not FW.valid_ips("bad"),"IPv4 range validation")
	check(not FW.permits(host_pc,false,1,"TCP",445,Discovery.address(pc)),"Default inbound")
	check(FW.web(pc),"Default outbound")
	check(Discovery.ping(pc,"serwer").contains("limit"),"No echo exception")
	target.rules[3].enabled = true
	check(Discovery.ping(pc,"serwer").contains("Odpowiedź"),"ICMP echo")
	sh.launch(4)
	var settings_view = sh.windows[4]
	button(d,settings_view,settings_view.row_rect(d.system.rows.find_custom(func(row): return row[2]=="open_firewall")))
	check(sh.current==sh.apps.find("MMC"),"Open firewall through Settings")
	sh.open_msc("wf.msc")
	var w = sh.windows[sh.current]
	var f = w.firewall
	button(d,w,f.nav(2))
	button(d,w,f.action(2))
	var ed = f.editor
	check(ed.visible and ed.draft.out and ed.field==1,"Outbound wizard")
	for c in "443,8080-8090":
		var event = key_event(KEY_1)
		event.unicode = c.unicode_at(0)
		d.send(event,true,true,false)
	button(d,w,ed.rect(18))
	button(d,w,ed.rect(12))
	button(d,w,ed.rect(13))
	button(d,w,ed.rect(15))
	for c in "Blokada WWW":
		var event = key_event(KEY_B)
		event.unicode = c.unicode_at(0)
		d.send(event,true,true,false)
	button(d,w,ed.rect(18))
	check(d.auth.visible and FW.web(pc),"Await UAC")
	approve(d)
	check(not ed.visible and not FW.web(pc) and cfg.log[0].item.reason=="Blokada WWW","Explicit block overrides built-in allow")
	check(not FW.permits(pc,true,3,"TCP",8089,FW.WEB_IP) and FW.permits(pc,true,3,"UDP",8089,FW.WEB_IP),"Protocol and port ranges")
	button(d,w,f.nav(0))
	button(d,w,f.action(8))
	button(d,w,f.action(10))
	approve(d)
	check(FW.active(pc)==2 and FW.web(pc),"Private block inactive in public")
	check(not Discovery.scan(host_pc).any(func(item):return item.name=="recepcja"),"Discovery restricted in public")
	check(Discovery.ping(host_pc,"recepcja").contains("limit"),"No public ICMP exception")
	button(d,w,f.action(9))
	button(d,w,f.action(7))
	button(d,w,f.action(10))
	approve(d)
	sh.launch(sh.apps.find("Przeglądarka"))
	var browser = sh.windows[sh.current]
	browser.session.download("fen")
	check(not browser.session.job and "Zapora" in browser.session.message,"Block actual download")
	sh.open_msc("wf.msc")
	f.open(2)
	f.scroll(100)
	f.press(f.action(4).get_center())
	approve(d)
	check(FW.web(pc),"Disable custom block")
	check(Discovery.scan(host_pc).any(func(item):return item.name=="recepcja"),"Discovery restored in private")
	f.press(f.action(5).get_center())
	f.press(f.action(18).get_center())
	approve(d)
	check(cfg.rules.size()==FW.BUILTINS.size(),"Delete custom rule")
	disk.config.files = true
	disk.config.smb_rule = true
	var smb = sh.shares
	check(smb.endpoint_error(host_pc)=="","SMB allowed")
	target.profiles[1].block_all = true
	check("Zapora" in smb.endpoint_error(host_pc),"Block all inbound supersedes exceptions")
	target.profiles[1].block_all = false
	var deny = FW.new_rule(true)
	deny.name = "Deny SMB"
	deny.remote_port = "445"
	deny.remote_ip = Discovery.address(host_pc)+"/32"
	deny.allow = false
	FW.save(client,deny)
	check("klienta" in smb.endpoint_error(host_pc),"Scoped outgoing SMB deny")
	check(FW.permits(pc,true,1,"TCP",445,"198.51.100.11"),"Outside scope")
	cfg.profiles[1].enabled = false
	check(smb.endpoint_error(host_pc)=="","Disabled profile bypass")
	FW.reset(client)
	check(FW.enabled(pc) and FW.policy(client).rules.size()==FW.BUILTINS.size(),"Restore defaults")
	var state = FW.policy(client)
	state.profiles[1].outbound = false
	state.rules[8].enabled = false
	check(not FW.web(pc),"Default outbound deny with no matching exception")
	FW.reset(client)
	var printer = preload("res://scripts/office_printer.gd").place(pc,Vector3.ZERO,false)
	printer.set_meta("powered",true)
	printer.set_meta("links",{"lan":true})
	pc.set_meta("links",{"lan":true})
	pc.set_meta("lan_neighbors",[printer.get_instance_id()])
	check(Print.discover(pc)==[printer.ip],"Network printer discovery")
	var deny_print = FW.new_rule(true)
	deny_print.name = "IPP"
	deny_print.allow = false
	deny_print.remote_port = "631"
	FW.save(client,deny_print)
	check(not Print.endpoint(pc,printer.ip),"IPP rule filters connected printer")
	check(FW.policy(client).log.front().item.port==631,"Log dropped IPP")
	pc.queue_free()
	host_pc.queue_free()
	await process_frame
	print("Firewall failures = ",failures)
	quit(failures)
