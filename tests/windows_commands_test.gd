extends "res://tests/workspace_test.gd"
const Scripts := preload("res://scripts/domain_scripts.gd")

func run():
	var dc = machine("fen_srv","DC01")
	var pc = machine("fen","PC01")
	var server = dc.startup.disk
	var disk = pc.startup.disk
	for key in ["directory","dns_service"]:
		check(Server.configure(dc,key,Server.option(server,key),"install")=="","Install controller")
	check(AD.create_user(server,"anna","Pass-123","")=="","Create user")
	check(AD.policy(server,"Pracownicy","","")=="","Create GPO")
	var data = Files.named(server.root,"Obrazy")
	var source = Files.text_file("Plan dnia.txt")
	source.text = "Raport"
	check(Files.put(dc,data,source)=="","Create network file")
	check(Shares.publish(dc,data,"Dane",{"@Wszyscy":1},true)=="","Read-only share")
	check(AD.Printers.install(server,"192.168.10.15")=="","Print queue")
	dc.desktop.shell.open_msc("gpmc.msc")
	var w = dc.desktop.shell.windows[dc.desktop.shell.current]
	w.select_tab(6)
	pick(dc.desktop,w,"logon",1)
	form(dc.desktop,w,["sesja.ps1"])
	check(dc.desktop.note.get("name")=="sesja.ps1" and "Add-Content" in dc.desktop.editor.text,"Open PS1 template")
	dc.desktop.editor.text = r'''$share = '\\DC01\Dane'
New-PSDrive -Name Z -PSProvider FileSystem -Root $share -Persist
Copy-Item -Path 'Z:\Plan dnia.txt' -Destination "$env:USERPROFILE\Desktop" -Force
Add-Printer -ConnectionName "\\DC01\Vela Mono 410"
Add-Content -Path "Documents\dziennik.txt" -Value "$env:USERNAME $env:EVENT"'''
	dc.desktop._save_note()
	var start = Files.text_file("start.cmd")
	start.text = r'copy /Y "\\DC01\Dane\Plan dnia.txt" "%PUBLIC%\start.txt"'
	check(Files.put(dc,server.netlogon,start)=="","Create startup file")
	server.ad.policies[0].rules.startup = ["start.cmd"]
	dc.desktop.system._execute("gpupdate /force")
	dc.desktop.system._execute("gpresult /scope computer")
	check("start.cmd" in dc.desktop.system.history.back(),"Report on primary DC")
	join_pc(pc)
	pc.startup = Media.boot(pc)
	Scripts.start(pc)
	check(Files.named(disk.shared,"start.txt").get("text")=="Raport","Computer copies share to Public")
	enter_user(pc,"anna")
	var sh = pc.desktop.shell
	var docs = Files.named(disk.root,"Dokumenty")
	var desktop = Files.desktop_folder(disk)
	var report = Files.named(docs,"dziennik.txt")
	check(report.get("text")=="anna logon\n","Logon PS1 variable expansion")
	check(sh.shares.maps.size()==1 and sh.shares.maps[0].name=="Z:" and sh.shares.maps[0].online,"PS drive")
	check(Files.named(desktop,source.name).get("text")=="Raport","Copy by mapped path")
	check(AD.Printers.find(disk,"192.168.10.15").size()>0,"Shared printer installed")
	sh.launch(sh.apps.find("Konsola"))
	var cmd = sh.windows[sh.current].session
	cmd._execute("gpupdate /force")
	cmd._execute("gpresult /r")
	check("sesja.ps1" in cmd.history.back() and "start.cmd" in "\n".join(cmd.history),"Report both scopes")
	check(report.get("text")=="anna logon\n","Refresh does not trigger logon")
	cmd._execute(r'gpresult /scope user /v > Documents\wynik.txt')
	var result = Files.named(docs,"wynik.txt").get("text","")
	check("sesja.ps1" in result and "start.cmd" not in result and "DC01" in result,"Scoped report")
	cmd._execute("net use Z: /delete")
	check(sh.shares.maps.is_empty(),"Unmap")
	cmd._execute(r'net use X: \\DC01\Dane /persistent:no')
	check(sh.shares.maps.size()==1 and sh.shares.maps[0].name=="X:","Net use")
	cmd._execute(r'set "DIR=%USERPROFILE%\Documents"')
	cmd._execute(r'if not exist "%DIR%\kopia.txt" copy /Y "X:\Plan dnia.txt" "%DIR%\kopia.txt"')
	check(Files.named(docs,"kopia.txt").get("text")=="Raport","CMD variables and quoted copy")
	cmd._execute(r'copy /Y Dokumenty\kopia.txt X:\test.txt')
	check(not Files.named(data,"test.txt") and "Brak" in cmd.history.back(),"Share denies writes")
	AD.Printers.remove(disk,"192.168.10.15")
	cmd._execute(r'rundll32 printui.dll,PrintUIEntry /in /n "\\DC01\Vela Mono 410"')
	check(AD.Printers.installed(disk).size()==1,"PrintUIEntry")
	cmd._execute("powershell")
	check(sh.apps[sh.current]=="PowerShell","Launch PowerShell from CMD")
	var ps = sh.windows[sh.current].session
	ps._execute(r'& "\\biuro.example\NETLOGON\sesja.ps1"')
	check(sh.shares.maps.size()==2 and AD.Printers.installed(disk).size()==1,"PS1 from UNC share and no duplicate queue")
	ps._execute("Get-PSDrive")
	check("Z:" in ps.history.back(),"List drives")
	ps._execute(r'Copy-Item "Z:\Plan dnia.txt" "Documents\kopia.txt" -Force')
	ps._execute(r'Get-Content "Documents\kopia.txt"')
	check(ps.history.back()=="Raport","Interactive PS file read")
	ps._execute(r'if (-not (Test-Path)) { Write-Output x }')
	check("Użyj" in ps.history.back(),"Reject malformed conditional")
	ps._execute(r'if (-not Test-Path "Documents\kopia.txt") { Set-Content "Documents\kopia.txt" "bad" }')
	ps._execute(r'if (Test-Path "Documents\kopia.txt") { Get-Content "Documents\kopia.txt" }')
	check(ps.history.back()=="Raport","PowerShell one-line conditionals")
	ps._execute("gpresult /r")
	ps.key(key_event(KEY_PAGEUP))
	check(ps.scroll>0,"Scroll results")
	server.ad.policies[0].rules.erase("logon")
	logout(pc.desktop)
	enter_user(pc,"anna")
	var maps = pc.desktop.shell.shares.maps
	check(maps.size()==1 and maps[0].name=="Z:" and maps[0].online,"Only persistent map survives")
	for unit in [pc,dc]: unit.queue_free()
	await process_frame
	print("CMD, PowerShell and GPO failures = ",failures)
	quit(failures)
