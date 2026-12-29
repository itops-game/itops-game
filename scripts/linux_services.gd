extends RefCounted
## Simulated services only. Disk state survives a reboot, listeners do not.
const Config := preload("res://scripts/linux_config.gd")
const Files := preload("res://scripts/virtual_files.gd")
# Display label, protocol, port, editable field, default, description.
const UNITS := {
	"smbd":["Samba","TCP",445,"","","Publikuj katalogi poleceniem net usershare add."],
	"ssh":["OpenSSH / SFTP","TCP",22,"","","Logowanie do terminala i pliki w Dokumentach użytkownika."],
	"apache2":["Apache HTTP Server","TCP",80,"Tytuł strony","Apache • Intranet","Serwer HTTP. Domyślnie używa portu 80, tak jak Nginx."],
	"nginx":["Nginx","TCP",80,"Tytuł strony","Nginx • Intranet","Stronę otworzysz w przeglądarce gry po nazwie lub IPv4."],
	"dnsmasq":["dnsmasq","UDP",53,"Rekord A tego hosta","intranet.example","Rozwiązuje nazwę na adres tego hosta. Sprawdź przez dig."],
	"kea-dhcp4":["Kea DHCPv4","UDP",67,"Zakres adresów /24","100-199","Wymagany stały IPv4 z maską /24. Klient używa dhclient."],
	"vsftpd":["FTP / FTPS","TCP",21,"Tryb • ftp, ftps lub both","both","FTPS wymaga sesji TLS w symulacji. Oba tryby używają portu 21."],
	"rsyslog":["rsyslog","UDP",514,"","","Odbiera komunikaty logger. Odczyt przez tail /var/log/syslog."],
	"openvpn":["OpenVPN","UDP",1194,"","","Połącz się przez openvpn --remote HOST --auth-user-pass."],
	"wg-quick@wg0":["WireGuard","UDP",51820,"","","Dodaj sekcję [Peer] z adresem Endpoint na obu końcach."],
	"chrony":["Chrony / NTP","UDP",123,"","","Udostępnia czas gry. Na kliencie sprawdź chronyc sources."]
}
const ALIASES := {"samba":"smbd","sshd":"ssh","openssh-server":"ssh","sftp":"ssh","apache":"apache2","kea-dhcp4-server":"kea-dhcp4","syslog":"rsyslog","ftp":"vsftpd","ftps":"vsftpd","wireguard":"wg-quick@wg0","wg0":"wg-quick@wg0","openvpn-server@server":"openvpn","chronyd":"chrony"}
const PACKAGES := {"smbd":"samba","ssh":"openssh-server","wg-quick@wg0":"wireguard","kea-dhcp4":"kea-dhcp4-server"}
const TOOLS := ["ansible","ufw","iptables","lunaris-desktop"]

static func package(name: String) -> String:
	return PACKAGES.get(name,name)

const LEGACY := {"files":"smbd","remote":"ssh","web":"apache2","dns_service":"dnsmasq","dhcp_service":"kea-dhcp4","ftp":"vsftpd"}

static func unit(raw: String) -> String:
	var name := raw.to_lower().trim_suffix(".service")
	return ALIASES.get(name,name)

static func state(disk: Dictionary) -> Dictionary:
	if not disk.has("lunaris"):
		var enabled := []
		for key in LEGACY:
			if disk.config.get(key,false): enabled.append(LEGACY[key])
		disk.lunaris = {"installed":enabled.duplicate(),"enabled":enabled,"active":enabled.duplicate(),"values":{},"rules":{},"chains":[],"syslog":[],"failures":{},"peers":{},"generation":{}}
		if not disk.has("role_options"): disk.role_options = {}
	if not disk.lunaris.has("profiles"): disk.lunaris.profiles = {}
	if not disk.lunaris.has("files"):
		Config.install(disk)
		if "ufw" in disk.lunaris.installed: save_ufw(disk)
	return disk.lunaris

static func number(disk: Dictionary,name: String) -> int:
	return state(disk).live.get(name,{}).get("port",UNITS[name][2])

static func value(disk: Dictionary,name: String) -> String:
	return state(disk).values.get(name,UNITS[name][4])

static func active(disk: Dictionary,name: String) -> bool:
	return name in state(disk).active

static func publish(disk: Dictionary) -> void:
	var cfg: Dictionary = disk.config
	for key in LEGACY: cfg[key] = active(disk,LEGACY[key])
	cfg.web = cfg.web or active(disk,"nginx")
	cfg.ftp = cfg.ftp and value(disk,"vsftpd")!="ftps" and disk.lunaris.live.vsftpd.get("local_enable",false)
	if active(disk,"vsftpd") and not disk.has("ftp_site"):
		disk.ftp_site = {"root":Files.folder("FTP")}
	disk.role_options.web = value(disk,"nginx" if active(disk,"nginx") else "apache2")
	disk.role_options.dns_service = value(disk,"dnsmasq")
	disk.role_options.dhcp_service = value(disk,"kea-dhcp4")

static func log_line(disk: Dictionary,text: String) -> void:
	var data := state(disk)
	if not "rsyslog" in data.active or not data.live.get("rsyslog",{}).get("local",true): return
	data.syslog.push_front(Time.get_datetime_string_from_system(false,true)+" "+text.left(256))
	if data.syslog.size()>200: data.syslog.pop_back()

static func change(disk: Dictionary,name: String,action: String,now := false) -> String:
	var data := state(disk)
	if not name in UNITS: return "Nie znaleziono usługi • "+name
	if not name in data.installed: return "Nie znaleziono usługi • sudo apt install "+package(name)
	if action in ["enable","disable"]:
		if action=="enable" and not name in data.enabled: data.enabled.append(name)
		if action=="disable": data.enabled.erase(name)
		if not now: return ""
		action = "start" if action=="enable" else "stop"
	if action not in ["start","restart","stop","reload"]: return "Nieznana operacja systemctl."
	if action=="reload" and not name in data.active: return "Usługa nie działa."
	if action=="start" and name in data.active: return ""
	if action in ["stop","restart"]:
		data.active.erase(name)
		data.generation[name] = data.generation.get(name,0)+1
	var issue := ""
	if action!="stop":
		var parsed := Config.parse(disk,name,UNITS[name][2])
		if parsed.has("error"):
			issue = Config.PATHS[name]+" • "+parsed.error
		elif name=="kea-dhcp4" and not data.get("adapters",{}) and (disk.config.dhcp or disk.config.prefix!="24"):
			issue = "Najpierw ustaw stały adres IPv4 z maską /24."
		else:
			for other in data.active:
				if name!=other and UNITS[name][1]==UNITS[other][1] and parsed.port==number(disk,other):
					issue = "Port %d zajmuje %s." % [parsed.port,other]
		if not issue:
			if name=="smbd":
				disk.shares = disk.shares.filter(func(share): return not share.has("smb_conf"))+parsed.shares
			if name=="kea-dhcp4" and value(disk,name)!=parsed.value: disk.leases = {}
			if parsed.has("value"): data.values[name] = parsed.value
			data.live[name] = parsed
			if name in ["nginx","apache2"]: data.values[name] = Config.web_title(disk,name)
			if not name in data.active: data.active.append(name)
	if issue: data.failures[name] = issue
	else: data.failures.erase(name)
	publish(disk)
	return issue

static func reload_rules(disk: Dictionary,ufw_mode: bool) -> String:
	var data := state(disk)
	var key := "ufw" if ufw_mode else "iptables"
	var res := Config.read_rules(data.files[Config.PATHS[key]],ufw_mode)
	if res.has("error"): return res.error
	if ufw_mode:
		data.rules.clear()
		disk.config.smb_rule = false
		for rule in res.rules:
			if rule.key=="445/tcp": disk.config.smb_rule = rule.allow
			else: data.rules[rule.key] = rule.allow
	else: data.chains = res.rules
	return ""

static func save_ufw(disk: Dictionary) -> void:
	var data := state(disk)
	var rules := []
	if disk.config.smb_rule: rules.append({"key":"445/tcp","allow":true})
	for key in data.rules: rules.append({"key":key,"allow":data.rules[key]})
	data.files[Config.PATHS.ufw] = Config.rules_text(rules,true)

static func boot(disk: Dictionary) -> void:
	var data := state(disk)
	if data.has("temporary"):
		disk.config.merge(data.temporary,true)
		data.erase("temporary")
	var name_text: String = data.files.get("/etc/hostname","").strip_edges()
	if name_text and name_text.length()<=20 and ("a"+name_text.replace("-","")).is_valid_ascii_identifier(): disk.config.host = name_text
	data.active.clear()
	data.failures.clear()
	data.chains.clear()
	for fw in ["ufw","iptables"]:
		if fw not in data.installed: continue
		var issue := reload_rules(disk,fw=="ufw")
		if issue: data.failures[fw] = issue
	publish(disk)
	for name in data.enabled: change(disk,name,"start")
	log_line(disk,"systemd • Uruchomiono Lunaris")

static func port(name: String,disk := {}) -> String:
	return str(number(disk,name) if disk else UNITS[name][2])+"/"+UNITS[name][1].to_lower()

static func status(disk: Dictionary,name: String) -> String:
	var data := state(disk)
	if name not in UNITS or not name in data.installed: return name+" • not installed"
	var label := "active" if active(disk,name) else ("failed" if data.failures.has(name) else "inactive")
	return name+"    "+label+"    "+("enabled" if name in data.enabled else "disabled")+"    "+port(name,disk)+("    "+data.failures[name] if name in data.failures else "")

static func permits(disk: Dictionary,outgoing: bool,protocol: String,number: int) -> bool:
	var data := state(disk)
	var key := str(number)+"/"+protocol.to_lower()
	for rule in data.chains:
		if rule.outgoing==outgoing and rule.key==key: return rule.allow
	if outgoing or not disk.config.firewall: return true
	if key=="445/tcp": return disk.config.smb_rule
	return data.rules.get(key,key=="3702/udp")

static func ufw(disk: Dictionary,args: Array) -> String:
	var data := state(disk)
	if "ufw" not in data.installed: return "Brak pakietu • sudo apt install ufw"
	if not args or args[0]=="status":
		var lines := ["Status • "+("active" if disk.config.firewall else "inactive")]
		if disk.config.smb_rule: lines.append("445/tcp    ALLOW")
		for key in data.rules: lines.append(key+("    ALLOW" if data.rules[key] else "    DENY"))
		return "\n".join(lines)
	if args==["reload"]: return reload_rules(disk,true)
	if args.size()==1 and args[0] in ["enable","disable"]:
		disk.config.firewall = args[0]=="enable"
		return ""
	var remove: bool = args[0]=="delete"
	if remove: args = args.slice(1)
	if args.size()!=2 or args[0] not in ["allow","deny"]: return "ufw allow | deny | delete allow PORT/tcp"
	var key := " ".join(args.slice(1)).to_lower()
	if key in ["openssh","ssh"]: key = "22/tcp"
	if key in ["http","www"]: key = "80/tcp"
	if unit(key) in UNITS: key = port(unit(key),disk)
	var number := key.get_slice("/",0)
	if not number.is_valid_int() or int(number)<1 or int(number)>65535 or ("/" in key and key not in [number+"/tcp",number+"/udp"]): return "Sprawdź port i protokół."
	for target in [key] if "/" in key else [key+"/tcp",key+"/udp"]:
		if target=="445/tcp": disk.config.smb_rule = not remove and args[0]=="allow"
		elif remove: data.rules.erase(target)
		else: data.rules[target] = args[0]=="allow"
	save_ufw(disk)
	return ""

static func iptables(disk: Dictionary,args: Array) -> String:
	var rules: Array = state(disk).chains
	if not args or args[0] in ["-L","-S"]:
		var lines := ["iptables • INPUT / OUTPUT"]
		for rule in rules: lines.append(("OUTPUT" if rule.outgoing else "INPUT")+"    "+rule.key+("    ACCEPT" if rule.allow else "    DROP"))
		return "\n".join(lines)
	if args==["-F"]:
		rules.clear()
		return ""
	if args.size()!=8 or args[0] not in ["-A","-I","-D"] or args[1] not in ["INPUT","OUTPUT"] or args[2]!="-p" or args[3] not in ["tcp","udp"] or args[4]!="--dport" or not args[5].is_valid_int() or (int(args[5])<1 or int(args[5])>65535) or args[6]!="-j" or args[7] not in ["ACCEPT","DROP"]:
		return "iptables -A INPUT -p tcp --dport 80 -j ACCEPT"
	var rule := {"outgoing":args[1]=="OUTPUT","key":str(int(args[5]))+"/"+args[3],"allow":args[7]=="ACCEPT"}
	if args[0]=="-D": rules.erase(rule)
	elif rules.size()>=128: return "Limit 128 reguł."
	elif args[0]=="-I": rules.push_front(rule)
	else: rules.append(rule)
	return ""
