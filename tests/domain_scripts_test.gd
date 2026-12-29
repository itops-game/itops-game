extends "res://tests/workspace_test.gd"
const Scripts := preload("res://scripts/domain_scripts.gd")
const Rep := AD.Replica

func run():
	var dc = machine("fen_srv","DC01")
	var other = machine("fen_srv","DC02")
	var pc = machine("fen","PC01")
	var server = dc.startup.disk
	var replica = other.startup.disk
	var disk = pc.startup.disk
	var desk = dc.desktop
	for key in ["directory","dns_service"]:
		check(Server.configure(dc,key,Server.option(server,key),"install")=="","Install controller")
	check(AD.create_user(server,"anna","Pass-123","")=="","Account")
	check(AD.policy(server,"Sesje","","")=="","Policy")
	check(is_same(server.netlogon,Files.named(server.sysvol.items[0],"scripts")),"NETLOGON is an alias")
	desk.shell.open_msc("gpmc.msc")
	var w = desk.shell.windows[desk.shell.current]
	w.select_tab(6)
	pick(desk,w,"logon",1)
	form(desk,w,["sesja.cmd"])
	check(desk.note.get("name")=="sesja.cmd","Open new script in Notepad")
	desk.editor.text = "@echo off\necho %EVENT% %USERNAME% >> Dokumenty\\sesje.log"
	desk._save_note()
	var machine = Files.text_file("maszyna.cmd")
	machine.text = "echo %EVENT% %USERNAME% >> Wspólne\\sesje.log"
	check(Files.put(dc,server.netlogon,machine)=="","Create machine script")
	desk.shell.open_msc("gpmc.msc")
	w.select_tab(6)
	for key in ["logoff","startup","shutdown"]:
		pick(desk,w,key)
		form(desk,w,["sesja.cmd" if key=="logoff" else "maszyna.cmd"])
	var file = Files.named(server.netlogon,"sesja.cmd")
	check(Rep.promote(other,"dc01","technik","test-34")=="","Add DC")
	var copy = Files.named(replica.netlogon,"sesja.cmd")
	check(file and copy==file and not is_same(file,copy),"Independent file replica")
	var policies = Files.named(replica.sysvol.items[0],"Policies")
	check(policies.items.size()==1 and Files.named(policies.items[0],"GPT.INI"),"GPO in SYSVOL")
	join_pc(pc)
	server.config.wifi = false
	pc.startup = Media.boot(pc)
	Scripts.start(pc)
	Scripts.start(pc)
	var report = Files.named(disk.shared,"sesje.log")
	check(report.get("text")=="startup SYSTEM\n","Startup once via second DC")
	enter_user(pc,"anna")
	var personal = Files.named(Files.named(disk.root,"Dokumenty"),"sesje.log")
	check(personal.get("text")=="logon anna\n","Interactive logon")
	var smb = pc.desktop.shell.shares
	check(smb.authenticate(other,"BIURO\\anna","Pass-123")=="","Connect to DC")
	var names = smb.accessible().map(func(s):return s.name)
	check("NETLOGON" in names and "SYSVOL" in names,"Default shares")
	check(smb.enter(replica.domain_shares[1]) and Files.readable(smb.locate(copy)) and not Files.writable(smb.locate(copy)),"Read-only scripts for users")
	pc.desktop.system._execute("gpupdate /force")
	pc.desktop.lock_screen()
	send_password(pc.desktop,"Pass-123")
	check(personal.get("text","").count("logon anna")==1,"No rerun on refresh or unlock")
	Scripts.stop(pc)
	Scripts.stop(pc)
	check(report.get("text")=="startup SYSTEM\nshutdown SYSTEM\n" and personal.get("text")=="logon anna\nlogoff anna\n","Logoff and shutdown")
	var events = disk.events.filter(func(row):return row.message.begins_with("Skrypt • ")).map(func(row):return row.message.get_slice(" • ",1))
	check(events.slice(0,4)==["Zamykanie","Wylogowanie","Logowanie","Uruchamianie"],"Script order")
	copy.text = "echo %EVENT%"
	var added = Files.text_file("drugi.cmd")
	check(Files.put(dc,server.netlogon,added)=="","Create while offline")
	Rep.sync(other)
	check(copy.text!=file.text and not Files.named(replica.netlogon,"drugi.cmd"),"Disconnected copies")
	server.config.wifi = true
	Rep.sync(dc)
	check(copy.text==file.text and Files.named(replica.netlogon,"drugi.cmd"),"Bidirectional merge by path")
	check(Files.remove(dc,added)=="","Delete local file")
	Rep.sync(dc)
	check(not Files.named(replica.netlogon,"drugi.cmd"),"Replicate removal")
	for unit in [pc,dc,other]: unit.queue_free()
	await process_frame
	print("SYSVOL and session scripts failures = ",failures)
	quit(failures)
