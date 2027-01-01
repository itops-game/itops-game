extends RefCounted
## A small, strict Netplan v2 reader over the virtual /etc/netplan directory.
const Config := preload("res://scripts/linux_config.gd")
const DEFAULT := "/etc/netplan/01-lunaris.yaml"
const INITIAL := "network:\n  version: 2\n  renderer: networkd\n  ethernets:\n    eth0:\n      dhcp4: true\n"

static func fail(msg: String) -> Dictionary:
	return {"error":msg}

static func scalar(raw: String) -> String:
	var s := raw.strip_edges()
	if s.length()>=2 and s[0] in ["'",'"'] and s[-1]==s[0]: return s.substr(1,s.length()-2)
	return s

static func parse(text: String) -> Dictionary:
	var root := {}
	var stack := [{"indent":-1,"obj":root}]
	var n := 0
	for raw in text.split("\n"):
		n += 1
		var line := raw.get_slice("#",0).strip_edges()
		if not line or line in ["---","..."]: continue
		var where := "Wiersz %d • " % n
		if "\t" in raw: return fail(where+"użyj spacji zamiast tabulatorów.")
		var indent := raw.length()-raw.lstrip(" ").length()
		while stack.back().indent>=indent: stack.pop_back()
		var parent: Dictionary = stack.back()
		if parent.has("child") and parent.child!=indent or stack.size()==1 and indent!=0: return fail(where+"sprawdź wcięcie.")
		parent.child = indent
		if stack.size()>8: return fail(where+"zbyt wiele poziomów.")
		var dict: Dictionary = parent.obj
		if line.begins_with("- "):
			if not parent.get("key","") in ["addresses","routes"]: return fail(where+"nieoczekiwana lista.")
			if not dict.has("_list"): dict._list = []
			line = line.substr(2).strip_edges()
			if parent.key=="addresses":
				dict._list.append(scalar(line))
				continue
			dict = {}
			parent.obj._list.append(dict)
			stack.append({"indent":indent,"obj":dict})
		var split := line.find(":")
		if split<=0: return fail(where+"brak klucza lub dwukropka.")
		var key := scalar(line.left(split))
		if not key or key.begins_with("_") or dict.has(key): return fail(where+"pusty lub powtórzony klucz "+key)
		var value := line.substr(split+1).strip_edges()
		if not value:
			dict[key] = {}
			stack.append({"indent":indent,"obj":dict[key],"key":key})
		elif value=="{}": dict[key] = {}
		elif value.begins_with("[") and value.ends_with("]"):
			var items := []
			for item in value.substr(1,value.length()-2).split(",",false): items.append(scalar(item))
			dict[key] = {"_list":items}
		else: dict[key] = scalar(value)
	if root.size()!=1 or not root.get("network") is Dictionary: return fail("Oczekiwano sekcji network.")
	return {"network":root.network}

static func valid_ip(ip: String) -> bool:
	return Config.ipv4(ip) and int(ip.get_slice(".",0)) in range(1,224) and not ip.begins_with("127.") and ip.is_valid_ip_address()

static func validate(p: Dictionary) -> String:
	for address in p.get("servers",[]):
		if not valid_ip(address): return "Niepoprawny DNS."
	if p.dns and not valid_ip(p.dns): return "Niepoprawny DNS."
	if p.dhcp: return ""
	if not valid_ip(p.ip): return "Nieprawidłowy adres IPv4."
	if not p.prefix.is_valid_int() or int(p.prefix) not in range(1,31): return "Prefiks IPv4 musi wynosić 1–30."
	var mask := (1<<(32-int(p.prefix)))-1
	for addr in [p.ip,p.gateway]:
		if not addr: continue
		if not valid_ip(addr): return "Brama ma niepoprawny adres."
		var bits := 0
		for byte in addr.split("."): bits = (bits<<8)+int(byte)
		if (bits & mask) in [0,mask]: return "Adres sieci lub rozgłoszeniowy."
	if p.gateway and (p.gateway==p.ip or not Config.contains_ip(p.ip+"/"+p.prefix,p.gateway)): return "Brama musi mieć inny adres w tej samej podsieci."
	return ""

static func addresses(node: Variant) -> Array:
	if node is Dictionary and node.size()==1 and node.has("_list"): return node._list
	return []

static func settings(dev: String,opts: Dictionary) -> Dictionary:
	for key in opts:
		if key not in ["dhcp4","addresses","nameservers","routes","gateway4","optional","access-points","dhcp4-overrides"]: return fail("Nieobsługiwane pole "+key)
	var dhcp := str(opts.get("dhcp4","false")).to_lower()
	if dhcp not in ["yes","no","true","false"]: return fail("dhcp4 wymaga true lub false.")
	var p := {"dhcp":dhcp in ["yes","true"],"ip":"","prefix":"24","gateway":"","dns":"","metric":100,"servers":[]}
	if p.dhcp:
		if opts.has("addresses") or opts.has("routes") or opts.has("gateway4"): return fail("Wybierz DHCP albo statyczny IPv4.")
		p.gateway = "192.168.10.1"
		p.dns = p.gateway
		var overrides = opts.get("dhcp4-overrides",{})
		if not overrides is Dictionary or overrides.size()>1 or overrides and not overrides.has("route-metric"): return fail("Sprawdź dhcp4-overrides.")
		p.metric = str(overrides.get("route-metric","100"))
	else:
		var list := addresses(opts.get("addresses"))
		if list.size()!=1 or not Config.cidr(list[0]): return fail("Podaj jeden adres IPv4 z prefiksem, np. [192.168.10.8/24].")
		p.ip = list[0].get_slice("/",0)
		p.prefix = list[0].get_slice("/",1)
		p.gateway = str(opts.get("gateway4",""))
		if opts.has("routes"):
			var routes := addresses(opts.routes)
			if routes.size()!=1 or not routes[0] is Dictionary or p.gateway: return fail("Wybierz jedną trasę domyślną.")
			var r: Dictionary = routes[0]
			for key in r:
				if key not in ["to","via","metric"]: return fail("Nieobsługiwane pole trasy "+key)
			if r.get("to") not in ["default","0.0.0.0/0"] or not r.has("via"): return fail("Wymagane to: default i via.")
			p.gateway = str(r.via)
			p.metric = str(r.get("metric","100"))
	if not str(p.metric).is_valid_int() or int(p.metric)<0 or int(p.metric)>65535: return fail("Błędna metryka trasy.")
	p.metric = int(p.metric)
	if opts.has("nameservers"):
		if not opts.nameservers is Dictionary or opts.nameservers.size()!=1: return fail("Sprawdź nameservers.")
		p.servers = addresses(opts.nameservers.get("addresses"))
		if not p.servers: return fail("Brak adresów DNS.")
		p.dns = p.servers[0]
	if opts.has("access-points"):
		var aps = opts["access-points"]
		if dev!="wlan0" or not aps is Dictionary or aps.size()!=1 or not aps.values()[0] is Dictionary: return fail("Podaj jedną sieć gry, np. Office: {}")
		p.ssid = aps.keys()[0]
		var auth: Dictionary = aps[p.ssid]
		if auth:
			if auth.size()!=1 or not auth.get("password") is String: return fail("Obsługiwane pole Wi-Fi to password.")
			if auth.password.length()<8 or auth.password.length()>63: return fail("Hasło Wi-Fi musi mieć 8–63 znaki.")
			p.wifi_key = auth.password.sha256_text()
	var issue := validate(p)
	return fail(issue) if issue else p

static func sources(disk: Dictionary) -> Dictionary:
	var result := {}
	var files: Dictionary = disk.lunaris.files
	var names := files.keys()
	names.sort()
	for path in names:
		if path.get_base_dir()=="/etc/netplan" and path.get_extension() in ["yaml","yml"]: result[path] = files[path]
	return result

static func read(files: Dictionary,devices: Array) -> Dictionary:
	var profiles := {}
	for file in files:
		var config := parse(files[file])
		var label: String = file.get_file()+" • "
		if config.has("error"): return fail(label+config.error)
		var net: Dictionary = config.network
		for key in net:
			if key not in ["version","renderer","ethernets","wifis"]: return fail(label+"nieznany klucz "+key)
		if net.get("version")!="2" or net.get("renderer","networkd") not in ["networkd","NetworkManager"]: return fail(label+"wymagana wersja 2 i poprawny renderer.")
		for kind in ["ethernets","wifis"]:
			var section = net.get(kind,{})
			if not section is Dictionary: return fail(label+"oczekiwano sekcji "+kind)
			for dev in section:
				if dev not in devices or dev.begins_with("wlan")!=(kind=="wifis"): return fail(label+"nieznany interfejs "+dev)
				if not section[dev] is Dictionary: return fail(label+"brak konfiguracji "+dev)
				var p := settings(dev,section[dev])
				if p.has("error"): return fail(label+dev+" • "+p.error)
				profiles[dev] = p
	var ips := []
	for dev in profiles:
		var p: Dictionary = profiles[dev]
		if p.dhcp: continue
		if p.ip in ips: return fail("Powtórzony adres IPv4 • "+p.ip)
		ips.append(p.ip)
	if not profiles: return fail("Brak interfejsów w /etc/netplan.")
	return {"profiles":profiles}
