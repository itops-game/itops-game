extends RefCounted
## Local operating system, boot loader and installer. No access to host files or network.
const Operations := preload("res://scripts/file_operations.gd")
const Discovery := Operations.Net
const Firewall := Discovery.Firewall
const MSC := preload("res://scripts/msc.gd")
const Domain := preload("res://scripts/domain_directory.gd")
const Server := preload("res://scripts/server_roles.gd")
const Media := preload("res://scripts/os_media.gd")
const Hardware := Media.Hardware
const Files := Media.Files
const Software := Files.Software
const BIOS := preload("res://scripts/bios.gd")
const JOBS := {"package":"Instalowanie programu","fetch":"Pobieranie instalatora","download":"Pobieranie obrazu ISO","burn":"Zapisywanie obrazu na USB","install":"Instalowanie systemu"}
const ROLES := {"files":"Udostępnianie plików","web":"Serwer WWW","directory":"Usługi katalogowe","dns_service":"Serwer DNS","dhcp_service":"Serwer DHCP"}
const NAMES := {"host":"Nazwa komputera","admin":"Administrator lokalny","ip":"Adres IPv4","prefix":"Prefiks sieci","gateway":"Brama domyślna","dns":"Serwer DNS"}
var host: Node
var boot: Dictionary
var disk := {}
var config := {}
var image := {}
var target := ""
var port := ""
var source_file := {}
var recent_download := {}
var mode: String
var page := 0
var row := 0
var rows := []
var heading := ""
var status := ""
var message := ""
var editing := ""
var buffer := ""
var replace := false
var confirm := {}
var job := {}
var downloads := []
var browsing := false
var net := ""
var draft := {}
var plan := preload("res://scripts/install_plan.gd").new()
var installer := {"host":"pc-01","admin":"admin"}
var last_state := ""
var command := ""
var history: Array[String] = []
var scroll := 0
const DomainScripts := preload("res://scripts/domain_scripts.gd")
var console: DomainScripts.Commands
const LinuxTerminal := preload("res://scripts/linux_terminal.gd")
var linux_cli: LinuxTerminal
const Serial := preload("res://scripts/serial_console.gd")
var serial := Serial.new()

func _init(machine: Node, view := -1) -> void:
	host = machine
	boot = host.startup
	mode = boot.get("mode","error")
	if mode=="system":
		disk = boot.disk
		config = disk.config
		image = Media.IMAGES[disk.edition]
		if not image.unix and not config.has("powershell"):
			# Preserve package shortcuts saved before RDP and PowerShell existed.
			var shift := 1 if config.has("desktop_client") else 2
			var first := navigation().find("PowerShell")+1-shift
			var shifted := []
			var profiles := [config,disk.defaults]
			for user in disk.users.values():
				profiles.append(user.prefs)
			for profile in profiles:
				for key in ["pins","shortcuts"]:
					var ids: Array = profile.get(key,[])
					if shifted.any(func(other): return is_same(other,ids)):
						continue
					shifted.append(ids)
					for i in ids.size():
						if ids[i]>=first:
							ids[i] += shift
			config.desktop_client = true
			config.powershell = true
		if not config.has("shortcuts"):
			config.shortcuts = [1,navigation().find("Pliki"),2,0,5 if image.server else 4]
		page = maxi(view,0)
		if view<0:
			Media.log_event(disk,"Rozruch • "+config.host)
		draft = config.duplicate()
		history.append(image.name+"    /    "+config.host)
		heading = navigation()[page]
		_execute("help")
	elif mode=="install":
		image = Media.IMAGES[boot.iso]
		if image.server:
			installer.host = "srv-01"
		if Media.disks(host):
			target = Media.disks(host)[0]
			plan.reset(host._slots[target].comp,image.unix)
	refresh()

func navigation() -> Array:
	var tabs := ["Notatnik","Sprzęt","Przeglądarka","Sieć","Administracja"]
	if image.get("server",false):
		tabs.append("Role serwera")
	tabs.append("Terminal" if image.unix else "Konsola")
	tabs.append_array(["Dziennik","Pliki"])
	tabs.append("Urządzenia" if image.unix else "MMC")
	tabs.append_array(["Zadania","Czytnik PDF"])
	if not image.unix:
		tabs.append_array(["Pulpit zdalny","PowerShell"])
	for package_id in Software.installed(config):
		tabs.append(Software.PRODUCTS[package_id].name)
	tabs.append("Instalator")
	return tabs

func terminal() -> bool:
	return heading in ["Terminal","Konsola","PowerShell"]

func editing_terminal() -> bool:
	return linux_cli!=null and not linux_cli.editor.mode.is_empty()

func answering() -> bool:
	return console!=null and not console.pending_ad.is_empty()

func wifi_secret() -> bool:
	var words := command.strip_edges().to_lower().split(" ",false)
	return "nmcli" in words and "wifi" in words and "password" in words

func input_text() -> String:
	if wifi_secret(): return "nmcli  •  [ukryto hasło Wi-Fi]"
	if serial.secret(): return "•".repeat(command.length())
	if linux_cli and linux_cli.request: return "•".repeat(command.length())
	if answering() and console.pending_ad.step!="confirm": return "•".repeat(command.length())
	return command

func prompt() -> String:
	if serial.state: return serial.prompt()
	if linux_cli and linux_cli.prompt(): return linux_cli.prompt()
	if answering(): return console.pending_ad.label+"> "
	if image.unix:
		var dir := "~"
		if linux_cli and linux_cli.editor.cwd!=linux_cli.editor.home: dir = linux_cli.editor.cwd
		return config.admin+"@"+config.host+":"+dir+"$ "
	var user := Media.Accounts.current(disk)
	return ("PS " if heading=="PowerShell" else "")+"C:\\Users\\"+user.get("account",user.login)+"> "

func address() -> String:
	if not config.dhcp:
		return config.ip+"/"+config.prefix
	var ip := Discovery.address(host)
	return ip+"/"+str(Media.prefix(config)) if ip else "Brak dzierżawy DHCP"

# Parse only these in-game commands. Never execute a shell or accept passwords
# on the command line. Creation and removal use the same forms as Settings.
func _account_command(line: String) -> bool:
	var args := line.strip_edges().split(" ",false)
	if args.is_empty():
		return false
	var unix: bool = image.unix
	var verb := args[0].to_lower()
	var target := ""
	var form := ""
	var operation := ""
	if unix and verb=="passwd" and args.size()==1:
		target = config.admin
		form = "password"
	elif unix and verb=="sudo" and args.size()==3 and args[1] in ["adduser","deluser","passwd"]:
		form = {"adduser":"add","deluser":"delete","passwd":"password"}[args[1]]
		target = args[2]
	elif unix and verb=="sudo" and args.size()==4 and args[1]=="chmod" and args[2] in ["2770","2775","2777"] and args[3]=="/srv/zespol":
		operation = args[2]
	elif not unix and verb=="net" and args.size()==4 and args[1].to_lower()=="user" and args[3].to_lower() in ["/add","/delete"]:
		target = args[2]
		form = "add" if args[3].to_lower()=="/add" else "delete"
	else:
		return false
	if not unix:
		for login in disk.users:
			if login.to_lower()==target.to_lower():
				target = login
	if target!="" and form!="add" and not disk.users.has(target):
		history.append("Nie znaleziono konta.")
	elif form!="":
		if form=="delete" and target==config.admin:
			history.append("Nie można usunąć bieżącego konta.")
			return true
		if host.desktop.tty:
			var begin: Callable = host.desktop.tty.begin_account.bind(form,target)
			if verb=="passwd": begin.call()
			else: host.desktop.authorize(line,begin)
			return true
		var shell: Control = host.desktop.shell
		shell.launch(4)
		var settings: Control = shell.windows[4]
		settings.select_tab(6)
		var panel: Control = settings.accounts
		if form=="add":
			panel.pick(2)
			panel.fields[0] = target
			panel.field = 1
		else:
			panel.login = target
			panel.pick(7 if form=="delete" else 6)
	else:
		host.desktop.authorize(line,_apply_shared_mode.bind(operation))
	return true

func _apply_shared_mode(operation: String) -> void:
	disk.others = ["2770","2775","2777"].find(operation)
	Media.Accounts.mount(disk)
	history.append("Zapisano uprawnienia.")


# Only paths inside the current virtual profile are accepted.
func _chmod(line: String) -> bool:
	var sudo := line.begins_with("sudo ")
	var cmd := line.trim_prefix("sudo ")
	if not image.unix or not cmd.begins_with("chmod "):
		return false
	var args := cmd.split(" ",false,2)
	if args.size()!=3:
		history.append("chmod 640 Dokumenty/plik.txt")
		return true
	var path := args[2].strip_edges().trim_prefix('"').trim_suffix('"').trim_suffix("/")
	if path=="/srv/zespol" and sudo and args[1] in ["2770","2775","2777"]:
		return false
	if linux_cli: path = linux_cli.editor.resolve(path)
	path = path.trim_prefix("/home/"+config.admin+"/").trim_prefix("~/")
	if path.begins_with("/srv/zespol/"):
		path = "Wspólne/"+path.trim_prefix("/srv/zespol/")
	var item: Dictionary = disk.root
	for part in path.split("/",false):
		item = Files.named(item,part)
		if not item:
			break
	var location := Files.locate(host,item)
	if not location or not location.parent or not Files.Rights.permits(Files.Rights.parent(location),1):
		history.append("Brak dostępu lub nieznana ścieżka.")
		return true
	var mode: int = item.get("mode",Files.Rights.native_mode(item,location))
	if args[1] in ["+x","u+x"]:
		mode |= 0b001001001 if args[1]=="+x" else 0b001000000
	elif args[1].length()==3:
		mode = 0
		for digit in args[1]:
			if digit not in "01234567":
				history.append("Nieprawidłowy tryb.")
				return true
			mode = (mode<<3)+int(digit)
	else:
		history.append("Użyj trzech cyfr 0–7, +x lub u+x.")
		return true
	if sudo:
		host.desktop.authorize(cmd,_set_mode.bind(item,mode))
	elif Files.Rights.is_owner(item,Media.Accounts.current(disk)):
		_set_mode(item,mode)
	else:
		history.append("Zmiana wymaga praw właściciela lub sudo.")
	return true

func _set_mode(item: Dictionary,mode: int) -> void:
	if not Files.locate(host,item):
		history.append("Element niedostępny.")
		return
	item.mode = mode
	Media.log_event(disk,"chmod • "+config.admin+" • "+item.name)
	history.append("Zapisano uprawnienia.")
	if host.desktop.shell: host.desktop.shell.files_changed()

func _execute(line: String) -> void:
	scroll = 0
	var args := line.strip_edges().to_lower().split(" ",false)
	var local := not answering() and not (linux_cli and (linux_cli.link or linux_cli.request))
	var start_serial: bool = local and args.size()>0 and (args[0]=="serial" or image.unix and args[0]=="screen")
	if serial.state or start_serial and (image.unix or not config.get("no_cmd",false)):
		var answer := serial.run(line) if serial.state else serial.open(host,args,image.unix)
		for part in answer.split("\n",false): history.append(part)
		history = history.slice(-200)
		return
	if image.unix:
		if not linux_cli: linux_cli = LinuxTerminal.new(host)
		if linux_cli.run(self,line): return
	if not answering() and host.desktop and host.desktop.shell and not config.get("no_cmd",false):
		var verb := line.strip_edges().to_lower()
		if (not image.unix and verb in ["taskmgr","taskmgr.exe"]) or (image.unix and verb=="gnome-system-monitor"):
			host.desktop.shell.launch(host.desktop.shell.apps.find("Zadania"))
			return
	if not image.unix:
		if config.get("no_cmd",false):
			if console: console.pending_ad.clear()
			history.append("Wiersz poleceń został wyłączony przez administratora.")
			history = history.slice(-200)
			return
		var verb := line.strip_edges().to_lower()
		if not answering() and verb in ["powershell","powershell.exe","pwsh","cmd","cmd.exe"] and host.desktop and host.desktop.shell:
			host.desktop.shell.launch(navigation().find("Konsola" if verb.begins_with("cmd") else "PowerShell"))
			return
		var ps := heading=="PowerShell"
		var name := verb.get_slice(" ",0).trim_suffix(".exe")
		if answering() or name in ["gpupdate","gpresult","rundll32","copy","mkdir","md","type","echo","set","if","cmd","call","powershell","pwsh","&"] or verb.split(" ",false).slice(0,2)==PackedStringArray(["net","use"]) or verb.begins_with(".\\") or verb.begins_with("\\\\") or (ps and (verb.begins_with("if(") or verb.begins_with("$") or "-" in name) and verb!="get-help"):
			if not console or console.ps!=ps:
				console = DomainScripts.Commands.new(host,DomainScripts.server(host),false,ps,true)
			var error := console.terminal(line)
			for message_text in console.output:
				for part in message_text.split("\n"):
					history.append(part)
			if error: history.append(error)
			history = history.slice(-200)
			if host.desktop and host.desktop.shell: host.desktop.shell.files_changed()
			return
		if verb in ["mstsc","mstsc.exe"] or verb.begins_with("mstsc /v:"):
			host.desktop.shell.open_connection(verb.trim_prefix("mstsc /v:") if "/v:" in verb else "")
			return
		if verb=="servermanager" and image.server:
			host.desktop.shell.launch(navigation().find("Role serwera"))
			return
		if verb=="ipconfig /renew" or verb.begins_with("nslookup "):
			if verb=="ipconfig /renew":
				var ip := Server.renew(host)
				history.append("IPv4   "+(ip if ip else "Brak dzierżawy"))
			else:
				var peer := Server.resolve(host,verb.trim_prefix("nslookup "))
				history.append(Discovery.address(peer) if peer else "Nie znaleziono hosta.")
			history = history.slice(-200)
			return
		if line.strip_edges().to_lower().begins_with("ping "):
			var target_name := line.strip_edges().substr(5).strip_edges().to_lower()
			var resolved := Server.resolve(host,target_name)
			history.append(Discovery.ping(host,Discovery.remote_ip(host,resolved) if resolved and Media.ipv4(target_name)<0 else target_name))
			history = history.slice(-200)
			return
		var msc := MSC.command(line,image.server)
		if msc!="" and host.desktop and host.desktop.shell:
			host.desktop.shell.open_msc(msc)
			history = history.slice(-200)
			return
	if preload("res://scripts/admin_commands.gd").run(self,line) or _chmod(line.strip_edges()) or _account_command(line):
		history = history.slice(-200)
		return
	var unix: bool = image.unix
	var result := ""
	var user := Media.Accounts.current(disk)
	var groups: String = " ".join(Media.Accounts.Groups.memberships(disk,user))
	match line.strip_edges().to_lower():
		"help","?","get-help":
			result = "hostname   whoami   "+("ip addr   lsblk   free -h   systemctl   clear" if unix else "ipconfig /renew   nslookup   mstsc   ping   gpupdate   gpresult /r   mmc   cls")
			result += "\nserial list   •   "+("screen /dev/ttyUSB0 9600" if unix else "serial COM3 9600")
			result += "\n"+("id   groups   getent group   chmod   sudo -l   net usershare help" if unix else "whoami /groups   net user   net localgroup Administratorzy")
			result += "\n"+("passwd   sudo adduser LOGIN   sudo deluser LOGIN" if unix else "net user LOGIN /add   net user LOGIN /delete")
			if unix: result += "\nls -la   cd   pwd   find /etc -name '*.conf'   cat   grep   head   tail\nmkdir   touch   mv   cp   rm   rmdir   nano   vim   echo   history\nip addr   ip link   ip route   nmcli dev status   hostnamectl\nnetplan get   sudo netplan generate   sudo netplan apply   getfacl   setfacl\nsudo apt update   sudo apt install nginx   apt list --installed   exit\nlunactl    Usługi, zapora i połączenia    •    ss -lntu    journalctl"
			if not unix:
				result += "\ngpupdate /force    gpresult /r    gpresult /scope user /v    PgUp / PgDn"
				if heading=="PowerShell":
					result += "\nNew-PSDrive -Name Z -PSProvider FileSystem -Root \\\\DC01\\Dane -Persist"
					result += '\nAdd-Printer -ConnectionName "\\\\DC01\\Vela Mono 410"'
					result += '\nCopy-Item Z:\\plan.txt "$env:USERPROFILE\\Desktop" -Force'
					result += "\nGet-PSDrive   Get-Printer   Get-Content   .\\Documents\\start.ps1"
					result += "\nGet-Help ActiveDirectory    Konta, grupy, OU i import z CSV\nGet-Help ADManagement    Hasła, blokady, przenoszenie i usuwanie"
				else:
					result += "\nnet use Z: \\\\DC01\\Dane /persistent:yes    net use Z: /delete"
					result += '\ncopy /Y Z:\\plan.txt "%USERPROFILE%\\Desktop"'
					result += '\nrundll32 printui.dll,PrintUIEntry /in /n "\\\\DC01\\Vela Mono 410"'
					result += "\npowershell -File Documents\\start.ps1    cmd /c Documents\\start.cmd"
		"hostname": result = config.host
		"whoami": result = config.admin
		"id","groups","sudo -l","sudo whoami":
			if not unix:
				result = "Użyj whoami /groups lub net user."
			elif line.strip_edges().to_lower()=="id":
				result = "uid=%d(%s) gid=%d(%s) groups=%s" % [user.uid,user.login,user.uid,user.login,groups]
			elif line.strip_edges().to_lower()=="groups":
				result = groups
			elif line.strip_edges().to_lower()=="sudo -l":
				result = "(ALL : ALL) ALL" if user.admin else "Brak uprawnień sudo."
			elif not user.admin:
				result = "Brak uprawnień sudo."
			else:
				host.desktop.authorize("sudo whoami",func():history.append("root"))
				return
		"whoami /groups","net user","net localgroup administratorzy":
			if unix:
				result = "Użyj id lub groups."
			elif line.strip_edges().to_lower()=="whoami /groups":
				result = groups
			else:
				var admins_only := line.strip_edges().to_lower()!="net user"
				result = "    ".join(disk.users.keys().filter(func(k):return not admins_only or disk.users[k].admin))
		"ip addr","ipconfig":
			result = ("DHCP" if config.dhcp else "IPv4")+"   "+address()+"    "+("Offline" if net=="" else net)
			if net!="" or config.get("lease",""):
				result += "\nGW   "+config.gateway+"    DNS   "+config.dns
				if config.get("lease_server",""): result += "\nDHCP   "+config.lease_server
		"lsblk","disklist":
			var units := PackedStringArray()
			for id in Media.disks(host):
				units.append(("* " if id==boot.slot else "  ")+host.target_label(id)+"   "+Hardware.label_of(host._slots[id].comp))
			result = "\n".join(units)
		"free -h","systeminfo":
			result = image.name+"   /   "+str(host.installed_total("gb","ram"))+" GB RAM   /   "+Hardware.label_of(host._slots.cpu.comp)
		"systemctl","systemctl status","services":
			var enabled := PackedStringArray()
			for key in ROLES:
				if config[key]:
					enabled.append(ROLES[key])
			if image.server and not unix:
				for key in ["vpn","routing","rds","iscsi","ftp"]:
					if config.get(key,false):
						enabled.append(Server.CATALOG[key][0])
			if config.remote:
				enabled.append("SSH" if unix else "RDP")
			if config.updates:
				enabled.append("Aktualizacje")
			if Firewall.enabled(host):
				enabled.append("Zapora")
			result = "Włączone    "+(", ".join(enabled) if enabled else "—")
		"clear","cls":
			history.clear()
			return
		_: result = "Nieznane polecenie. Wpisz help."
	for part in result.split("\n"):
		history.append(part)
	while history.size()>200:
		history.pop_front()

func change_page(index: int) -> void:
	if mode!="system" or job or confirm:
		return
	page = posmod(index,navigation().size())
	row = 0
	editing = ""
	message = ""
	draft = config.duplicate()
	refresh()

func _add(name: String, value: String, action: String) -> void:
	rows.append([name,value,action])

func _field(key: String, values: Dictionary) -> void:
	_add(NAMES[key],(buffer+"▏" if editing==key else str(values[key])),key)

func _toggle(label: String, key: String) -> void:
	_add(label,"Włączone" if config[key] else "Wyłączone",key)

func _stick_present(slot: String, data: Dictionary) -> bool:
	return slot in Media.sticks(host) and is_same(host.medium(slot),data)

func _source_ok() -> bool:
	return _stick_present(boot.slot,boot.stick) and Files.bootable(boot.stick) and boot.stick.get("iso")==boot.iso

func refresh() -> void:
	rows = []
	if mode=="install" and not _source_ok():
		mode = "error"
		message = ""
		boot.message = "Odłączono nośnik instalacyjny"
		plan.password = ""
		plan.repeat = ""
		buffer = ""
		job = {}
		confirm = {}
		editing = ""
	if mode=="error":
		var brand: String = Media.Post.PROFILES[Media.Post.profile(host._slots.motherboard.comp)].brand
		var key := OS.get_keycode_string(BIOS.KEYS[brand])
		heading = boot.get("message","Brak systemu")
		status = "UEFI   /   "+brand
		_add("01   Na komputerze biurowym","Przeglądarka  ›  Pobierz ISO","")
		_add("02   Puls USB  ›  Nagraj obraz","Podłącz go do tej maszyny","")
		_add("03   BIOS  [ %s ]" % key,"Rozruch  ›  USB  ›  F10  ›  Enter","")
		_add("Ponów rozruch","Uruchom ponownie","reboot")
		row = 3
		return
	if mode=="system":
		net = Media.uplink(host,config)
	if job:
		heading = JOBS[job.kind]
		status = Software.label(job.iso) if job.kind in ["fetch","package"] else Media.IMAGES[job.iso].name
		_add("Przerwij operację","Anuluj","cancel")
	elif confirm:
		heading = "Potwierdź usunięcie danych"
		status = Media.IMAGES[confirm.iso].name
		_add("Powrót bez zmian","Anuluj","cancel")
		_add("Usuń zawartość i kontynuuj","Potwierdź","confirm")
	elif mode=="install":
		heading = "Instalator  /  "+image.name
		status = "UEFI    •    USB"
		if target not in Media.disks(host):
			_add("Brak dysku docelowego","Restart","reboot")
			return
		if plan.page!="":
			plan.rows(self)
			row = clampi(row,0,rows.size()-1)
			return
		var info: Dictionary = host.medium(target)
		var prev: String = Media.IMAGES[info.edition].name if info.has("edition") else "Pusty"
		_add("Dysk   /   "+host.target_label(target)+"   •   "+prev,Hardware.label_of(host._slots[target].comp),"target")
		_add("Partycje   /   GPT   •   EFI   •   "+plan.fs,plan.summary(),"parts")
		_field("host",installer)
		_field("admin",installer)
		_add("Hasło administratora","Ustawiono   ••••" if plan.ready() else "Ustaw hasło…","password_set")
		_add("Zainstaluj na wybranym dysku","Dalej","install")
	else:
		heading = navigation()[page]
		status = net if net!="" else "Offline"
		match heading:
			"Puls USB":
				var sticks := Media.sticks(host)
				if port not in sticks:
					port = sticks.front() if sticks else ""
			"Sieć": _network()
			"Administracja":
				_field("host",config)
				_add("Konto   /   "+config.admin,Media.Accounts.role(disk,Media.Accounts.current(disk)),"accounts")
				if not image.unix and host.startup.get("mode")=="system":
					config.firewall = Firewall.enabled(host)
				_toggle("Zapora sieciowa","firewall")
				if image.unix:
					_toggle("Zdalny dostęp   /   SSH","remote")
				else:
					_add("Ustawienia pulpitu zdalnego","Włączony" if config.remote else "Wyłączony","open_remote")
				_toggle("Automatyczne aktualizacje","updates")
				_add("Zasilanie","Uruchom ponownie","reboot")
				if not image.unix:
					_toggle("Udostępnianie plików (SMB)","files")
					_toggle("Zapora   /   Zezwalaj na SMB w sieci lokalnej","smb_rule")
					_add("Zapora i ochrona sieci","Reguły zaawansowane","open_firewall")
			"Role serwera":
				for key in ROLES:
					if image.unix and key=="files":
						_add("Samba   /   konfiguracja w terminalu","Aktywna" if config.files else "Nieaktywna","")
					else:
						_toggle(ROLES[key],key)
				_add("Dostęp z sieci",service_state(),"")
			"Dziennik":
				for entry in disk.journal.slice(0,6):
					_add(entry,"","")
	row = clampi(row,0,maxi(0,rows.size()-1))

func download(id: String,format := "",dest := {}) -> void:
	if mode!="system" or (heading!="Przeglądarka" and not downloads) or (id not in Media.IMAGES and id not in Software.PRODUCTS):
		return
	message = ""
	if Media.uplink(host,config)=="":
		message = "Brak Internetu. Sprawdź połączenie sieciowe."
		return
	if not Firewall.web(host):
		message = "Zapora blokuje dostęp do witryny."
		return
	var package := id in Software.PRODUCTS
	if package and format!="" and format not in Software.PRODUCTS[id].formats:
		message = "Niewłaściwy format instalatora."
		return
	var file := Files.download_file(id,format,image.unix)
	var folder: Dictionary = dest if dest else Files.named(disk.root,config.download_folder)
	var info := Files.locate(host,folder)
	if folder and (folder.get("kind")!="folder" or not Files.writable(info)):
		message = "Folder jest niedostępny lub tylko do odczytu."
		return
	if not Files.fits(info.get("media",disk),file):
		message = "Brak miejsca na wybranym dysku. Potrzeba "+Files.size_text(Files.byte_size(file))+"."
		return
	var speed := Operations.download_speed(host,folder,file)
	if speed.has("error"):
		message = speed.error
		return
	var bytes := Files.byte_size(file)
	var reserved := 0
	for other in downloads:
		if is_same(other.volume,info.get("media",disk)): reserved += other.bytes
	if info.get("media",disk).has("gb") and reserved+bytes>Files.available_bytes(info.get("media",disk)):
		message = "Brak miejsca po uwzględnieniu trwających pobrań."
		return
	var pending := {"kind":"fetch" if package else "download","iso":id,"format":format,"dest":folder,
		"file":file,"bytes":bytes,"done":0.0,"rate":speed.rate,"route":speed.route,
		"duration":float(bytes)/speed.rate,"check_at":0.5,"elapsed":0.0,"paused":false,
		"speed":speed,"volume":info.get("media",disk)}
	downloads.append(pending)
	browsing = false
	job = downloads[0]
	row = 0
	share_downloads()
	refresh()

func install_package(file: Dictionary,pin: bool,approved := false) -> void:
	if mode!="system" or heading!="Instalator" or job:
		return
	if config.get("no_install",false):
		message = "Zasady grupy blokują instalację aplikacji."
		return
	message = Files.Rights.package_error(Files.locate(host,file))
	if message!="":
		return
	if file.package in Software.installed(config):
		message = "Program jest już zainstalowany."
		return
	if not Files.fits(disk,file):
		message = "Brak miejsca na partycji systemowej."
		return
	if not approved:
		host.desktop.authorize("Instalacja "+Software.label(file.package),install_package.bind(file,pin,true))
		return
	message = ""
	_start({"kind":"package","iso":file.package,"source":file,"pin":pin,"duration":2.5})
	refresh()

func burn_error(file: Dictionary, slot: String) -> String:
	if config.get("no_usb_write",false):
		return "Zasady grupy blokują zapis na USB."
	if not config.puls:
		return "Zainstaluj Puls USB."
	var src := Files.locate(host,file)
	if not Files.readable(src) or file.get("kind")!="iso" or not file.name.to_lower().ends_with(".iso") or file.image not in Media.IMAGES:
		return "Wybierz dostępny plik ISO pobrany w przeglądarce."
	if slot not in Media.sticks(host):
		return "Podłącz pendrive do wolnego portu USB-A."
	if src.slot==slot:
		return "Wybierz ISO na innym nośniku niż docelowy pendrive."
	return ""

func prepare_usb() -> void:
	if mode!="system" or heading!="Puls USB" or job:
		return
	message = burn_error(source_file,port)
	if message=="":
		confirm = {"kind":"burn","iso":source_file.image,"source":source_file,"duration":3.0,"slot":port,"media":host.medium(port)}
		row = 0
	refresh()

func _network() -> void:
	_add("Konfiguracja IPv4","DHCP" if draft.dhcp else "Ręczna","dhcp")
	if draft.dhcp:
		_add("Adres IPv4",address() if config.dhcp else "Oczekiwanie na zastosowanie","")
		_add("Brama  /  DNS",config.gateway+" / "+config.dns if net!="" or config.get("lease","") else "—","")
		_add("Zdalny dostęp",service_state(true),"")
	else:
		for key in ["ip","prefix","gateway","dns"]:
			_field(key,draft)
	_add("Ustawienia karty","Zastosuj","apply")

func service_state(remote := false) -> String:
	if remote and not config.remote:
		return "Wyłączony"
	if not remote and not ROLES.keys().any(func(k):return config[k]):
		return "Brak aktywnych ról"
	if net=="" and not Media.lan_up(host) and not Media.carrier(host,"wlan0"):
		return "Brak połączenia"
	var peer := Discovery.address(host)
	if remote and not Firewall.service(host,"remote",peer):
		return "Blokada zapory przychodzącej"
	if not remote:
		var roles := ROLES.keys().filter(func(k): return config[k])
		var available := roles.filter(func(k): return Firewall.service(host,k,peer))
		if not available:
			return "Blokada zapory przychodzącej"
		if available.size()!=roles.size():
			return "Dostępne role: %d / %d" % [available.size(),roles.size()]
	return "Dostępne w sieci lokalnej"

func hint() -> String:
	if job:
		return "Trwa operacja. Pozostaw zasilanie i nośniki podłączone."
	if confirm:
		return "↑ ↓    Wybierz opcję    •    Enter    Zatwierdź"
	if terminal():
		if serial.state: return "Konsola szeregowa  •  ?  Pomoc     •     Ctrl+C   Rozłącz"
		return "help   Pomoc     •     serial list   Porty     •     serial   Połącz"
	if editing=="size" and message=="":
		return "Wpisz rozmiar w GB   •   Enter tworzy partycję   •   Tab anuluje"
	if mode=="install" and plan.page=="password" and message=="":
		return "Wybierz hasło tylko do gry (4–48 znaków). Enter zatwierdza wpis, Tab go anuluje."
	if editing!="":
		return message if message!="" else "Wpisz wartość   •   Enter zatwierdza   •   Tab anuluje"
	if message!="":
		return message
	if mode=="error":
		return "Enter   /   Restart"
	if heading=="Sieć":
		return ("W    Wi-Fi    •    " if Media.has_radio(host) else "")+("Serwer DHCP   "+config.lease_server if config.get("lease_server","") else "IPv4    •    "+("DHCP" if config.dhcp else config.ip+"/"+config.prefix))
	if mode=="install":
		if plan.page!="":
			return "EFI zajmuje 1 GB. Wybierz partycję, aby ją usunąć lub wskazać jako systemową (min. 32 GB)."
		return "Kliknij dysk, aby go zmienić. Ustaw partycje, nazwę komputera, login i hasło."
	return "↑ ↓   Wybierz     •     Enter   Zmień     •     Tab   Następny widok"

func key(event: InputEventKey) -> void:
	if editing_terminal():
		linux_cli.editor_key(self,event)
		return
	if terminal() and event.keycode!=KEY_TAB:
		if serial.state and (event.keycode==KEY_ESCAPE or event.ctrl_pressed and event.keycode==KEY_C):
			serial = Serial.new()
			command = ""
			history.append("Rozłączono konsolę.")
		elif linux_cli and linux_cli.request and event.keycode==KEY_ESCAPE:
			linux_cli.request.clear()
			command = ""
			history.append("Anulowano połączenie.")
		elif answering() and event.keycode==KEY_ESCAPE:
			console.pending_ad.clear()
			command = ""
			history.append("Anulowano.")
		elif event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			scroll = clampi(scroll+(9 if event.keycode==KEY_PAGEUP else -9),0,maxi(0,history.size()-10))
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
			var sensitive := command.to_lower().begins_with("net user ") and command.split(" ",false).size()>4
			var private := command.to_lower()
			var hide: bool = wifi_secret() or serial.secret() or (linux_cli!=null and not linux_cli.request.is_empty()) or answering() or "-oldpassword" in private or "-newpassword" in private or "-accountpassword" in private or "convertto-securestring" in private or ".csv" in private and "content" in private or private.begins_with("$") and "=" in private
			history.append(prompt()+("net user …" if sensitive else ("[ukryto dane]" if hide else command)))
			_execute(command)
			command = ""
		elif event.keycode==KEY_BACKSPACE:
			command = command.left(-1)
		elif event.unicode>=32 and event.unicode!=127:
			command = (command+String.chr(event.unicode)).left(384)
		return
	if editing!="":
		if event.keycode==KEY_TAB:
			buffer = ""
			editing = ""
			message = ""
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			_save_field()
		elif event.keycode==KEY_BACKSPACE:
			buffer = "" if replace else buffer.left(-1)
			replace = false
		elif editing in ["password","repeat"] and event.unicode>=32 and event.unicode!=127:
			buffer = (("" if replace else buffer)+String.chr(event.unicode)).left(48)
			replace = false
		elif event.unicode>=32 and event.unicode<127:
			buffer = (("" if replace else buffer)+String.chr(event.unicode)).left(20)
			replace = false
		refresh()
	elif event.keycode==KEY_TAB and not event.echo:
		change_page(page+(-1 if event.shift_pressed else 1))
	elif rows:
		if event.keycode in [KEY_UP,KEY_DOWN]:
			row = posmod(row+(-1 if event.keycode==KEY_UP else 1),rows.size())
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
			activate(row)

func _save_field(approved := false) -> void:
	if mode=="install" and editing in ["password","repeat","size"]:
		plan.save(self)
		return
	if editing=="admin" and not Media.Accounts.valid_login(buffer,image.unix):
		message = "Nieprawidłowy login. Użyj małych liter i cyfr, zacznij od litery."
		return
	if editing=="host" and not Media.valid_name(buffer):
		message = "Użyj od 1 do 20 liter A–Z, cyfr lub łączników."
		return
	if mode=="system" and editing=="host":
		if Discovery.scan(host,false).any(func(device):return device.has("id") and device.name.to_lower()==buffer.to_lower()):
			message = "Ta nazwa jest już używana w sieci."
			return
	if mode=="system" and editing=="host" and not approved:
		host.desktop.authorize("Zmiana nazwy komputera",_save_field.bind(true))
		return
	if mode=="install":
		installer[editing] = buffer
	elif page==3:
		draft[editing] = buffer
	else:
		config[editing] = buffer
		if image.unix and editing=="host": disk.lunaris.files["/etc/hostname"] = buffer+"\n"
		Media.log_event(disk,"Zmieniono • "+NAMES[editing]+" • "+buffer)
	editing = ""
	message = ""

func activate(index: int,approved := false) -> void:
	if index<0 or index>=rows.size():
		return
	if editing!="" and rows[index][2]=="password_clear":
		editing = ""
		buffer = ""
	if editing!="":
		_save_field()
		refresh()
		return
	row = index
	message = ""
	var action: String = rows[row][2]
	if mode=="system" and not approved:
		var privileged := action in ["apply","firewall","remote","updates","smb_rule"] or action in ROLES
		var writing: bool = action=="confirm" and confirm.get("kind")=="burn"
		if privileged or writing:
			var reason: String = "Zapisywanie obrazu na USB" if writing else rows[row][0]
			host.desktop.authorize(reason,activate.bind(index,true))
			return
	if action=="open_remote":
		host.desktop.shell.launch(4)
		host.desktop.shell.windows[4].select_tab(7)
		return
	if action=="open_firewall":
		host.desktop.shell.open_msc("wf.msc")
		return
	if action in NAMES:
		editing = action
		buffer = rows[row][1]
		replace = true
	elif action=="target":
		var ids := Media.disks(host)
		if ids.size()>1:
			target = ids[(ids.find(target)+1)%ids.size()]
			plan.reset(host._slots[target].comp,image.unix)
	elif action=="install":
		if not plan.ready():
			plan.activate(self,"password_set")
			refresh()
			return
		confirm = {"kind":"install","iso":boot.iso,"duration":8.0,"slot":target,"media":host.medium(target)}
		row = 0
	elif action=="confirm":
		if confirm.kind=="burn" and (not _stick_present(confirm.slot,confirm.media) or burn_error(confirm.source,confirm.slot)!=""):
			message = "Zmieniono źródło lub pendrive. Sprawdź wybór i spróbuj ponownie."
		else:
			_start(confirm)
		confirm = {}
	elif action=="cancel":
		if downloads:
			download_action(0,true)
			return
		job = {}
		confirm = {}
		message = "Anulowano. Dane pozostały bez zmian."
	elif action=="reboot":
		host.finish_bios(true)
		return
	elif mode=="install":
		plan.activate(self,action)
	elif action=="dhcp":
		draft.dhcp = not draft.dhcp
	elif action=="apply":
		message = Media.network_error(draft)
		if message=="":
			for key in ["dhcp","ip","prefix","gateway","dns"]:
				config[key] = draft[key]
			if image.unix and (config.dhcp or config.prefix!="24") and config.dhcp_service:
				Media.Linux.change(disk,"kea-dhcp4","stop")
			if config.dhcp:
				config.dhcp_service = false
				draft.dhcp_service = false
			Server.renew(host)
			Media.log_event(disk,"Zastosowano konfigurację IPv4")
			message = "Zapisano ustawienia sieci."
	elif action=="dhcp_service" and config.dhcp:
		message = "Najpierw ustaw stały adres IPv4 w zakładce Sieć."
	elif image.unix and action in ["remote","web","dhcp_service","dns_service"]:
		var unit: String = Media.Linux.LEGACY[action]
		if action=="web" and Media.Linux.active(disk,"nginx"): unit = "nginx"
		message = LinuxTerminal.control(host,unit,"disable" if config[action] else "enable",true)
	elif action!="" and action in config:
		if not config[action] and config.get("service_modes",{}).get(action,-1)==2:
			message = "Usługa wyłączona. Zmień typ uruchomienia w services.msc."
			refresh()
			return
		if action=="firewall" and image.unix and "ufw" not in disk.lunaris.installed:
			message = "Najpierw wykonaj sudo apt install ufw"
			refresh()
			return
		if action=="firewall" and not image.unix:
			var profile: Dictionary = Firewall.policy(disk).profiles[Firewall.active(host)]
			profile.enabled = not profile.enabled
			config.firewall = profile.enabled
		else:
			config[action] = not config[action]
		Media.log_event(disk,rows[row][0]+"   /   "+("Wł." if config[action] else "Wył."))
	refresh()

func _start(data: Dictionary) -> void:
	job = data
	job.elapsed = 0.0
	row = 0

static func progress(data: Dictionary) -> float:
	return data.done/data.bytes if data.has("done") else data.elapsed/data.duration

func download_action(index: int,cancel := false) -> void:
	if index<0 or index>=downloads.size(): return
	var item: Dictionary = downloads[index]
	if cancel:
		downloads.remove_at(index)
		message = "Anulowano • "+item.file.name
	else:
		item.paused = not item.paused
		item.check_at = 0.0
	job = downloads[0] if downloads else {}
	share_downloads()
	refresh()

# Divide each router subscription between active computers first, then files.
# Slow writers release unused capacity to the remaining consumers.
static func fair_share(limits: Array,budget: int) -> int:
	limits.sort()
	for i in limits.size():
		var share := floori(float(budget)/(limits.size()-i))
		if limits[i]>=share: return maxi(1,share)
		budget -= limits[i]
	return int(limits.back()) if limits else 0

func share_downloads() -> void:
	var sessions := [self]
	if host.is_inside_tree():
		for machine in host.get_tree().get_nodes_in_group("system_hosts"):
			if machine==host or not machine.desktop or not machine.desktop.shell: continue
			var shell: Control = machine.desktop.shell
			if shell.windows.has(2) and shell.windows[2].session.downloads:
				sessions.append(shell.windows[2].session)
	var providers := {}
	for browser in sessions:
		for item in browser.downloads:
			if item.paused: continue
			var isp: int = item.speed.isp
			if isp not in providers: providers[isp] = {}
			if browser not in providers[isp]: providers[isp][browser] = []
			providers[isp][browser].append(item)
	for group in providers.values():
		var demands := []
		var wan := 0
		for files in group.values():
			var total := 0
			var disks := {}
			for item in files:
				var spec: Dictionary = item.speed
				wan = spec.wan
				disks[spec.drive] = disks.get(spec.drive,0)+1
			for item in files:
				var spec: Dictionary = item.speed
				item.cap = mini(spec.rate,floori(float(spec.write)/disks[spec.drive]))
				total += item.cap
			demands.append(mini(total,files[0].speed.nic))
		var allowed := fair_share(demands,wan)
		for files in group.values():
			var cap := fair_share(files.map(func(f):return f.cap),mini(allowed,files[0].speed.nic))
			for item in files:
				item.rate = mini(item.cap,cap)
				item.duration = item.elapsed+(item.bytes-item.done)/item.rate

func _downloads_tick(delta: float) -> void:
	var recheck := false
	var finished := []
	for item in downloads:
		if item.paused: continue
		item.elapsed += delta
		if item.elapsed>=item.check_at or item.done+delta*item.rate>=item.bytes:
			item.check_at = item.elapsed+0.5
			var speed := Operations.download_speed(host,item.dest,item.file)
			if not Firewall.web(host): speed = {"error":"Zapora zablokowała pobieranie."}
			if speed.has("error"):
				message = item.file.name+" • "+speed.error
				finished.append(item)
				continue
			item.speed = speed
			item.route = speed.route
			recheck = true
	if recheck: share_downloads()
	for item in downloads:
		if item.paused or item in finished: continue
		item.done = minf(item.bytes,item.done+delta*item.rate)
		item.duration = item.elapsed+(item.bytes-item.done)/item.rate
		if item.done<item.bytes or item.elapsed<0.65: continue
		if item.dest:
			item.file.name = Files.unique(item.dest,item.file.name)
			message = Files.put(host,item.dest,item.file)
			if not message: recent_download = item.file
		else:
			recent_download = Files.download(disk,item.iso,item.format,host)
			message = "" if recent_download else "Nie można zapisać pliku w folderze "+config.download_folder+"."
		if not message: message = "Zapisano   •   "+Files.path(host,recent_download)
		Media.log_event(disk,message)
		finished.append(item)
	if finished:
		for item in finished: downloads.erase(item)
		job = downloads[0] if downloads else {}
		share_downloads()
		refresh()

func tick(delta: float) -> bool:
	if mode=="error":
		return false
	if mode=="install" and not _source_ok():
		refresh()
		return true
	if not job:
		var state := str(Media.sticks(host))+Media.uplink(host,config) if mode=="system" else str(Media.disks(host))
		if last_state==state:
			return false
		last_state = state
		refresh()
		return true
	if downloads:
		_downloads_tick(delta)
		return true
	elif job.kind=="package" and config.get("no_install",false):
		message = "Zasady grupy blokują instalację aplikacji."
	elif job.kind=="package" and Files.Rights.package_error(Files.locate(host,job.source))!="":
		message = "Plik instalatora jest niedostępny. Instalacja przerwana."
	elif job.kind=="package" and not Files.fits(disk,job.source):
		message = "Brak miejsca na partycji systemowej."
	elif job.kind=="burn" and not _stick_present(job.slot,job.media):
		message = "Odłączono pendrive. Zapis przerwany."
	elif job.kind=="burn" and burn_error(job.source,job.slot)!="":
		message = "Utracono plik ISO. Zapis przerwany."
	elif job.kind=="install" and (job.slot not in Media.disks(host) or not is_same(host.medium(job.slot),job.media)):
		message = "Odłączono dysk. Instalacja przerwana."
	else:
		job.elapsed += delta
		if job.elapsed<job.duration:
			return true
		if job.kind=="package":
			Software.installed(config).append(job.iso)
			if job.iso=="puls":
				config.puls = true
			if job.pin and page not in config.shortcuts:
				config.shortcuts.append(page)
			message = "Zainstalowano "+Software.label(job.iso)
		elif job.kind=="burn":
			Files.write_usb(job.media,job.iso)
			message = "Pendrive gotowy. Podłącz go do celu i w BIOS-ie wybierz rozruch USB."
		else:
			Media.format_disk(job.media,job.iso,installer.host,installer.admin)
			plan.commit(job.media)
			host.bios_settings.boot = job.slot
			job = {}
			host.finish_bios(true)
			return false
		Media.log_event(disk,message)
	job = {}
	refresh()
	return true
