extends "res://scripts/desktop_art.gd"
## Server snap-ins share the MMC tree, selection, context actions and elevation.
const Storage := preload("res://scripts/domain_storage.gd")
const AD := preload("res://scripts/domain_directory.gd")
const Roles := AD.Server
const Accounts := AD.Accounts
const SERVICES := {"dnsmgmt.msc":["dns_service"],"dhcpmgmt.msc":["dhcp_service"],"rrasmgmt.msc":["routing","vpn"],"tsadmin.msc":["rds"],"iis.msc":["web","ftp"]}
var w: Control
var disk: Dictionary
var ad := {}
var gpo := {}
var fields := []
var focus_index := 0
var operation := ""
var subject := {}
var message := ""

func setup(owner_window: Control) -> void:
	w = owner_window
	configure(w.ui)
	disk = w.session.disk
	hide()

func controllers() -> void:
	w.headers = ["Kontroler","Stan","Ostatni kontakt"]
	if not disk.config.directory:
		if disk.has("replica") or "directory" in Roles.roles(disk):
			w.add_row("role","Active Directory DS","Zatrzymano","—","Uruchom usługę katalogową.",["Menedżer serwera"],{"role":"directory"})
		else:
			w.add_row("+","Dodatkowy kontroler","Nowy","—","Dołącz do istniejącej domeny. Kreator zainstaluje role AD DS oraz DNS na tym serwerze.",["Dodaj kontroler"])
		return
	var dc := AD.Replica.directory(disk)
	var online := AD.Replica.partners(ui.host).map(func(n): return n.startup.disk.realm)
	AD.Replica.prepare(dc)
	for id in dc.partners:
		var here: bool = id==dc.realm
		var state := "Ten serwer" if here else ("Dostępny" if id in online else "Brak łączności")
		var detail := Roles.option(disk,"directory")+"   •   "+("Nowy kontroler dodaj w dssite.msc na kolejnym serwerze." if here else "Replikacja dwukierunkowa • AD DS i SYSVOL")
		w.add_row(id,dc.partners[id],state,dc.last_contact.get(id,"—"),detail,["Replikuj teraz"])

func fill() -> void:
	disk = w.session.disk
	if w.section=="dssite.msc":
		controllers()
		return
	if w.section=="rsop.msc":
		w.headers = ["Ustawienie","Wynik","Obiekt GPO"]
		w.add_row("gpupdate","Odśwież zasady","Domena",disk.config.get("domain","—"),"Pobierz ustawienia użytkownika i komputera z kontrolera.",["Odśwież"])
		for key in disk.get("gpo_sources",{}):
			var value := AD.display(key,disk.config[key])
			var detail: String = disk.gpo_sources[key]+"   •   "+AD.title(key)+"   •   "+value
			if key in AD.PATHS or key.begins_with("deploy_"):
				var state: String = ui.enterprise.statuses.get(key,"Po ponownym zalogowaniu")
				detail += "   •   "+state
			w.add_row(key,AD.title(key),value,disk.gpo_sources[key],detail)
		return
	if w.section in SERVICES:
		fill_services()
		return
	if not disk.config.directory:
		w.add_row("role","Active Directory DS","Nieaktywna","Serwer","Dodaj rolę AD DS w Menedżerze serwera.",["Menedżer serwera"],{"role":"directory"})
		return
	disk = AD.Replica.directory(disk)
	ad = AD.catalog(disk)
	if w.section=="dsa.msc":
		fill_directory()
	else:
		fill_policies()

func fill_services() -> void:
	w.headers = ["Rola / zasób","Stan","Konfiguracja"]
	for key in SERVICES[w.section]:
		var data: Array = Roles.CATALOG[key]
		var running: bool = disk.config.get(key,false)
		var actions := ["Konfiguruj"]
		if key in Roles.roles(disk) or running:
			actions.append("Zatrzymaj" if running else "Uruchom")
		if key=="rds" and ui.controller_id:
			actions.append("Rozłącz")
		if key=="web" and running:
			actions.append("Przeglądaj")
		w.add_row(key,data[0],"Uruchomiona" if running else "Zatrzymana",Roles.option(disk,key),data[4],actions,{"role":key})
		if key=="dhcp_service":
			for id in disk.get("leases",{}):
				var name_text: String = disk.get("ad",{}).get("computers",{}).get(id,{}).get("name",id)
				w.add_row(id,name_text,"Dzierżawa",disk.leases[id],"Identyfikator stacji • "+id)
		if key=="dns_service":
			w.add_row("alias",Roles.option(disk,key),"A",Roles.Net.address(ui.host),"Adres serwera WWW i usług lokalnych.")
			for machine in Roles.peers(ui.host):
				if machine.startup.disk.config.get("domain_id")==AD.Replica.domain_id(AD.Replica.directory(disk)):
					var fqdn: String = machine.startup.disk.config.host+"."+Roles.option(disk,"directory")
					w.add_row(fqdn,fqdn,"A",Roles.Net.address(machine),"Rejestracja stacji domenowej.")
		if key=="rds" and ui.controller_id and is_instance_id_valid(ui.controller_id):
			var client = instance_from_id(ui.controller_id)
			w.add_row("session",disk.config.admin,"Połączono",client.session.config.host,"Sesja pulpitu zdalnego",["Rozłącz"])

func fill_directory() -> void:
	var domain := Roles.option(disk,"directory")
	w.headers = ["Nazwa","Stan / typ","Jednostka"]
	match w.filter_index:
		0:
			w.add_row("+","Utwórz użytkownika","Nowy obiekt",domain,"Załóż konto w domenie "+domain+".",["Nowe konto"])
			for user in disk.users.values():
				if user.has("domain_id"):
					continue
				var state := "Wyłączone" if user.get("disabled",false) else ("Blokada" if Accounts.locked(disk,user) else Accounts.role(disk,user))
				var details: String = (user.display_name+"   •   " if user.has("display_name") else "")+user.login+"@"+domain+"   •   "+", ".join(user.groups)
				w.add_row(user.login,user.login,state,user.get("ou","") if user.get("ou","") else "Domena",details,["Właściwości","Resetuj hasło","Odblokuj" if Accounts.locked(disk,user) else ("Włącz" if user.get("disabled",false) else "Wyłącz")],user)
		1:
			w.add_row("+","Utwórz grupę","Zabezpieczenia",domain,"Grupy służą do przydzielania uprawnień i filtrowania zasad.",["Nowa grupa"])
			for group in disk.custom_groups+["Użytkownicy pulpitu zdalnego","Administratorzy"]:
				var members := []
				for user in disk.users.values():
					if group in Accounts.Groups.memberships(disk,user):
						members.append(user.login)
				var actions := ["Członkowie"]
				if group in disk.custom_groups:
					actions.append("Przenieś")
				w.add_row(group,group,str(members.size())+" kont",ad.group_ou.get(group,"") if ad.group_ou.get(group,"") else "Domena",", ".join(members) if members else "Brak członków.",actions,{"group":group,"ou":ad.group_ou.get(group,"")})
		2:
			w.add_row("+","Jednostka organizacyjna","Nowy obiekt",domain,"Wybierz jednostkę nadrzędną lub katalog główny domeny.",["Nowa jednostka"])
			for name_text in ad.ous:
				if name_text:
					var path := AD.scope_name(disk,name_text)
					w.add_row(name_text,name_text,"OU",ad.ous[name_text] if ad.ous[name_text] else "Domena",path,["Przenieś"],{"unit":name_text,"ou":ad.ous[name_text]})
		3:
			for id in ad.computers:
				var station: Dictionary = ad.computers[id]
				w.add_row(id,station.name,"Komputer",station.ou if station.ou else "Domena",station.name+"."+domain+"   •   "+AD.scope_name(disk,station.ou),["Przenieś"],station)

func fill_policies() -> void:
	if not gpo or not ad.policies.has(gpo):
		gpo = ad.policies.front() if ad.policies else {}
	if not w.filter_index or not gpo:
		w.headers = ["Obiekt zasad grupy","Stan","Filtrowanie"]
		w.add_row("+","Utwórz obiekt GPO","Nowy obiekt","Domena","Wybierz lokalizację łącza i filtr zabezpieczeń. Późniejsze łącza w tej samej jednostce mają pierwszeństwo.",["Nowy GPO"])
		for item in ad.policies:
			var paths := PackedStringArray()
			for ou in item.links:
				paths.append(AD.scope_name(disk,ou))
			var filters := targets()
			w.add_row(item.name,item.name,w._on(item.enabled),filters.get(item.filter,"Usunięte konto"),"Łącza • "+(", ".join(paths) if paths else "Brak"),["Edytuj","Filtrowanie","Wyłącz GPO" if item.enabled else "Włącz GPO"],item)
		return
	if w.filter_index==6:
		w.headers = ["Zdarzenie / skrypt","Dotyczy","Stan"]
		for event in Storage.EVENTS:
			var machine: bool = event in ["startup","shutdown"]
			var list: Array = gpo.rules.get(event,[])
			var detail: String = "GPO • "+gpo.name+"   /   NETLOGON   •   Kolejność od góry"
			if machine and gpo.filter: detail = "Filtr użytkowników wyklucza komputery. Wybierz Wszyscy."
			w.add_row(event,Storage.EVENTS[event],"Komputer" if machine else "Użytkownik","Przypisano • "+str(list.size()),detail,["Dodaj skrypt","Nowy skrypt","NETLOGON"])
			for i in list.size():
				var path: String = list[i]
				var state := "Gotowy" if Storage.script(disk.netlogon,path) else "Brak pliku"
				w.add_row(event+str(i),"      %d.  %s" % [i+1,path],Storage.EVENTS[event],state,gpo.name+"   /   "+path,["Edytuj plik","Odłącz skrypt"]+(["Przesuń wyżej"] if i else []),{"event":event,"path":path})
	elif w.filter_index==5:
		w.headers = ["Ustawienie","Dotyczy","Stan"]
		for key in AD.PATHS:
			var path: String = gpo.rules.get(key,"")
			var hint := "Udział profili, np. \\\\SRV\\Profile. Dane są wczytywane przy logowaniu." if key=="roaming" else "Podaj udział, np. \\\\SRV\\Dane. Każde konto otrzyma osobny folder."
			w.add_row(key,AD.title(key),"Użytkownik","Przypisano" if path else "—",path if path else hint,["Ustaw ścieżkę","Nie konfiguruj"])
		for id in AD.Files.Software.native(false):
			var key: String = "deploy_"+id
			var path: String = gpo.rules.get(key,"")
			var hint: String = "Filtr użytkowników wyklucza komputery. Wybierz Wszyscy." if gpo.filter else "Źródło SMB • "+AD.Files.Software.PRODUCTS[id].file+".exe"
			w.add_row(key,AD.title(key),"Komputer","Przypisano" if path else "—",path if path else hint,["Przypisz pakiet","Nie konfiguruj"])
	elif w.filter_index==4:
		w.headers = ["Preferencje użytkownika","Wartość","GPO"]
		var bg: String = AD.display("wallpaper",gpo.rules.wallpaper) if gpo.rules.has("wallpaper") else "Nie ustawiono"
		w.add_row("wallpaper","Tapeta pulpitu",bg,gpo.name,"Wybierz tło pulpitu dla kont objętych obiektem "+gpo.name+".",["Ustaw tapetę","Nie konfiguruj"])
		w.add_row("drive","Mapowanie dysku","Nowy","SMB","Wpisz ścieżkę UNC, np. \\\\DC01\\Finanse. Nadal obowiązują uprawnienia do udziału i plików.",["Mapuj dysk"])
		w.add_row("printer","Drukarka sieciowa","Nowa","IPP","Wybierz drukarkę i zdecyduj, czy będzie domyślna dla użytkownika.",["Dodaj drukarkę"])
		for key in gpo.rules:
			if key.begins_with("drive_"):
				var unc: String = gpo.rules[key]
				w.add_row(key,AD.title(key),unc,gpo.name,AD.title(key)+"   →   "+unc,["Mapuj dysk","Nie konfiguruj"])
			elif key.begins_with("printer_"):
				var model: String = AD.Printers.OFFICE[key.substr(8)]
				w.add_row(key,AD.title(key),gpo.rules[key],gpo.name,model+"   •   "+key.substr(8),["Dodaj drukarkę","Nie konfiguruj"])
	elif w.filter_index==1:
		w.headers = ["Lokalizacja","Łącze","GPO"]
		for ou in ad.ous:
			var linked: bool = ou in gpo.links
			w.add_row("/"+ou,AD.scope_name(disk,ou),"Połączono" if linked else "Brak",gpo.name,"Łącze obejmuje jednostkę i jej podjednostki. Odłączenie zachowuje obiekt GPO.",["Odłącz" if linked else "Połącz"],{"ou":ou})
	else:
		w.headers = ["Ustawienie","Stan","GPO"]
		var options := AD.USER_RULES if w.filter_index==2 else AD.DEVICE_RULES
		for key in options:
			var state: String = w._on(gpo.rules[key]) if gpo.rules.has(key) else "Nie ustawiono"
			var description: String = gpo.name+"   /   "+options[key]
			if w.filter_index==3 and gpo.filter:
				description = "Filtr kont lub grup użytkowników wyklucza komputery. Wybierz wszystkich dla tego łącza."
			w.add_row(key,options[key],state,gpo.name,description,["Włącz zasadę","Wyłącz zasadę","Nie konfiguruj"])

func targets() -> Dictionary:
	var result := {"":"Wszyscy"}
	for group in disk.custom_groups:
		result["@"+group] = "Grupa • "+group
	for user in disk.users.values():
		if not user.has("domain_id"):
			result[user.identity] = "Konto • "+user.login
	return result

func cancel() -> void:
	fields.clear()
	operation = ""
	subject = {}
	message = ""
	focus_index = 0
	hide()

func add_text(title: String,secret := false) -> void:
	fields.append({"title":title,"value":"","secret":secret})

func select_field(title: String,options: Dictionary,initial := "") -> void:
	fields.append({"title":title,"value":initial if initial in options else options.keys()[0],"options":options})

func perform(entry: Dictionary,action: String) -> void:
	cancel()
	operation = action
	subject = entry.data
	if w.section=="gpmc.msc" and not w.filter_index and entry.key!="+":
		gpo = subject
	match action:
		"Odśwież":
			w.notice = AD.apply(ui.host)
			w.shell.files_changed()
			w.refresh_list()
			return
		"Menedżer serwera","Konfiguruj":
			w.shell.launch(5)
			w.shell.windows[5].select_role(Roles.CATALOG.keys().find(subject.role))
			return
		"Przeglądaj":
			w.shell.launch(2)
			w.shell.windows[2]._visit("localhost")
			return
		"Edytuj":
			w.select_tab(1)
			return
		"NETLOGON":
			w.shell.browse_folder(disk.netlogon)
			return
		"Edytuj plik":
			var file := Storage.script(disk.netlogon,subject.path)
			if not file: w.notice = "Brak pliku w NETLOGON."
			else: w.shell.open_note(file)
			return
		"Dodaj skrypt","Nowy skrypt":
			add_text("Plik w NETLOGON")
		"Ustaw ścieżkę","Przypisz pakiet":
			add_text("\\\\serwer\\udział" if action=="Ustaw ścieżkę" else "Udział lub plik EXE")
			fields[0].value = gpo.rules.get(entry.key,"")
		"Ustaw tapetę":
			var choices := {}
			for i in AD.WALLPAPERS.size():
				choices[str(i)] = AD.WALLPAPERS[i]
			select_field("Tapeta pulpitu",choices,str(gpo.rules.get("wallpaper",0)))
		"Mapuj dysk":
			var letters := {}
			for i in range(90,67,-1):
				letters[String.chr(i)] = String.chr(i)+":"
			select_field("Litera dysku",letters,entry.key.substr(6) if entry.key.begins_with("drive_") else "Z")
			add_text("\\\\serwer\\udział")
			fields[1].value = gpo.rules.get(entry.key,"")
		"Dodaj drukarkę":
			var printers := {}
			for ip in AD.Printers.OFFICE:
				printers[ip] = AD.Printers.OFFICE[ip]+" • "+ip
			select_field("Drukarka IPP",printers,entry.key.substr(8) if entry.key.begins_with("printer_") else "")
			select_field("Ustawienie",{"Dodaj":"Dodaj","Domyślna":"Ustaw jako domyślną"},gpo.rules.get(entry.key,"Dodaj"))
		"Dodaj kontroler":
			add_text("Kontroler • IP / nazwa")
			add_text("Admin domeny")
			add_text("Hasło",true)
		"Nowe konto":
			add_text("Nazwa logowania")
			add_text("Hasło",true)
			add_text("Potwierdź hasło",true)
		"Nowa grupa","Nowa jednostka","Nowy GPO": add_text("Nazwa")
		"Resetuj hasło":
			add_text("Nowe hasło",true)
			add_text("Potwierdź hasło",true)
		"Członkowie":
			var users := {}
			for user in disk.users.values():
				if not user.has("domain_id"):
					users[user.login] = user.login+("   •   należy" if entry.key in Accounts.Groups.memberships(disk,user) else "")
			select_field("Użytkownik",users)
			select_field("Członkostwo",{"yes":"Dodaj do grupy","no":"Usuń z grupy"})
	if action in ["Nowe konto","Nowa grupa","Nowa jednostka","Nowy GPO","Właściwości","Przenieś"]:
		var units := {}
		for unit in ad.ous:
			units[unit] = AD.scope_name(disk,unit)
		select_field("Połącz z" if action=="Nowy GPO" else "Jednostka nadrzędna",units,subject.get("ou",""))
	if action=="Właściwości" and subject.has("login"):
		add_text("Profil mobilny (UNC)")
		fields.back().value = subject.get("roaming","")
	if action in ["Nowy GPO","Filtrowanie"]:
		select_field("Filtr zabezpieczeń",targets(),subject.get("filter",""))
	if fields:
		show()
		move_to_front()
		size = w.size
		queue_redraw()
		return
	authorize_change(entry.key)

func authorize_change(key: String) -> void:
	var values := fields.map(func(f):return f.value)
	if (operation=="Nowe konto" and values[1]!=values[2]) or (operation=="Resetuj hasło" and values[0]!=values[1]):
		message = "Hasła różnią się."
		queue_redraw()
		return
	ui.authorize(operation+"   /   "+w.section,commit.bind(key,operation,subject,values,gpo))

func commit(key: String,action: String,item: Dictionary,values: Array,policy: Dictionary) -> void:
	var issue := ""
	var machine: Dictionary = w.session.disk
	if w.section in ["dsa.msc","gpmc.msc"] and not machine.config.directory:
		issue = "Kontroler domeny niedostępny."
	elif w.section in ["dsa.msc","gpmc.msc"] and machine.has("replica") and not Accounts.current(machine).get("domain_admin",false):
		issue = "Zaloguj się jako administrator domeny."
	else:
		match action:
			"Dodaj skrypt","Nowy skrypt":
				var path: String = values[0].strip_edges().replace("/","\\")
				var list: Array = policy.rules.get(key,[])
				if key in ["startup","shutdown"] and policy.filter:
					issue = "Zmień filtr GPO na Wszyscy."
				elif path.get_extension().to_lower() not in ["cmd","bat","ps1","txt"] or path.length()>128:
					issue = "Wybierz plik PS1, CMD, BAT lub TXT."
				elif list.any(func(p):return p.to_lower()==path.to_lower()):
					issue = "Skrypt już przypisano."
				elif action=="Nowy skrypt":
					if not AD.Files.valid_name(path) or AD.Files.named(machine.netlogon,path):
						issue = "Wpisz nową nazwę pliku bez ścieżki."
					else:
						var script_file := AD.Files.text_file(path)
						var dest := "Wspólne" if key in ["startup","shutdown"] else "Dokumenty"
						script_file.text = "@echo off\necho %DATE% %TIME% %COMPUTERNAME% %USERNAME% %EVENT% >> "+dest+"\\sesje.log\n"
						if path.get_extension().to_lower()=="ps1":
							script_file.text = 'Add-Content -Path "'+dest+'\\sesje.log" -Value "$env:DATE $env:TIME $env:COMPUTERNAME $env:USERNAME $env:EVENT"\n'
						issue = AD.Files.put(ui.host,machine.netlogon,script_file)
				elif not Storage.script(machine.netlogon,path):
					issue = "Nie znaleziono pliku tekstowego w NETLOGON."
				if not issue:
					list.append(path)
					policy.rules[key] = list
			"Odłącz skrypt","Przesuń wyżej":
				var list: Array = policy.rules.get(item.event,[])
				var index := list.find(item.path)
				if index<0 or (index==0 and action=="Przesuń wyżej"):
					issue = "Odśwież listę skryptów."
				else:
					list.remove_at(index)
					if action=="Przesuń wyżej": list.insert(index-1,item.path)
					if list.is_empty(): policy.rules.erase(item.event)
			"Ustaw ścieżkę","Przypisz pakiet":
				if not AD.parts(values[0]):
					issue = "Wpisz ścieżkę UNC, np. \\\\SRV\\Dane."
				elif action=="Przypisz pakiet" and policy.filter:
					issue = "Dla komputerów wybierz filtr Wszyscy."
				else:
					policy.rules[key] = AD.unc(values[0])
			"Ustaw tapetę": policy.rules.wallpaper = int(values[0])
			"Mapuj dysk":
				var path: String = values[1].strip_edges().replace("/","\\")
				var parts := path.trim_prefix("\\\\").split("\\")
				if not path.begins_with("\\\\") or parts.size()!=2 or not parts[0].is_valid_filename() or not parts[1].is_valid_filename():
					issue = "Wymagana ścieżka \\\\serwer\\udział."
				else:
					policy.rules.erase(key)
					policy.rules["drive_"+values[0]] = path
			"Dodaj drukarkę":
				if values[1]=="Domyślna":
					for name_key in policy.rules:
						if name_key.begins_with("printer_"):
							policy.rules[name_key] = "Dodaj"
				policy.rules.erase(key)
				policy.rules["printer_"+values[0]] = values[1]
			"Dodaj kontroler":
				issue = AD.Replica.promote(ui.host,values[0],values[1],values[2])
			"Replikuj teraz":
				var count := AD.Replica.sync(ui.host)
				w.notice = "Połączone kontrolery • "+str(count)
				w.refresh_list()
				return
			"Nowe konto": issue = AD.create_user(disk,values[0].strip_edges(),values[1],values[3])
			"Nowa grupa": issue = AD.create_group(disk,values[0].strip_edges(),values[1])
			"Nowa jednostka": issue = AD.set_ou(disk,values[0].strip_edges(),values[1])
			"Przenieś","Właściwości":
				if item.has("unit"):
					issue = AD.set_ou(disk,item.unit,values[0],true)
				elif item.has("group"):
					ad.group_ou[item.group] = values[0]
				elif item.has("login"):
					if values[1].strip_edges() and not AD.parts(values[1]):
						issue = "Wpisz ścieżkę udziału lub zostaw puste pole."
					else:
						item.ou = values[0]
						item.roaming = AD.unc(values[1])
				else:
					item.ou = values[0]
			"Resetuj hasło":
				issue = Accounts.password_problem(disk,item.login,values[0])
				if not issue:
					Accounts.set_password(item,values[0],disk.config.get("password_history",0))
			"Członkowie":
				var member: Dictionary = disk.users.get(values[0],{})
				issue = Accounts.membership(disk,member,item.group,values[1]=="yes")
			"Odblokuj": Accounts.clear_lock(item)
			"Włącz","Wyłącz":
				if action=="Wyłącz" and (item.login==disk.config.admin or (item.admin and disk.users.values().filter(func(u):return u.admin and not u.get("disabled",false)).size()<2)):
					issue = "Nie można wyłączyć bieżącego konta ani ostatniego administratora."
				else:
					item.disabled = action=="Wyłącz"
					item.tickets = {}
			"Nowy GPO":
				issue = AD.policy(disk,values[0].strip_edges(),values[1],values[2])
				if not issue:
					gpo = ad.policies.back()
			"Filtrowanie": item.filter = values[0]
			"Włącz GPO","Wyłącz GPO": item.enabled = action=="Włącz GPO"
			"Połącz": policy.links.append(item.ou)
			"Odłącz": policy.links.erase(item.ou)
			"Włącz zasadę","Wyłącz zasadę": policy.rules[key] = action=="Włącz zasadę"
			"Nie konfiguruj": policy.rules.erase(key)
			"Uruchom","Zatrzymaj":
				issue = Roles.configure(ui.host,item.role,"","start" if action=="Uruchom" else "stop")
			"Rozłącz":
				if ui.controller_id and is_instance_id_valid(ui.controller_id):
					instance_from_id(ui.controller_id).drop("remote")
	if issue:
		message = issue
		w.notice = issue
		queue_redraw()
	else:
		cancel()
		w.notice = "Zapisano • "+action
		if w.section in ["dsa.msc","gpmc.msc"]:
			AD.Replica.sync(ui.host)
		if action=="Nowy skrypt": w.shell.open_note(Storage.script(machine.netlogon,values[0].strip_edges()))
		AD.Media.log_event(machine,"Ochrona • "+w.section+" • "+machine.config.admin+" • "+action+" • "+key)
	w.refresh_list()

func card() -> Rect2:
	var h := 188+fields.size()*65
	return Rect2((size.x-646)/2,(size.y-h)/2+18,646,h)

func field_rect(i: int) -> Rect2:
	return Rect2(card().position+Vector2(224,85+i*65),Vector2(391,44))

func arrow(i: int,step: int) -> Rect2:
	var r := field_rect(i)
	return Rect2(r.position+Vector2(0 if step<0 else r.size.x-39,0),Vector2(39,44))

func button(save: bool) -> Rect2:
	var r := card()
	return Rect2(r.end-Vector2(188 if save else 356,62),Vector2(158,41))

func _draw() -> void:
	if not fields:
		return
	box(Rect2(1,47,size.x-2,size.y-48),Color("041124a8"))
	var r := card()
	box(r,paper,12,rule,10)
	box(Rect2(r.position,r.size*Vector2(1,0)+Vector2(0,62)),Color("164a78"),10)
	icon("Konta",r.position+Vector2(37,31),32)
	label(r.position.x+66,r.position.y+39,operation+"   /   "+AD.title(w.selected_id.replace("+",Roles.option(disk,"directory"))),20,Color.WHITE,555,true)
	for i in fields.size():
		var field: Dictionary = fields[i]
		var f := field_rect(i)
		label(r.position.x+24,f.position.y+29,field.title,16,ink,193,true)
		box(f,panel,6,tint if focus_index==i else rule)
		if field.has("options"):
			chip(arrow(i,-1),"‹")
			chip(arrow(i,1),"›")
			label(f.position.x+48,f.position.y+28,field.options[field.value],16,ink,f.size.x-96,true,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var value: String = "•".repeat(field.value.length()) if field.secret else field.value
			label(f.position.x+11,f.position.y+29,value.right(32)+("▏" if focus_index==i else ""),17,ink,f.size.x-22)
	var hint := "Tab   Kolejne pole     •     ← →   Wybierz     •     Enter   Zapisz"
	if operation in ["Nowy skrypt","Dodaj skrypt"]:
		hint = "Np. sesja.ps1 lub sesja.cmd   •   "+("Nowy plik otworzy się w Notatniku." if operation=="Nowy skrypt" else "Podaj nazwę lub ścieżkę względem NETLOGON.")
	elif operation=="Ustaw ścieżkę":
		hint = "Np. \\\\SRV\\Dane   •   Gra doda folder użytkownika przy logowaniu."
	elif operation=="Przypisz pakiet":
		hint = "Np. \\\\SRV\\Programy   •   Odczyt dla grupy Komputery domeny"
	label(r.position.x+24,r.end.y-79,message if message else hint,15,Color("ea735e") if message else muted,r.size.x-46)
	chip(button(false),"Anuluj")
	chip(button(true),"Zapisz",true)

func cycle(step: int) -> void:
	var field: Dictionary = fields[focus_index]
	if field.has("options"):
		var keys: Array = field.options.keys()
		field.value = keys[posmod(keys.find(field.value)+signi(step),keys.size())]
	queue_redraw()

func press(p: Vector2) -> void:
	if button(true).has_point(p):
		authorize_change(w.selected_id)
	elif button(false).has_point(p):
		cancel()
	else:
		for i in fields.size():
			if field_rect(i).has_point(p):
				focus_index = i
				if fields[i].has("options"):
					cycle(-1 if arrow(i,-1).has_point(p) else 1)
	queue_redraw()

func key(event: InputEventKey) -> void:
	var code := event.keycode
	var field: Dictionary = fields[focus_index]
	message = ""
	if code in [KEY_ESCAPE,KEY_F2]:
		cancel()
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		authorize_change(w.selected_id)
	elif code in [KEY_TAB,KEY_UP,KEY_DOWN]:
		focus_index = posmod(focus_index+(-1 if code==KEY_UP or event.shift_pressed else 1),fields.size())
	elif field.has("options"):
		if code in [KEY_LEFT,KEY_RIGHT]:
			cycle(-1 if code==KEY_LEFT else 1)
	elif code==KEY_BACKSPACE:
		field.value = field.value.left(-1)
	elif event.unicode>=32 and event.unicode!=127 and not event.ctrl_pressed:
		field.value = (field.value+String.chr(event.unicode)).left(132 if operation in ["Nowy skrypt","Dodaj skrypt","Mapuj dysk","Ustaw ścieżkę","Przypisz pakiet","Właściwości"] else 48)
	queue_redraw()
