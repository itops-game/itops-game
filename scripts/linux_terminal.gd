extends RefCounted
## Terminal clients operate only on machines in the in-game network graph.
const Server := preload("res://scripts/server_roles.gd")
const Media := Server.Media
const Linux := Media.Linux
const Net := Server.Net
const Files := Media.Files
const Admin := preload("res://scripts/admin_commands.gd")
const Network := preload("res://scripts/linux_network.gd")
const ACL := preload("res://scripts/linux_acl.gd")
const ShellFiles := preload("res://scripts/linux_files.gd")
const Editor := preload("res://scripts/linux_editor.gd")
const Config := Linux.Config
var editor: Editor
var local_editor: Editor
const ACCESS := {"ssh":"ssh","ansible":"ssh","sftp":"ssh","ftp":"vsftpd","ftps":"vsftpd","openvpn":"openvpn"}
const HELP := [
	"systemctl list-unit-files    systemctl status nginx    ss -lntu",
	"sudo systemctl enable --now nginx    sudo systemctl stop nginx",
	"sysctl net.ipv4.ip_forward    sudo iptables -t nat -L    sudo iptables -L FORWARD",
	"sudo ufw allow 80/tcp    ufw status    sudo iptables -L",
	"sudo nano /etc/nginx/sites-available/default    nginx -t",
	"ssh LOGIN@HOST    sftp LOGIN@HOST    ftp LOGIN@HOST    ftps LOGIN@HOST",
	"ansible HOST -u LOGIN -k -m ping    journalctl -u ssh",
	"logger -n HOST zdarzenie    tail /var/log/syslog    chronyc sources",
	"openvpn --remote HOST --auth-user-pass    sudo wg-quick up wg0",
	"sudo vim /etc/wireguard/wg0.conf    wg show    lunactl files"
]
var host: Node
var request := {}
var link := {}

func _init(machine: Node) -> void:
	host = machine
	editor = Editor.new(host)

func prompt() -> String:
	if editor.mode: return editor.mode
	if request.has("wifi"): return "Hasło Wi-Fi • "+request.wifi+"> "
	if request: return "Hasło do gry • "+request.login+"@"+request.name+"> "
	if link: return link.login+"@"+link.name+":~$ " if link.kind=="ssh" else link.kind+"> "
	return ""

func editor_key(session: RefCounted,event: InputEventKey) -> void:
	if local_editor:
		var user: Dictionary = link.boot.disk.users.get(link.login,{})
		if not endpoint(link) or user.get("salt")!=link.salt or not user.get("admin",false) or user.get("disabled",false) or Media.Accounts.locked(link.boot.disk,user):
			editor = local_editor
			local_editor = null
			link = {}
			result(session,"SSH • Sesja wygasła. Zdalny bufor zamknięty.")
			return
	editor.key(event)
	if local_editor and not editor.mode:
		editor = local_editor
		local_editor = null

static func result(session: RefCounted,message: String) -> void:
	for line in message.split("\n"): session.history.append(line)
	session.history = session.history.slice(-200)
	if session.host.desktop and session.host.desktop.shell: session.host.desktop.shell.files_changed()

static func renew_clients(machine: Node) -> void:
	if machine.startup.disk.config.dhcp_service:
		for client in Server.peers(machine,false):
			if Media.managed(client):
				for dev in client.startup.disk.lunaris.adapters:
					if Media.adapter(client,dev).dhcp and Media.carrier(client,dev): Server.renew(client,dev)
			elif client.startup.disk.config.dhcp: Server.renew(client)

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
	if a==["list","--installed"]:
		var list := ["nano","vim","iproute2","network-manager","acl"]
		for name in data.installed: list.append(Linux.package(name))
		list.sort()
		return "\n".join(list)
	if a.size()>=2 and a[0]=="search":
		var matches := []
		if a[1].to_lower() in "acl": matches.append("acl  [installed]")
		for name in Linux.UNITS.keys()+Linux.TOOLS:
			if a[1].to_lower() in Linux.package(name) or a[1].to_lower() in name:
				matches.append(Linux.package(name)+("  [installed]" if name in data.installed else ""))
		return "\n".join(matches) if matches else "Brak pakietu."
	if a!=["update"] and (a.size()<2 or a[0] not in ["install","remove"]): return "apt update | install | remove PAKIET | list --installed | search NAZWA"
	var names := []
	for item in a.slice(1):
		if item=="acl" and a[0]=="install": continue
		var unit := Linux.unit(item)
		if unit not in Linux.UNITS and unit not in Linux.TOOLS: return "Brak pakietu • "+item
		if unit not in names: names.append(unit)
	if a[0]=="install" and not names: return "acl • już zainstalowany"
	if a[0]!="remove":
		if not Media.uplink(machine,disk.config) or not Net.address(machine): return "apt • Brak internetu. Sprawdź ip addr i ip route."
		if not Net.Firewall.permits(machine,true,0,"UDP",53,disk.config.dns) or not Net.Firewall.permits(machine,true,0,"TCP",443,""): return "apt • Zapora blokuje DNS lub HTTPS."
		if a[0]=="update":
			data.updated = Time.get_datetime_string_from_system()
			return "Hit:1 https://packages.lunaris.example stable InRelease\nListy pakietów aktualne."
	if a[0]=="install" and disk.has("gb"):
		var needed := 0
		for unit in names:
			if unit not in data.installed: needed += Files.apt_bytes(unit)
		if needed>0 and needed>Files.available_bytes(disk): return "apt • Brak miejsca na dysku. Potrzeba "+Files.size_text(needed)+"."
	var output := []
	for unit in names:
		var label := Linux.package(unit)
		if a[0]=="install":
			if unit in data.installed:
				output.append(label+" • już zainstalowany")
				continue
			Config.unpack(disk,unit)
			data.installed.append(unit)
			output.append("Zainstalowano "+label)
			if unit=="ufw": Linux.reload_rules(disk,true)
			if unit=="lunaris-desktop": output.append("Wpisz exit i zaloguj się ponownie.")
		else:
			if unit not in data.installed:
				output.append(label+" • brak pakietu")
				continue
			if unit in Linux.UNITS: Linux.change(disk,unit,"disable",true)
			if unit=="ufw": disk.config.firewall = false
			if unit=="iptables": Linux.Routing.reset(data)
			data.installed.erase(unit)
			output.append("Usunięto "+label)
	Media.log_event(disk,"apt • "+" ".join(a))
	return "\n".join(output)

static func inspect(machine: Node,a: Array) -> String:
	var disk: Dictionary = machine.startup.disk
	var data := Linux.state(disk)
	var lines := PackedStringArray()
	var cmd: String = a[0]
	match cmd:
		"systemctl","services":
			if a.size()<=1 or a[1] in ["list-units","list-unit-files","--type=service","status"] and a.size()==2:
				for unit in Linux.UNITS:
					if unit in data.installed: lines.append(Linux.status(disk,unit))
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
				lines.append("%s       0.0.0.0:%d       %s" % [spec[1],Linux.number(disk,unit),unit])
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
	if editor.mode: return true
	if request.has("wifi"):
		var ssid: String = request.wifi
		request = {}
		result(session,Network.run(host,["nmcli","dev","wifi","connect",ssid,"password",line]))
		return true
	if request:
		result(session,login(line))
		return true
	var a := Admin.words(line.strip_edges(),true)
	if link:
		result(session,remote(a))
		return true
	if not a: return line.strip_edges().is_empty()
	if a.size() in [6,7] and a[0]=="echo" and a.slice(2,5)==["|","sudo","tee"] and (a.size()==6 or a[5]=="-a"):
		a = ["sudo","echo",a[1],">>" if a.size()==7 else ">",a[-1]]
	var sudo: bool = a[0]=="sudo"
	if sudo: a.pop_front()
	if not a: return false
	var cmd: String = a[0]
	var disk: Dictionary = session.disk
	if cmd in ["logout","exit"] and host.desktop and host.desktop.tty:
		host.desktop.sign_out()
		return true
	if cmd in ["reboot","poweroff","shutdown"]:
		if sudo: host.desktop.authorize(cmd,host.finish_bios.bind(true) if cmd=="reboot" else host.press_power)
		else: result(session,"Wymagane sudo.")
		return true
	if cmd=="dhclient" and not sudo and not disk.config.dhcp:
		result(session,"Wymagane sudo.")
		return true
	if cmd in ["getfacl","setfacl"] or cmd in Network.VERBS or cmd in ShellFiles.COMMANDS and not (cmd=="tail" and a.back()=="/var/log/syslog"):
		if sudo:
			var title := "nmcli • Wi-Fi" if cmd=="nmcli" and "password" in a else " ".join(a).left(80)
			host.desktop.authorize("sudo • "+title,utility.bind(session,a,true))
		elif cmd in Network.VERBS and Network.needs_root(a): result(session,"Wymagane sudo.")
		else: utility(session,a,false)
		return true
	if cmd in ["uname","date","history"]:
		if cmd=="uname": result(session,"Linux "+disk.config.host+" Lunaris 24 LTS x86_64")
		elif cmd=="date": result(session,Time.get_datetime_string_from_system(false,true))
		else: result(session,"\n".join(host.desktop.tty.commands) if host.desktop and host.desktop.tty else "Historia dostępna w tty1.")
		return true
	if cmd in ["apt","apt-get"] and a.size()>1 and a[1] in ["list","search"]:
		result(session,packages(host,a.slice(1)))
		return true
	var package: String = {"iptables-save":"iptables","iptables-restore":"iptables","wg":"wg-quick@wg0","wg-quick":"wg-quick@wg0","openvpn":"openvpn","chronyc":"chrony"}.get(cmd,"")
	if a.slice(0,2)==["net","usershare"] and a.back()!="help": package = "smbd"
	if package and package not in disk.lunaris.installed:
		result(session,"Brak pakietu • sudo apt install "+Linux.package(package))
		return true
	if cmd=="lunactl":
		if a.size()==1: result(session,"\n".join(HELP))
		elif a[1]=="files":
			for name in Config.PATHS: session.history.append(name+"    "+Config.PATHS[name])
		else: result(session,"Edytuj plik przez sudo nano lub sudo vim. Lista • lunactl files")
		return true
	var checks := {"nginx":"nginx","sshd":"ssh","apachectl":"apache2","apache2ctl":"apache2","testparm":"smbd","dnsmasq":"dnsmasq","kea-dhcp4":"kea-dhcp4","rsyslogd":"rsyslog"}
	if cmd in checks:
		var name: String = checks[cmd]
		var parsed := Config.parse(disk,name,Linux.UNITS[name][2])
		result(session,parsed.get("error","Składnia OK • "+Config.PATHS[name]))
		return true
	if cmd in ["nano","vim","vi","cd","pwd","ls","cat"] and a.back()!="/var/lib/kea/kea-leases4.csv":
		if sudo: host.desktop.authorize("sudo • "+" ".join(a).left(80),edit.bind(session,a))
		else: result(session,editor.command(a,false))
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
	if cmd not in ["systemctl","ufw","iptables","apt","apt-get","iptables-save","iptables-restore","wg-quick","service"]: return false
	if not sudo:
		result(session,"Wymagane sudo.")
		return true
	host.desktop.authorize("sudo • "+" ".join(a).left(80),apply.bind(session,a))
	return true

func utility(session: RefCounted,a: Array,root: bool) -> void:
	if not is_same(host.startup,session.boot): return
	var message: String
	if a[0] in ["getfacl","setfacl"]:
		message = ACL.run(editor,a,root)
		if message.begins_with("Zapisano ACL"): Media.log_event(session.disk,message)
	elif a.size()==6 and a.slice(0,2)==["nmcli","--ask"] and a[2] in ["dev","device"] and a.slice(3,5)==["wifi","connect"]:
		if Media.has_radio(host) and Media.Wifi.lookup(host,a[5]).get("mode","open")!="open":
			request = {"wifi":a[5]}
			return
		message = Network.run(host,["nmcli","dev","wifi","connect",a[5]])
	elif a[0] in Network.VERBS: message = Network.run(host,a)
	else: message = ShellFiles.run(editor,a,root)
	if message: result(session,message)
	elif host.desktop and host.desktop.shell: host.desktop.shell.files_changed()

func edit(session: RefCounted,a: Array) -> void:
	if is_same(host.startup,session.boot): result(session,editor.command(a,true))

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
		"ufw","iptables","iptables-save","iptables-restore": message = firewall_command(disk,cmd,a)
		"wg-quick":
			if a.size()==2 and a[1]=="wg0" and a[0] in ["up","down"]:
				message = control(host,"wg-quick@wg0","start" if a[0]=="up" else "stop")
	result(session,message)

static func firewall_command(disk: Dictionary,cmd: String,a: Array) -> String:
	var message := "Sprawdź składnię polecenia."
	match cmd:
		"ufw","iptables":
			message = Linux.ufw(disk,a) if cmd=="ufw" else Linux.iptables(disk,a)
			if not message:
				Media.log_event(disk,cmd+" • "+" ".join(a))
				message = "Zapisano reguły."
		"iptables-save":
			var body := Linux.Routing.save(disk.lunaris)
			if not a: message = body
			elif a==[">",Config.PATHS.iptables]:
				disk.lunaris.files[Config.PATHS.iptables] = body
				message = "Zapisano reguły."
		"iptables-restore":
			if a==["<",Config.PATHS.iptables] or a==[Config.PATHS.iptables]:
				message = Linux.reload_rules(disk,false)
				if not message: message = "Wczytano reguły."
	return message

func available(peer: Node,unit: String,target := "") -> bool:
	if not is_instance_valid(peer) or peer.startup.get("mode")!="system": return false
	var disk: Dictionary = peer.startup.disk
	if not Media.Accounts.is_unix(disk) or not Linux.active(disk,unit): return false
	var spec: Array = Linux.UNITS[unit]
	var nearby := Server.peers(host)
	if peer not in nearby or (unit!="openvpn" and not Server.routed(host,peer,nearby,target)): return false
	var number := Linux.number(disk,unit)
	var source := Net.source_ip(host,peer,target)
	if unit=="chrony" and not Config.contains_ip(disk.lunaris.live.chrony.get("allow",""),source): return false
	if not Net.allowed(host,peer,spec[1],number,target): return false
	return Net.Firewall.permits(host,true,0,spec[1],number,Net.address(peer)) and Net.Firewall.permits(peer,false,0,spec[1],number,source)

func network(a: Array) -> String:
	var disk: Dictionary = host.startup.disk
	match a[0]:
		"dig","nslookup":
			var peer := Server.resolve(host,a[-1])
			return Net.remote_ip(host,peer) if peer else "Nie znaleziono hosta."
		"ping":
			var peer := Server.resolve(host,a[-1])
			return Net.ping(host,Net.remote_ip(host,peer) if peer and Media.ipv4(a[-1])<0 else a[-1])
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
				var port := 514
				start = 3
				if a.size()>=6 and a[3]=="-P":
					port = int(a[4])
					start = 5
				if port!=Linux.number(dest.startup.disk,"rsyslog"): return "Syslog • Sprawdź port."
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
	var port: int = Linux.UNITS[ACCESS[kind]][2]
	if kind=="ansible":
		if a.size()<2: return "ansible HOST -u LOGIN -k -m ping"
		var inv := Config.inventory(host.startup.disk.lunaris.files,a[1])
		if inv.has("error"): return inv.error
		target = inv.get("ansible_host",a[1])
		account = inv.get("ansible_user",account)
		port = int(inv.get("ansible_port",22))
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
		if a.size()>3 and a[3].is_valid_int(): port = int(a[3])
	elif a.size()==4 and kind in ["sftp","ssh"] and a[1] in ["-P","-p"]:
		target = a[3]
		port = int(a[2])
	elif a.size()==3 and kind in ["ftp","ftps"]:
		target = a[1]
		port = int(a[2])
	elif a.size()==2: target = a[1]
	if "@" in target:
		account = target.get_slice("@",0)
		target = target.get_slice("@",1)
	var peer := Server.resolve(host,target)
	if not available(peer,ACCESS[kind],target): return "Usługa niedostępna. Sprawdź sieć i zaporę."
	var disk: Dictionary = peer.startup.disk
	if port!=Linux.number(disk,ACCESS[kind]): return "Brak usługi na tym porcie."
	var cfg: Dictionary = disk.lunaris.live[ACCESS[kind]]
	if ACCESS[kind]=="ssh":
		if not cfg.get("passwordauthentication",true) or cfg.has("allowusers") and account not in cfg.allowusers.split(" ",false): return "sshd • Odmowa dostępu."
		if kind=="sftp" and not cfg.has("subsystem"): return "Podsystem SFTP jest wyłączony."
	if ACCESS[kind]=="vsftpd" and not cfg.get("local_enable",false): return "Logowanie lokalne wyłączone."
	if kind in ["ftp","ftps"] and Linux.value(peer.startup.disk,"vsftpd") not in [kind,"both"]:
		return "Tryb odrzucony przez vsftpd."
	request = {"target":target,"id":peer.get_instance_id(),"boot":peer.startup,"name":peer.startup.disk.config.host,"login":account,"kind":kind,"args":options,"generation":Linux.state(peer.startup.disk).generation.get(ACCESS[kind],0)}
	return "Połączenie • "+kind+" • "+target

func endpoint(info: Dictionary) -> Node:
	if not is_instance_id_valid(info.id): return null
	var peer: Node = instance_from_id(info.id)
	if not is_same(peer.startup,info.boot) or not available(peer,ACCESS[info.kind],info.target): return null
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
	if link.kind=="ssh": return "SSH • hostname, whoami, ls, cat, sudo nano, sudo vim, sudo systemctl, exit"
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
		if a.size()==3 and a[0]=="sudo" and a[1] in ["nano","vim","vi","cat","ls"]:
			if not user.admin: return "Brak uprawnień sudo na tym komputerze."
			var remote_editor := Editor.new(peer)
			remote_editor.remote = link.name
			var path := remote_editor.resolve(a[2])
			if not (path=="/etc" or path.begins_with("/etc/") or path.begins_with("/var/www/")): return "Podaj ścieżkę w /etc lub /var/www."
			var reply := remote_editor.command(a.slice(1),true)
			if remote_editor.mode:
				local_editor = editor
				editor = remote_editor
			return reply
		if a.slice(0,2)==["sudo","systemctl"]:
			if not user.admin: return "Brak uprawnień sudo na tym komputerze."
			var now := a.has("--now")
			a.erase("--now")
			if a.size()!=4: return "sudo systemctl start USŁUGA"
			return control(peer,Linux.unit(a[3]),a[2],now)
		var elevated: bool = a[0]=="sudo"
		var args := a.slice(1) if elevated else a
		if args and args[0] in ["iptables","iptables-save","iptables-restore"]:
			if not elevated or not user.admin: return "Wymagane sudo administratora."
			if "iptables" not in disk.lunaris.installed: return "Brak pakietu • sudo apt install iptables"
			return firewall_command(disk,args[0],args.slice(1))
		if args and args[0] in Network.VERBS:
			if elevated and not user.admin: return "Brak uprawnień sudo na tym komputerze."
			if not elevated and (Network.needs_root(args) or args[0]=="dhclient"): return "Wymagane sudo."
			return Network.run(peer,args)
		if a[0] in ["systemctl","ss","services"]: return inspect(peer,a)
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
		if ftp and not disk.lunaris.live.vsftpd.get("write_enable",false): return "vsftpd • Zapis wyłączony."
		var source := Files.named(local,name)
		if not source or source.kind=="folder" or not Files.readable(Files.locate(host,source)): return "Brak odczytu."
		if file or not Files.writable(info): return "Plik istnieje lub brak zapisu."
		if Files._count(volume.root if ftp else user.home)>=Files.MAX_ENTRIES or not Files.fits(volume,source): return "Brak miejsca."
		var copy := source.duplicate(true)
		Files.Rights.owner(copy,user,true)
		Files.Rights.inherit_acl(folder,copy)
		folder.items.append(copy)
		if peer.desktop and peer.desktop.shell: peer.desktop.shell.files_changed()
		return "Wysłano • "+name
	return "Użyj ls, get, put lub bye."
