extends RefCounted
## Only the virtual disk. No filesystem calls or host processes.
const Files := preload("res://scripts/virtual_files.gd")
const PATHS := {
	"smbd":"/etc/samba/smb.conf","ssh":"/etc/ssh/sshd_config",
	"nginx":"/etc/nginx/sites-available/default","apache2":"/etc/apache2/sites-available/000-default.conf",
	"dnsmasq":"/etc/dnsmasq.conf","kea-dhcp4":"/etc/kea/kea-dhcp4.conf",
	"vsftpd":"/etc/vsftpd.conf","rsyslog":"/etc/rsyslog.conf",
	"openvpn":"/etc/openvpn/server/server.conf","wg-quick@wg0":"/etc/wireguard/wg0.conf",
	"chrony":"/etc/chrony/chrony.conf","ansible":"/etc/ansible/hosts",
	"ufw":"/etc/ufw/user.rules","iptables":"/etc/iptables/rules.v4"
}
const NGINX := "/etc/nginx/nginx.conf"
const APACHE := "/etc/apache2/apache2.conf"
const ALIASES := {
	"/etc/nginx/sites-enabled/default":"/etc/nginx/sites-available/default",
	"/etc/apache2/sites-enabled/000-default.conf":"/etc/apache2/sites-available/000-default.conf"
}
const LIMIT := 16384

const EXTRA := {
	"nginx":[NGINX,"/var/www/nginx/index.html"],
	"apache2":[APACHE,"/var/www/html/index.html"],
	"ansible":["/etc/ansible/ansible.cfg"]
}

static func install(disk: Dictionary) -> void:
	var data: Dictionary = disk.lunaris
	data.files = {"/etc/hostname":disk.config.host+"\n","/etc/resolv.conf":"nameserver "+disk.config.dns+"\n","/etc/os-release":"NAME=Lunaris\nVERSION_ID=24\n"}
	data.live = {}
	data.generation = data.get("generation",{})
	for unit in data.installed: unpack(disk,unit)

static func unpack(disk: Dictionary,unit: String) -> void:
	if not PATHS.has(unit): return
	var data: Dictionary = disk.lunaris
	var old: Dictionary = data.values
	var scope: PackedStringArray = old.get("kea-dhcp4","100-199").split("-")
	var base: String = disk.config.ip.get_basename()
	var mode: String = old.get("vsftpd","both")
	var templates := {
		PATHS.smbd:"[global]\n   workgroup = WORKGROUP\n   usershare max shares = 100\n\n# [Dane]\n#    path = /srv/zespol\n#    valid users = @users\n#    read only = yes\n",
		PATHS.ssh:"Port 22\nPasswordAuthentication yes\nSubsystem sftp internal-sftp\n# AllowUsers technik\n",
		NGINX:"events {\n}\nhttp {\n    include /etc/nginx/sites-enabled/*;\n}\n",
		PATHS.nginx:"server {\n    listen 80;\n    server_name _;\n    root /var/www/nginx;\n    index index.html;\n}\n",
		APACHE:"IncludeOptional sites-enabled/*.conf\n",
		PATHS.apache2:"<VirtualHost *:80>\n    ServerName localhost\n    DocumentRoot /var/www/html\n</VirtualHost>\n",
		"/var/www/nginx/index.html":"<title>"+old.get("nginx","Nginx • Intranet")+"</title>\n",
		"/var/www/html/index.html":"<title>"+old.get("apache2","Apache • Intranet")+"</title>\n",
		PATHS.dnsmasq:"port=53\n# Nazwa wskazuje na ten host\nhost-record="+old.get("dnsmasq","intranet.example")+"\n",
		PATHS["kea-dhcp4"]:'{\n  "Dhcp4": {\n    "subnet4": [{\n      "subnet": "%s.0/24",\n      "pools": [{"pool": "%s.%s - %s.%s"}]\n    }]\n  }\n}\n' % [base,base,scope[0],base,scope[1]],
		PATHS.vsftpd:"listen=YES\nlisten_port=21\nlocal_enable=YES\nwrite_enable=YES\nssl_enable="+("NO" if mode=="ftp" else "YES")+"\nforce_local_logins_ssl="+("YES" if mode=="ftps" else "NO")+"\n",
		PATHS.rsyslog:'module(load="imudp")\ninput(type="imudp" port="514")\n*.* /var/log/syslog\n',
		PATHS.openvpn:"port 1194\nproto udp\ndev tun\nserver 10.8.0.0 255.255.255.0\n",
		PATHS["wg-quick@wg0"]:"[Interface]\nListenPort = 51820\n\n# [Peer]\n# Endpoint = nas:51820\n",
		PATHS.chrony:"allow 0.0.0.0/0\nport 123\n",
		PATHS.ansible:"[servers]\n# storage ansible_host=nas ansible_user=technik\n",
		"/etc/ansible/ansible.cfg":"[defaults]\ninventory = /etc/ansible/hosts\n",
		PATHS.ufw:"*filter\nCOMMIT\n",PATHS.iptables:"*filter\nCOMMIT\n"
	}
	for file in [PATHS[unit]]+EXTRA.get(unit,[]):
		if not data.files.has(file): data.files[file] = templates[file]

static func path(raw: String,cwd: String,home: String) -> String:
	if raw=="~" or raw.begins_with("~/"): raw = home+raw.substr(1)
	if not raw.begins_with("/"): raw = cwd+"/"+raw
	var parts := PackedStringArray()
	for part in raw.split("/",false):
		if part=="..":
			if parts: parts.remove_at(parts.size()-1)
		elif part!=".": parts.append(part)
	var full := "/"+"/".join(parts)
	return ALIASES.get(full,full)

static func clean(text: String) -> PackedStringArray:
	var lines := PackedStringArray()
	for raw in text.split("\n"):
		var line := raw.get_slice("#",0).strip_edges()
		if line: lines.append(line)
	return lines

static func error(message: String) -> Dictionary:
	return {"error":message}

static func ipv4(ip: String) -> bool:
	var parts := ip.split(".")
	if parts.size()!=4: return false
	for part in parts:
		if not part.is_valid_int() or int(part)<0 or int(part)>255: return false
	return true

static func cidr(value: String) -> bool:
	var parts := value.split("/")
	return parts.size()==2 and ipv4(parts[0]) and parts[1].is_valid_int() and int(parts[1]) in range(33)

static func contains_ip(network: String,ip: String) -> bool:
	if not cidr(network) or not ipv4(ip): return false
	var bits := int(network.get_slice("/",1))
	for i in 4:
		var shift := 8-clampi(bits-8*i,0,8)
		if (int(network.get_slice("/",0).get_slice(".",i))>>shift)!=(int(ip.get_slice(".",i))>>shift): return false
	return true

static func kea(disk: Dictionary,text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text)!=OK: return error("JSON • wiersz %d • %s" % [json.get_error_line()+1,json.get_error_message()])
	var node = json.data
	for key in ["Dhcp4","subnet4"]:
		if not node is Dictionary or not node.has(key): return error("Brak "+key)
		node = node[key]
	if not node is Array or node.size()!=1 or not node[0] is Dictionary: return error("Wymagana jedna podsieć.")
	var base: String = disk.config.ip.get_basename()
	if disk.lunaris.get("adapters",{}):
		base = ""
		for p in disk.lunaris.adapters.values():
			if not p.dhcp and p.prefix=="24" and node[0].get("subnet")==p.ip.get_basename()+".0/24": base = p.ip.get_basename()
		if not base: return error("Wybierz podsieć interfejsu ze stałym IPv4 /24.")
	elif node[0].get("subnet")!=base+".0/24": return error("Oczekiwano podsieci "+base+".0/24.")
	var pools = node[0].get("pools")
	if not pools is Array or pools.size()!=1 or not pools[0] is Dictionary: return error("Wymagana jedna pula.")
	var pair := str(pools[0].get("pool","")).replace(" ","").split("-")
	if pair.size()!=2: return error("Sprawdź zakres pool.")
	for addr in pair:
		if not ipv4(addr) or addr.get_basename()!=base or int(addr.get_extension()) not in range(2,255): return error("Adres poza zakresem podsieci.")
	if int(pair[0].get_extension())>int(pair[1].get_extension()): return error("Odwrócony zakres pool.")
	var result := {"network":base,"value":pair[0].get_extension()+"-"+pair[1].get_extension()}
	var options = node[0].get("option-data",json.data.Dhcp4.get("option-data",[]))
	if not options is Array: return error("Sprawdź option-data.")
	for opt in options:
		if not opt is Dictionary: return error("Sprawdź option-data.")
		if opt.get("name")!="routers" and opt.get("code")!=3: continue
		var gateway := str(opt.get("data","")).strip_edges()
		if not ipv4(gateway) or gateway.get_basename()!=base or int(gateway.get_extension()) not in range(1,255):
			return error("Brama DHCP musi należeć do podsieci.")
		result.gateway = gateway
	return result

static func web_title(disk: Dictionary,name: String) -> String:
	var data: Dictionary = disk.lunaris
	var page: String = data.files.get(data.live.get(name,{}).get("page",""),"")
	if not page: return "404 • Not Found"
	if "<title>" in page and "</title>" in page: return page.get_slice("<title>",1).get_slice("</title>",0).left(80)
	return page.strip_edges().get_slice("\n",0).left(80)

static func site(files: Dictionary,name: String,lines: PackedStringArray) -> Dictionary:
	var nginx := name=="nginx"
	var main: String = NGINX if nginx else APACHE
	if clean(files[main])!=clean("events {\n}\nhttp {\ninclude /etc/nginx/sites-enabled/*;\n}" if nginx else "IncludeOptional sites-enabled/*.conf"):
		return error("Sprawdź dyrektywę include i bloki w "+main)
	if lines.size()<3 or lines[-1]!=("}" if nginx else "</VirtualHost>"): return error("Niedomknięta konfiguracja witryny.")
	var cfg := {"index":"index.html"}
	if nginx:
		if lines[0].replace(" ","")!="server{": return error("Brak bloku server.")
	else:
		if not lines[0].begins_with("<VirtualHost *:") or not lines[0].ends_with(">"): return error("Brak VirtualHost.")
		cfg.port = lines[0].get_slice(":",1).trim_suffix(">")
	for i in range(1,lines.size()-1):
		var line := lines[i]
		if nginx and not line.ends_with(";"): return error("Brak średnika • "+line)
		var pair := line.trim_suffix(";").split(" ",false,1)
		if pair.size()!=2: return error("Niepełna dyrektywa • "+line)
		var key := pair[0].to_lower()
		if key not in (["listen","server_name","root","index"] if nginx else ["documentroot","servername","directoryindex"]): return error("Nieznana dyrektywa • "+key)
		var value := pair[1].strip_edges().trim_prefix('"').trim_suffix('"')
		match key:
			"listen": cfg.port = value.get_slice(" ",0)
			"root","documentroot": cfg.root = value
			"server_name","servername": cfg.hostname = value
			"index","directoryindex": cfg.index = value
	if not cfg.has("port") or not cfg.get("root","").begins_with("/var/www/") or not Files.valid_name(cfg.index): return error("Sprawdź port i katalog w /var/www/.")
	cfg.page = cfg.root.trim_suffix("/")+"/"+cfg.index
	return cfg

static func samba(disk: Dictionary,lines: PackedStringArray) -> Dictionary:
	var sections := {}
	var section := ""
	for line in lines:
		if line.begins_with("[") and line.ends_with("]"):
			section = line.substr(1,line.length()-2)
			if not Files.valid_name(section) or sections.has(section): return error("Nieprawidłowa sekcja • "+section)
			sections[section] = {}
		else:
			var key := line.get_slice("=",0).strip_edges().to_lower()
			if not section or "=" not in line or key not in (["workgroup","usershare max shares"] if section=="global" else ["path","valid users","read only","writable"]): return error("Sprawdź sekcję i wpis • "+line)
			sections[section][key] = line.get_slice("=",1).strip_edges()
	if not sections.has("global"): return error("Brak [global].")
	var shares := []
	var max_shares: String = sections.global.get("usershare max shares","0")
	if not max_shares.is_valid_int() or int(max_shares)<0: return error("Sprawdź usershare max shares.")
	var folders := []
	for label in sections:
		if label=="global": continue
		var conf: Dictionary = sections[label]
		var folder := {}
		var dir: String = conf.get("path","")
		if dir=="/srv/zespol" or dir.begins_with("/srv/zespol/"):
			folder = disk.shared
			for part in dir.trim_prefix("/srv/zespol").split("/",false): folder = Files.named(folder,part)
		elif dir.begins_with("/home/"):
			folder = disk.users.get(dir.get_slice("/",2),{}).get("home",{})
			for part in dir.split("/",false).slice(2): folder = Files.named(folder,part)
		if folder.get("kind")!="folder" or folders.any(func(f):return is_same(f,folder)): return error("Sprawdź path • "+label)
		for share in disk.shares:
			if not share.has("smb_conf") and (share.name.to_lower()==label.to_lower() or is_same(share.folder,folder)): return error("Konflikt z usershare • "+label)
		folders.append(folder)
		var grants := {}
		if conf.get("read only","yes") not in ["yes","no"] or conf.get("writable","no") not in ["yes","no"]: return error("Wpisz yes lub no.")
		var level := 2 if conf.get("read only")=="no" or conf.get("writable")=="yes" else 1
		for login in conf.get("valid users","@users").replace(","," ").split(" ",false):
			if login.begins_with("@") and login.substr(1) in Files.Rights.Groups.names(disk): grants[login] = level
			elif disk.users.has(login): grants[disk.users[login].identity] = level
			else: return error("Nieznane konto lub grupa • "+login)
		if not grants: return error("Brak valid users.")
		shares.append({"folder":folder,"name":label,"grants":grants,"smb_conf":true,"system":true})
	return {"shares":shares,"limit":int(max_shares),"workgroup":sections.global.get("workgroup","WORKGROUP")}

static func parse(disk: Dictionary,name: String,default_port: int) -> Dictionary:
	var files: Dictionary = disk.lunaris.files
	if name not in disk.lunaris.installed: return error("Brak pakietu • "+name)
	var text: String = files[PATHS[name]]
	var lines := clean(text)
	if not lines: return error("Pusta konfiguracja.")
	var result := {}
	match name:
		"smbd": result = samba(disk,lines)
		"kea-dhcp4": result = kea(disk,text)
		"nginx","apache2": result = site(files,name,lines)
		"rsyslog":
			for line in lines:
				if line.begins_with('input(type="imudp" port="') and line.ends_with('")'):
					result.port = line.get_slice('"',3)
				elif line not in ['module(load="imudp")','*.* /var/log/syslog']: return error("Sprawdź wpis • "+line)
			if not result.has("port") or 'module(load="imudp")' not in lines: return error("Brak wejścia imudp.")
			result.local = "*.* /var/log/syslog" in lines
		"wg-quick@wg0":
			if lines[0]!="[Interface]": return error("Brak [Interface].")
			result.peers = {}
			var peer := false
			for line in lines.slice(1):
				if line=="[Peer]" and not peer:
					peer = true
					continue
				var key := line.get_slice("=",0).strip_edges()
				var val := line.get_slice("=",1).strip_edges()
				if not peer and key=="ListenPort" and not result.peers: result.port = val
				elif peer and key=="Endpoint" and val.count(":")==1 and val.get_slice(":",0) and valid_port(val.get_slice(":",1)):
					result.peers[val.get_slice(":",0).to_lower()] = int(val.get_slice(":",1))
					peer = false
				else: return error("Sprawdź wpis • "+line)
			if peer: return error("Brak Endpoint w [Peer].")
		_:
			var allowed: Array = {
				"ssh":["port","passwordauthentication","subsystem","allowusers"],
				"vsftpd":["listen","listen_port","local_enable","write_enable","ssl_enable","force_local_logins_ssl","force_local_data_ssl"],
				"openvpn":["port","proto","dev","server"],
				"chrony":["port","allow"],
				"dnsmasq":["port","host-record","address"]
			}[name]
			for line in lines:
				var pair := line.replace("\t"," ").split("=" if name in ["vsftpd","dnsmasq"] else " ",false,1)
				var key := pair[0].strip_edges().to_lower() if pair else ""
				if pair.size()!=2 or key not in allowed: return error("Sprawdź wpis • "+line)
				var val := pair[1].strip_edges()
				if not val: return error("Brak wartości • "+key)
				if key=="listen_port": key = "port"
				if key=="passwordauthentication" or (name=="vsftpd" and key!="port"):
					if val.to_lower() not in ["yes","no"]: return error("Wpisz yes lub no • "+key)
					result[key] = val.to_lower()=="yes"
				else: result[key] = val
			match name:
				"ssh":
					if result.has("subsystem") and result.subsystem not in ["sftp internal-sftp","sftp /usr/lib/openssh/sftp-server"]: return error("Sprawdź Subsystem sftp.")
				"vsftpd":
					if not result.get("listen",true): return error("Włącz listen=YES.")
					result.value = ("ftps" if result.get("force_local_logins_ssl",true) or result.get("force_local_data_ssl",false) else "both") if result.get("ssl_enable",false) else "ftp"
				"openvpn":
					var subnet: PackedStringArray = result.get("server","").split(" ",false)
					if result.get("dev")!="tun" or result.get("proto")!="udp" or subnet.size()!=2 or not ipv4(subnet[0]) or subnet[1]!="255.255.255.0": return error("Wymagane dev tun, proto udp i server z maską /24.")
				"chrony":
					if result.has("allow") and not cidr(result.allow): return error("Podaj sieć CIDR dla allow.")
				"dnsmasq":
					if result.get("port","53")!="53": return error("Obsługiwany port DNS to 53.")
					var record: PackedStringArray = result.get("host-record","").split(",")
					if result.has("address"): record = result.address.trim_prefix("/").split("/")
					if record.size() not in [1,2] or "." not in record[0]: return error("Sprawdź nazwę DNS.")
					for part in record[0].split("."):
						if not ("a"+part.replace("-","")).is_valid_ascii_identifier() or not part or part.begins_with("-") or part.ends_with("-"): return error("Niepoprawna nazwa DNS.")
					if record.size()==2:
						if not ipv4(record[1]): return error("Sprawdź adres DNS.")
						result.address = record[1]
					result.value = record[0]
	if result.has("error"): return result
	if not valid_port(str(result.get("port",default_port))): return error("Port musi należeć do zakresu 1–65535.")
	result.port = int(result.get("port",default_port))
	return result

static func valid_port(raw: String) -> bool:
	return raw.is_valid_int() and int(raw)>0 and int(raw)<=65535

static func inventory(files: Dictionary,target: String) -> Dictionary:
	var src := clean(files["/etc/ansible/ansible.cfg"])
	if src.size()!=2 or src[0]!="[defaults]" or src[1].get_slice("=",0).strip_edges()!="inventory": return error("Sprawdź /etc/ansible/ansible.cfg.")
	var file := src[1].get_slice("=",1).strip_edges()
	if not files.has(file) or not file.begins_with("/etc/ansible/"): return error("Sprawdź ścieżkę inventory.")
	for line in clean(files[file]):
		var parts := line.split(" ",false)
		if parts[0]!=target: continue
		var conf := {}
		for entry in parts.slice(1):
			var key := entry.get_slice("=",0)
			if key not in ["ansible_host","ansible_user","ansible_port"] or "=" not in entry: return error("Sprawdź inventory • "+entry)
			conf[key] = entry.get_slice("=",1)
		return conf
	return {}

static func rules_text(rules: Array,ufw: bool) -> String:
	var body := "*filter\n"
	for rule in rules:
		var pair: PackedStringArray = rule.key.split("/")
		body += "-A %s -p %s --dport %s -j %s\n" % ["ufw-user-input" if ufw else ("OUTPUT" if rule.outgoing else "INPUT"),pair[1],pair[0],"ACCEPT" if rule.allow else "DROP"]
	return body+"COMMIT\n"

static func read_rules(text: String,ufw: bool) -> Dictionary:
	var lines := clean(text)
	if lines.size()<2 or lines[0]!="*filter" or lines[-1]!="COMMIT": return error("Wymagane *filter oraz COMMIT.")
	var rules := []
	for line in lines.slice(1,-1):
		var a := line.split(" ",false)
		if a.size()!=8 or a[0]!="-A" or a[1] not in (["ufw-user-input"] if ufw else ["INPUT","OUTPUT"]) or a[2]!="-p" or a[3] not in ["tcp","udp"] or a[4]!="--dport" or not valid_port(a[5]) or a[6]!="-j" or a[7] not in ["ACCEPT","DROP"] or rules.size()>=128: return error("Błędna reguła • "+line)
		rules.append({"outgoing":a[1]=="OUTPUT","key":str(int(a[5]))+"/"+a[3],"allow":a[7]=="ACCEPT"})
	return {"rules":rules}
