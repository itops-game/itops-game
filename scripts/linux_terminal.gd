extends RefCounted
## Terminal clients operate only on machines in the in-game network graph.
const Server := preload("res://scripts/server_roles.gd")
const Media := Server.Media
const Linux := Media.Linux
const Net := Server.Net
const Files := Media.Files
const Admin := preload("res://scripts/admin_commands.gd")
const ACCESS := {"ssh":"ssh","ansible":"ssh","sftp":"ssh","ftp":"vsftpd","ftps":"vsftpd","openvpn":"openvpn"}
const HELP := [
	"systemctl list-unit-files    systemctl status nginx    ss -lntu",
	"sudo systemctl enable --now nginx    sudo systemctl stop nginx",
	"sudo ufw allow 80/tcp    ufw status    sudo iptables -L",
	"sudo lunactl set nginx Intranet    curl http://HOST    dig NAZWA",
	"ssh LOGIN@HOST    sftp LOGIN@HOST    ftp LOGIN@HOST    ftps LOGIN@HOST",
	"ansible HOST -u LOGIN -k -m ping    journalctl -u ssh",
	"logger -n HOST zdarzenie    tail /var/log/syslog    chronyc sources",
	"openvpn --remote HOST --auth-user-pass    sudo wg-quick up wg0",
	"sudo wg set wg0 peer HOST    wg show    dhclient    net usershare help"
]
var host: Node
var request := {}
var link := {}

func _init(machine: Node) -> void:
	host = machine

func prompt() -> String:
	if request: return "Hasło do gry • "+request.login+"@"+request.name+"> "
	if link: return link.login+"@"+link.name+":~$ " if link.kind=="ssh" else link.kind+"> "
	return ""

static func result(session: RefCounted,message: String) -> void:
	for line in message.split("\n"): session.history.append(line)
	session.history = session.history.slice(-200)
	if session.host.desktop and session.host.desktop.shell: session.host.desktop.shell.files_changed()

static func configure(machine: Node,unit: String,value: String) -> String:
	var disk: Dictionary = machine.startup.disk
	if not unit in Linux.UNITS or not Linux.UNITS[unit][3]: return "Usługa nie ma edytowalnego pola."
	if not value.strip_edges() or value.length()>64: return "Wpisz wartość do 64 znaków."
	if unit in ["dnsmasq","kea-dhcp4"]:
		var issue := Server.validate("dns_service" if unit=="dnsmasq" else "dhcp_service",value)
		if issue: return issue
	if unit=="vsftpd" and value not in ["ftp","ftps","both"]: return "Wybierz ftp, ftps lub both."
	Linux.state(disk).values[unit] = value.strip_edges()
	Linux.publish(disk)
	if unit=="kea-dhcp4":
		disk.leases = {}
		renew_clients(machine)
	Media.log_event(disk,unit+" • Zapisano konfigurację")
	return ""

static func renew_clients(machine: Node) -> void:
	if machine.startup.disk.config.dhcp_service:
		for client in Server.peers(machine):
			if client.startup.disk.config.dhcp: Server.renew(client)

static func control(machine: Node,unit: String,action: String,now := false) -> String:
	var disk: Dictionary = machine.startup.disk
	var issue := Linux.change(disk,unit,action,now)
	Media.log_event(disk,"systemd • "+unit+" • "+action+(" • "+issue if issue else ""))
	if not issue and unit=="kea-dhcp4": renew_clients(machine)
	return issue if issue else Linux.status(disk,unit)

static func packages(machine: Node,a: Array) -> String:
	var disk: Dictionary = machine.startup.disk
	var data := Linux.state(disk)
	a = a.filter(func(x):return x!="-y")
	if a.size()<2 or a[0] not in ["install","remove"]: return "apt install | remove PAKIET"
	var names := []
	for item in a.slice(1):
		var unit := Linux.unit(item)
		if unit not in Linux.UNITS and unit not in ["ansible","ufw","iptables"]: return "Brak pakietu • "+item
		names.append(unit)
	for unit in names:
		if a[0]=="install":
			if unit not in data.installed: data.installed.append(unit)
		else:
			if unit in Linux.UNITS: Linux.change(disk,unit,"disable",true)
			if unit=="ufw": disk.config.firewall = false
			if unit=="iptables": data.chains.clear()
			data.installed.erase(unit)
	Media.log_event(disk,"apt • "+" ".join(a))
	return "apt • "+a[0]+" • "+", ".join(names)

static func inspect(machine: Node,a: Array) -> String:
	var disk: Dictionary = machine.startup.disk
	var data := Linux.state(disk)
	var lines := PackedStringArray()
	var cmd: String = a[0]
	match cmd:
		"systemctl","services":
			if a.size()<=1 or a[1] in ["list-units","list-unit-files","--type=service","status"] and a.size()==2:
				for unit in Linux.UNITS: lines.append(Linux.status(disk,unit))
			elif a.size()==3:
				var name := Linux.unit(a[2])
				if name not in Linux.UNITS: return "Nieznana usługa."
				match a[1]:
					"status": return Linux.status(disk,name)
					"is-enabled": return "enabled" if name in data.enabled else "disabled"
					"is-active": return "active" if name in data.active else "inactive"
					_: return "Wymagane sudo."
		"ss":
			lines.append("Netid    Local Address:Port    Process")
			for unit in data.active:
				var spec: Array = Linux.UNITS[unit]
				lines.append("%s       0.0.0.0:%d       %s" % [spec[1],spec[2],unit])
		"journalctl","tail":
			if cmd=="tail":
				if a.back()!="/var/log/syslog": return "tail /var/log/syslog"
				for entry in data.syslog.slice(0,10): lines.append(entry)
			else:
				var filter := Linux.unit(a[2]) if a.size()>=3 and a[1]=="-u" else ""
				for entry in disk.get("events",[]):
					if not filter or filter in entry.message: lines.append(entry.time.right(8)+"  "+entry.message)
			lines.reverse()
		"ufw": return Linux.ufw(disk,["status"])
		"hostname": return disk.config.host
		"ip": return Net.address(machine)
		"cat":
			if a.size()==2 and a[1]=="/var/lib/kea/kea-leases4.csv":
				for addr in disk.get("leases",{}).values(): lines.append(addr+"    DHCPv4")
			else: return "cat /var/lib/kea/kea-leases4.csv"
	if not lines: return "Brak wpisów."
	return "\n".join(lines)

func run(session: RefCounted,line: String) -> bool:
	if request:
		result(session,login(line))
		return true
	var a := Admin.words(line.strip_edges(),true)
	if link:
		result(session,remote(a))
		return true
	if not a: return false
	var sudo: bool = a[0]=="sudo"
	if sudo: a.pop_front()
	if not a: return false
	var cmd: String = a[0]
	var disk: Dictionary = session.disk
	if cmd=="lunactl" and a.size()==1:
		result(session,"\n".join(HELP))
		return true
	if cmd in ["ansible","ufw","iptables"] and cmd not in Linux.state(disk).installed:
		result(session,"Brak pakietu. Użyj sudo apt install "+cmd)
		return true
	if cmd in ACCESS:
		result(session,begin(a))
		return true
	if cmd in ["dig","nslookup","curl","logger","chronyc","ping"] or cmd=="wg" and (a.size()==1 or a[1]=="show") or cmd=="openvpn-down":
		result(session,network(a))
		return true
	if cmd in ["ss","journalctl","tail","services","cat"] or cmd=="systemctl" and (a.size()==1 or a[1] in ["list-unit-files","list-units","--type=service","status","is-enabled","is-active"]) or cmd=="ufw" and (a.size()==1 or a[1]=="status"):
		result(session,inspect(host,a))
		return true
	if cmd=="dhclient" and not sudo:
		result(session,Server.renew(host))
		return true
	if cmd not in ["systemctl","ufw","iptables","apt","apt-get","lunactl","wg","wg-quick","dhclient","service"]: return false
	if not sudo:
		result(session,"Wymagane sudo.")
		return true
	host.desktop.authorize("sudo • "+" ".join(a).left(80),apply.bind(session,a))
	return true

func apply(session: RefCounted,a: Array) -> void:
	if not is_same(host.startup,session.boot): return
	var disk: Dictionary = session.disk
	var cmd: String = a.pop_front()
	var message := "Sprawdź składnię. Wpisz lunactl."
	match cmd:
		"apt","apt-get": message = packages(host,a)
		"systemctl","service":
			var now := a.has("--now")
			a.erase("--now")
			if cmd=="service": a.reverse()
			if a.size()>=2:
				var lines := []
				for name in a.slice(1): lines.append(control(host,Linux.unit(name),a[0],now))
				message = "\n".join(lines)
		"ufw","iptables":
			message = Linux.ufw(disk,a) if cmd=="ufw" else Linux.iptables(disk,a)
			if not message:
				Media.log_event(disk,cmd+" • "+" ".join(a))
				message = "Zapisano reguły."
		"dhclient": message = Server.renew(host)
		"lunactl":
			if a.size()>=3 and a[0]=="set":
				message = configure(host,Linux.unit(a[1])," ".join(a.slice(2)))
				if not message: message = "Zapisano konfigurację."
		"wg-quick":
			if a.size()==2 and a[1]=="wg0" and a[0] in ["up","down"]:
				message = control(host,"wg-quick@wg0","start" if a[0]=="up" else "stop")
		"wg":
			if a.size() in [4,5] and a.slice(0,3)==["set","wg0","peer"]:
				var peer := Server.resolve(host,a[3])
				if not peer or not Media.Accounts.is_unix(peer.startup.disk): message = "Brak partnera Lunaris w sieci."
				elif a.size()==5 and a[4]=="remove":
					disk.lunaris.peers.erase(peer.startup.disk.realm)
					message = "Usunięto partnera wg0."
				elif a.size()==4:
					disk.lunaris.peers[peer.startup.disk.realm] = peer.startup.disk.config.host
					message = "Zapisano partnera wg0 • "+a[3]
	result(session,message)

func available(peer: Node,unit: String) -> bool:
	if not is_instance_valid(peer) or peer.startup.get("mode")!="system": return false
	var disk: Dictionary = peer.startup.disk
	if not Media.Accounts.is_unix(disk) or not Linux.active(disk,unit): return false
	var spec: Array = Linux.UNITS[unit]
	var nearby := Server.peers(host)
	if peer not in nearby or (unit!="openvpn" and not Server.routed(host,peer,nearby)): return false
	return Net.Firewall.permits(host,true,0,spec[1],spec[2],Net.address(peer)) and Net.Firewall.permits(peer,false,0,spec[1],spec[2],Net.address(host))

func network(a: Array) -> String:
	var disk: Dictionary = host.startup.disk
	match a[0]:
		"dig","nslookup":
			var peer := Server.resolve(host,a[-1])
			return Net.address(peer) if peer else "Nie znaleziono hosta."
		"ping":
			var peer := Server.resolve(host,a[-1])
			return Net.ping(host,Net.address(peer) if peer else a[-1])
		"curl":
			var site := Server.site(host,a[-1])
			return site.title if site else "HTTP • Brak połączenia."
		"logger":
			var dest := host
			var start := 1
			if a.size()>1 and a[1]=="-n":
				if a.size()<4: return "logger -n HOST komunikat"
				dest = Server.resolve(host,a[2])
				if not available(dest,"rsyslog"): return "Syslog • Brak połączenia."
				start = 3
			if not Linux.active(dest.startup.disk,"rsyslog"): return "rsyslog nie działa."
			Media.log_event(dest.startup.disk,"logger • "+disk.config.host+" • "+" ".join(a.slice(start)))
			return "Zapisano komunikat."
		"openvpn-down":
			host.remove_meta("lunaris_vpn")
			return "Rozłączono tun0."
		"wg","chronyc":
			var lines := []
			for peer in Server.peers(host):
				if a[0]=="chronyc":
					if available(peer,"chrony"): lines.append("^* "+peer.startup.disk.config.host+"    "+Time.get_time_string_from_system())
				elif Server.tunnel(host,peer)=="wg0": lines.append("wg0    "+peer.startup.disk.config.host+"    handshake OK")
			if lines: return "\n".join(lines)
	return "Brak dostępnych partnerów."

func begin(a: Array) -> String:
	var kind: String = a[0]
	var account: String = host.startup.disk.config.admin
	var target := ""
	var options := {}
	if kind=="ansible":
		if a.size()<2: return "ansible HOST -u LOGIN -k -m ping"
		target = a[1]
		var opts := a.slice(2)
		while opts:
			var flag: String = opts.pop_front()
			if flag in ["-k","-b"]:
				options[flag] = true
			elif flag in ["-u","-m","-a"] and opts and not opts[0].begins_with("-"):
				options[flag] = opts.pop_front()
			else: return "Sprawdź opcje Ansible."
		account = options.get("-u",account)
	elif kind=="openvpn":
		if a.size()<3 or a[1]!="--remote": return "openvpn --remote HOST --auth-user-pass"
		target = a[2]
	elif a.size()==2: target = a[1]
	if "@" in target:
		account = target.get_slice("@",0)
		target = target.get_slice("@",1)
	var peer := Server.resolve(host,target)
	if not available(peer,ACCESS[kind]): return "Usługa niedostępna. Sprawdź sieć i zaporę."
	if kind in ["ftp","ftps"] and Linux.value(peer.startup.disk,"vsftpd") not in [kind,"both"]:
		return "Tryb odrzucony przez vsftpd."
	request = {"id":peer.get_instance_id(),"boot":peer.startup,"name":peer.startup.disk.config.host,"login":account,"kind":kind,"args":options,"generation":Linux.state(peer.startup.disk).generation.get(ACCESS[kind],0)}
	return "Połączenie • "+kind+" • "+target

func endpoint(info: Dictionary) -> Node:
	if not is_instance_id_valid(info.id): return null
	var peer: Node = instance_from_id(info.id)
	if not is_same(peer.startup,info.boot) or not available(peer,ACCESS[info.kind]): return null
	if info.generation!=Linux.state(peer.startup.disk).generation.get(ACCESS[info.kind],0): return null
	if info.kind in ["ftp","ftps"] and Linux.value(peer.startup.disk,"vsftpd") not in [info.kind,"both"]: return null
	return peer

func login(secret: String) -> String:
	var pending := request
	request = {}
	var peer := endpoint(pending)
	if not peer: return "Połączenie utracone."
	var disk: Dictionary = peer.startup.disk
	var user: Dictionary = disk.users.get(pending.login,{})
	if not user or Media.Accounts.login_error(disk,user,secret):
		Media.log_event(disk,pending.kind+" • Odmowa logowania")
		return "Odmowa logowania."
	Media.log_event(disk,pending.kind+" • "+user.login+" z "+host.startup.disk.config.host)
	pending.salt = user.salt
	match pending.kind:
		"ansible": return automate(peer,user,pending.args)
		"openvpn":
			host.set_meta("lunaris_vpn",pending)
			return "tun0 • "+pending.name+" • Połączono"
	link = pending
	if link.kind=="ssh": return "SSH • hostname, whoami, ls, cat, systemctl status, sudo systemctl, exit"
	return ("Dokumenty" if link.kind=="sftp" else ("FTP • TLS" if link.kind=="ftps" else "FTP"))+" • ls, get PLIK, put PLIK, bye"

func automate(peer: Node,user: Dictionary,args: Dictionary) -> String:
	var module: String = args.get("-m","ping")
	if module in ["ping","ansible.builtin.ping"]: return peer.startup.disk.config.host+" | SUCCESS • pong"
	if module not in ["service","systemd","ansible.builtin.service","ansible.builtin.systemd"] or not "-a" in args:
		return "Dostępne moduły • ping, service, systemd."
	if not user.admin or not "-b" in args: return "Wymagane -b oraz uprawnienia sudo na hoście."
	var params := {}
	for item in args["-a"].split(" ",false):
		if item.count("=")!=1 or item.get_slice("=",0) not in ["name","state","enabled"]: return "Nieprawidłowy parametr."
		params[item.get_slice("=",0)] = item.get_slice("=",1)
	var unit := Linux.unit(params.get("name",""))
	var op: String = {"started":"start","stopped":"stop","restarted":"restart"}.get(params.get("state",""),"")
	if not op or params.get("enabled","yes") not in ["yes","no"] or unit not in Linux.UNITS: return "Sprawdź name, state i enabled."
	var disk: Dictionary = peer.startup.disk
	var before := Linux.status(disk,unit)
	var response := control(peer,unit,op)
	if response!=Linux.status(disk,unit) or not unit in disk.lunaris.installed: return "FAILED • "+response
	if params.has("enabled"): response = control(peer,unit,"enable" if params.enabled=="yes" else "disable")
	return ("SUCCESS" if before==response and op!="restart" else "CHANGED")+" • "+response

func remote(a: Array) -> String:
	if not a: return ""
	if a[0] in ["exit","bye","quit"]:
		link = {}
		return "Rozłączono."
	var peer := endpoint(link)
	var user: Dictionary = link.boot.disk.users.get(link.login,{})
	if not peer or user.get("salt")!=link.salt or user.get("disabled",false) or Media.Accounts.locked(link.boot.disk,user):
		link = {}
		return "Sesja wygasła."
	var disk: Dictionary = peer.startup.disk
	var ssh: bool = link.kind=="ssh"
	if ssh:
		if a[0]=="whoami": return user.login
		if a.slice(0,2)==["sudo","systemctl"]:
			if not user.admin: return "Brak uprawnień sudo na tym komputerze."
			var now := a.has("--now")
			a.erase("--now")
			if a.size()!=4: return "sudo systemctl start USŁUGA"
			return control(peer,Linux.unit(a[3]),a[2],now)
		if a[0] in ["hostname","systemctl","ip","ss","services"]: return inspect(peer,a)
		if a[0] in ["journalctl","tail"] and user.admin: return inspect(peer,a)
	var ftp: bool = link.kind in ["ftp","ftps"]
	var volume: Dictionary = disk.ftp_site if ftp else disk
	var folder: Dictionary = volume.root if ftp else Files.named(user.home,"Dokumenty")
	if not folder: return "Brak Dokumentów."
	var info := {"disk":disk,"media":volume,"account":user,"chain":[folder] if ftp else [user.home,folder]}
	if not Files.readable(info): return "Brak odczytu."
	if a[0]=="pwd": return "/srv/ftp" if ftp else "/home/"+user.login+"/Dokumenty"
	if a[0]=="ls":
		var rows := []
		for child in folder.items:
			if Files.readable(Files.Rights.child(info,child)): rows.append(child.name)
		return "\n".join(rows) if rows else "Pusty folder."
	if a.size()!=2 or not Files.valid_name(a[1]): return "Podaj nazwę pliku z Dokumentów."
	var name: String = a[1]
	var file := Files.named(folder,name)
	if ssh or a[0]=="get":
		if not file or file.kind=="folder" or not Files.readable(Files.Rights.child(info,file)): return "Brak pliku lub odczytu."
		if ssh: return file.text.left(4096) if a[0]=="cat" and file.kind=="text" else "Użyj cat PLIK."
	var local := Files.named(host.startup.disk.root,"Dokumenty")
	if a[0]=="get":
		var copy := file.duplicate(true)
		Files.Rights.owner(copy,Media.Accounts.current(host.startup.disk),true)
		var issue := Files.put(host,local,copy)
		return issue if issue else "Pobrano • "+name
	if a[0]=="put":
		var source := Files.named(local,name)
		if not source or source.kind=="folder" or not Files.readable(Files.locate(host,source)): return "Brak odczytu."
		if file or not Files.writable(info): return "Plik istnieje lub brak zapisu."
		if Files._count(volume.root if ftp else user.home)>=Files.MAX_ENTRIES or not Files.fits(volume,source): return "Brak miejsca."
		var copy := source.duplicate(true)
		Files.Rights.owner(copy,user,true)
		folder.items.append(copy)
		if peer.desktop and peer.desktop.shell: peer.desktop.shell.files_changed()
		return "Wysłano • "+name
	return "Użyj ls, get, put lub bye."
