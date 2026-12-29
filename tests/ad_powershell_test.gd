extends "res://tests/workspace_test.gd"
const Rep := AD.Replica

func powershell(unit):
	var sh = unit.desktop.shell
	sh.launch(sh.apps.find("PowerShell"))
	return sh.windows[sh.current].session

func run():
	var dc = machine("fen_srv","DC01")
	var other = machine("fen_srv","DC02")
	var pc = machine("fen","PC01")
	var disk = dc.startup.disk
	var local = other.startup.disk
	for key in ["directory","dns_service"]:
		check(Server.configure(dc,key,Server.option(disk,key),"install")=="","Install controller")
	check(Rep.promote(other,"dc01","technik","test-34")=="","Promote replica")
	var ps = powershell(dc)
	ps._execute("Get-Help ActiveDirectory")
	check("Import-Csv" in "\n".join(ps.history),"Help available")
	ps._execute("Import-Module ActiveDirectory")
	ps._execute("New-ADOrganizationalUnit -Name Biuro")
	ps._execute('New-ADOrganizationalUnit -Name "Dzial IT" -Path "OU=Biuro,DC=biuro,DC=example"')
	check(disk.ad.ous.get("Dzial IT")=="Biuro","Nested OU by DN")
	ps._execute('New-ADGroup -Name Helpdesk -GroupScope Global -GroupCategory Security -Path "Dzial IT"')
	check(disk.ad.group_ou.get("Helpdesk")=="Dzial IT","Group OU")
	ps.command = 'New-ADUser -Name "Jan Nowak" -SamAccountName j.nowak -AccountPassword (ConvertTo-SecureString "Pass-123" -AsPlainText -Force) -Enabled $true -Path "OU=Dzial IT,OU=Biuro,DC=biuro,DC=example"'
	ps.key(key_event(KEY_ENTER))
	check("Pass-123" not in "\n".join(ps.history),"Do not log password")
	check(disk.users.get("j.nowak",{}).get("display_name")=="Jan Nowak","Single AD user")
	ps._execute("New-ADUser -Name ela")
	check(disk.users.get("ela",{}).get("disabled",false),"Passwordless account disabled")
	ps._execute("Add-ADGroupMember -Identity helpdesk -Members j.nowak, ela")
	ps._execute("Get-ADGroupMember -Identity Helpdesk")
	check("j.nowak" in ps.history.slice(-2) and "ela" in ps.history.slice(-2),"Multiple members")
	var second = local.replica
	check(second.users.get("j.nowak",{}).get("display_name")=="Jan Nowak" and "Helpdesk" in second.users.get("ela",{}).get("groups",[]),"Replicated attributes and groups")
	ps._execute("New-ADUser -Name proba -AccountPassword 'Pass-123' -WhatIf")
	ps._execute("New-ADUser -Name obcy -Path OU=Biuro,DC=inna,DC=example")
	check("proba" not in disk.users and "obcy" not in disk.users,"Dry run and foreign OU rejected")
	var docs = Files.named(disk.root,"Dokumenty")
	var batch = Files.text_file("Nowe konta.csv")
	batch.text = "\ufeffSamAccountName;Name;Password;Path;Groups\r\nanna;\"Anna; Nowak\";Pass-123;Biuro;Helpdesk\r\nANNA;Anna;Pass-123;Biuro;\r\nola;Ola;short;Nieznana;\r\nzly;Zly;xx;Biuro;\r\nmarek;Marek;Pass-123;Biuro;Brak\r\nza;malo\r\nadam;\"Adam \"\"A\"\"\";Pass-123;Biuro;Helpdesk\r\n"
	check(Files.put(dc,docs,batch)=="","CSV in Documents")
	var cmd = r'Import-Csv -Path "Documents\Nowe konta.csv" -Delimiter ";"'
	ps._execute(cmd)
	check("anna" not in disk.users and "Pass-123" not in "\n".join(ps.history),"Preview no data leak")
	ps._execute(cmd+" | New-ADUser -WhatIf")
	check("2 " in ps.history.back() and "Błędy 5" in ps.history.back() and "anna" not in disk.users,"Dry run detects duplicate")
	ps._execute(cmd+" | New-ADUser")
	check("Utworzono 2" in ps.history.back() and "Błędy 5" in ps.history.back(),"Import reports errors")
	check("Wiersz 3" in "\n".join(ps.history) and "Wiersz 7" in "\n".join(ps.history),"Physical record numbers")
	check("ola" not in disk.users and "zly" not in disk.users and "marek" not in disk.users,"No partial failed records")
	check(second.users.get("anna",{}).get("display_name")=="Anna; Nowak" and second.users.get("adam",{}).get("display_name")=='Adam "A"',"CSV escaping and replication")
	check("Helpdesk" in second.users.get("anna",{}).get("groups",[]),"CSV memberships replicated")
	ps._execute(cmd+" | New-ADUser")
	check("Utworzono 0" in ps.history.back(),"Repeat does not duplicate records")
	ps._execute(r'''Set-Content Documents\lista.csv 'Konto,Osoba,Haslo,OU' ''')
	ps._execute(r'''Add-Content Documents\lista.csv 'ewa,"Kowal, Ewa",Pass-123,"OU=Biuro,DC=biuro,DC=example"' ''')
	ps._execute(r'Import-Csv Documents\lista.csv | ForEach-Object { New-ADUser -SamAccountName $_.Konto -Name $_.Osoba -AccountPassword (ConvertTo-SecureString $_.Haslo -AsPlainText -Force) -Path $_.OU -Enabled $true }')
	check(disk.users.get("ewa",{}).get("display_name")=="Kowal, Ewa","Mapping CSV columns")
	var script = Files.text_file("import.ps1")
	script.text = "Import-Csv Documents\\lista.csv | ForEach-Object {\n New-ADUser -Name $_.Osoba -SamAccountName $_.Konto -AccountPassword $_.Haslo -Path $_.OU\n}"
	check(Files.put(dc,docs,script)=="","Create PS1 file")
	ps._execute(r"Add-Content Documents\lista.csv 'marta,Marta,Pass-123,Biuro'")
	ps._execute(r".\Documents\import.ps1")
	check("marta" in second.users,"Multi-line import through PS1")
	ps._execute("Get-ADUser -Identity Ewa")
	check("Kowal, Ewa" in ps.history.back(),"Get-ADUser")
	ps._execute("Get-ADOrganizationalUnit -Filter *")
	check("OU=Dzial IT,OU=Biuro" in ps.history.back(),"Get OUs")
	dc.desktop.shell.open_msc("dsa.msc")
	var w = dc.desktop.shell.windows[dc.desktop.shell.current]
	check(w.entries.any(func(row):return row.key=="anna"),"Visible in dsa.msc")
	powershell(other)._execute("New-ADGroup -Name LocalOnly")
	check("LocalOnly" not in second.custom_groups,"Local admin on replica cannot manage domain")
	join_pc(pc)
	enter_user(pc,"anna")
	check("Helpdesk" in Accounts.current(pc.startup.disk).get("domain_groups",[]),"Logon and effective groups")
	var client = powershell(pc)
	client._execute("New-ADUser -Name blocked")
	client._execute("Add-ADGroupMember -Identity Administratorzy -Members anna")
	check("blocked" not in disk.users and not disk.users.anna.admin,"Standard user denied")
	logout(pc.desktop)
	send_password(pc.desktop,"BIURO\\technik")
	send_password(pc.desktop,"test-34")
	powershell(pc)._execute("New-ADGroup -Name Zdalna -GroupScope Global")
	check("Zdalna" in second.custom_groups,"Admin on member workstation")
	var file = Files.text_file("duzy.csv")
	file.text = "Login,Password,Groups\n"
	for n in 500: file.text += "test%d,Pass-123,Helpdesk\n" % n
	check(Files.put(dc,docs,file)=="","Prepare bulk data")
	ps._execute(r"Import-Csv Documents\duzy.csv | New-ADUser -WhatIf")
	check("500" in ps.history.back() and not disk.users.has("test499"),"Validate 500 records without writes")
	file.text += "nadmiar,Pass-123,Helpdesk"
	ps._execute(r"Import-Csv Documents\duzy.csv | New-ADUser")
	check("Limit" in ps.history.back() and not disk.users.has("test0"),"Reject oversized CSV before any changes")
	for device in [pc,dc,other]: device.queue_free()
	await process_frame
	print("AD PowerShell and bulk provisioning failures = ",failures)
	quit(failures)
