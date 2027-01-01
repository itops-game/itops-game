extends RefCounted
## Rules live in each physical appliance, across all of its bands.
const Config := preload("res://scripts/appliance.gd")
const Bands := preload("res://scripts/wifi_bands.gd")
const EMPTY := {"blocked":false,"down":0,"up":0}

# Locally administered unicast addresses belong to the simulated host
# and adapter type, independent of DHCP, SSID or the current AP.
static func mac(host: Node) -> String:
	var id := host.get_instance_id()
	return "%02X:%02X:%02X:%02X:%02X:%02X" % [2 if Bands.supports_6ghz(host) else 6,
		(id>>32)&255,(id>>24)&255,(id>>16)&255,(id>>8)&255,id&255]

static func normalize(value: String) -> String:
	var text := value.strip_edges().to_upper().replace("-",":")
	if text.length()==12 and not text.contains(":"):
		text = "%s:%s:%s:%s:%s:%s" % [text.left(2),text.substr(2,2),text.substr(4,2),text.substr(6,2),text.substr(8,2),text.right(2)]
	var parts := text.split(":")
	if parts.size()!=6: return ""
	for part in parts:
		if part.length()!=2 or part[0] not in "0123456789ABCDEF" or part[1] not in "0123456789ABCDEF": return ""
	if parts[0].hex_to_int() & 1 or parts.count("00")==6: return ""
	return ":".join(parts)

static func rules(ap: Node) -> Dictionary:
	return Config.value(ap,"wifi_rules",{})

static func client(ap: Node,address: String) -> Dictionary:
	return rules(ap).get(address,EMPTY)

static func blocked(ap: Node,host: Node) -> bool:
	return ap!=null and not rules(ap).is_empty() and client(ap,mac(host)).blocked

static func profiles(ap: Node) -> Array:
	return Config.value(ap,"wifi_profiles",[{"ssid":Config.ssid(ap),"vid":1,"mode":"open","key":""}])

static func network(ap: Node,ssid: String) -> Dictionary:
	for p in profiles(ap):
		if p.ssid==ssid: return p.get("limits",EMPTY)
	return EMPTY

static func valid_rate(value: String) -> bool:
	return value.length()<=5 and value.is_valid_int() and int(value)>=0 and int(value)<=10000

static func save(ap: Node,address: String,ssid: String,down: String,up: String,deny := false) -> String:
	if Config.wifi_managed(ap): return Config.wifi_lock(ap)
	if not Config.has_wifi(ap): return "Urządzenie nie ma Wi-Fi."
	if not valid_rate(down) or not valid_rate(up): return "Podaj całkowite limity 0–10 000 Mb/s. 0 oznacza brak limitu."
	var limits := {"down":int(down),"up":int(up)}
	if ssid:
		var rows := profiles(ap).duplicate(true)
		var i := rows.find_custom(func(p):return p.ssid==ssid)
		if i<0: return "Sieć już nie istnieje."
		rows[i].limits = limits
		Config.set_option(ap,"wifi_profiles",rows)
	else:
		var key := normalize(address)
		if not key: return "Nieprawidłowy adres MAC urządzenia."
		var table := rules(ap).duplicate()
		limits.blocked = deny
		if not deny and not limits.down and not limits.up: table.erase(key)
		else: table[key] = limits
		Config.set_option(ap,"wifi_rules",table)
	return ""

static func report(ap: Node) -> String:
	var lines := ["Pobieranie / wysyłanie w Mb/s   •   0 = bez limitu"]
	for p in profiles(ap):
		var r: Dictionary = p.get("limits",EMPTY)
		lines.append("SSID %s   %d / %d" % [p.ssid,r.down,r.up])
	var table := rules(ap)
	for key in table:
		var r: Dictionary = table[key]
		lines.append("%s   %d / %d   %s" % [key,r.down,r.up,"BLOKADA" if r.blocked else "OK"])
	return "\n".join(lines)
