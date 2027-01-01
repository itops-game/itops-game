extends RefCounted
## Simulated personal-mode Wi-Fi. Native traffic leaves the AP untagged.
const Config := preload("res://scripts/appliance.gd")
const LABEL := {"open":"Otwarta","wpa2":"WPA2","wpa3":"WPA3","mixed":"WPA2/WPA3"}
const NATIVE := 1

static func tier(ap: Node) -> int:
	return Config.Hardware.ACCESS_POINTS[Config.model_id(ap)].tier

static func limit(ap: Node) -> int:
	return 1<<tier(ap)

static func modes(ap: Node) -> Array:
	return LABEL.keys() if tier(ap)>=2 else ["open","wpa2"]

static func profiles(ap: Node) -> Array:
	return Config.value(ap,"wifi_profiles",[{"ssid":Config.ssid(ap),"vid":NATIVE,"mode":"open","key":""}])

static func vlan_name(vid: int) -> String:
	return "Native" if vid==NATIVE else str(vid)

static func save(ap: Node,index: int,ssid: String,vid: int,mode: String,password := "") -> String:
	if Config.kind(ap)!="ap": return "Wymagany punkt dostępowy."
	var rows := profiles(ap).duplicate()
	if index<0 or index>rows.size() or index>=limit(ap): return "Ten model obsługuje maks. %d SSID." % limit(ap)
	ssid = ssid.strip_edges()
	if not ssid or ssid=="Office" or ssid.to_utf8_buffer().size()>32: return "Podaj SSID do 32 bajtów. Office jest zarezerwowane."
	for i in rows.size():
		if i!=index and rows[i].ssid==ssid: return "Taka nazwa sieci już istnieje na tym AP."
	if vid<1 or vid>4094: return "Wybierz Native (1) lub VLAN 2–4094."
	if vid!=NATIVE and tier(ap)==0: return "Ten model wysyła tylko ramki bez znacznika VLAN."
	if mode not in modes(ap): return "Ten model nie obsługuje wybranego zabezpieczenia."
	var key := ""
	if mode!="open":
		if password:
			if password.length()<8 or password.length()>63: return "Hasło sieci musi mieć od 8 do 63 znaków."
			key = password.sha256_text()
		elif index<rows.size(): key = rows[index].key
		if not key: return "Ustaw hasło Wi-Fi (8–63 znaki)."
	var profile := {"ssid":ssid,"vid":vid,"mode":mode,"key":key}
	if index==rows.size(): rows.append(profile)
	else: rows[index] = profile
	Config.set_option(ap,"wifi_profiles",rows)
	Config.set_option(ap,"ssid",rows[0].ssid)
	return ""

static func remove(ap: Node,index: int) -> String:
	var rows := profiles(ap).duplicate()
	if rows.size()==1: return "Pozostaw jedno SSID lub wyłącz radio."
	if index<0 or index>=rows.size(): return "Nie ma takiej sieci."
	rows.remove_at(index)
	Config.set_option(ap,"wifi_profiles",rows)
	Config.set_option(ap,"ssid",rows[0].ssid)
	return ""

static func report(ap: Node) -> String:
	var lines := ["SSID %d/%d   •   %s" % [profiles(ap).size(),limit(ap),", ".join(modes(ap))]]
	for band in Bands.supported(ap): lines.append(Bands.status(ap,band))
	for p in profiles(ap):
		lines.append("%d   %s   %s   %s" % [lines.size(),vlan_name(p.vid),LABEL[p.mode],p.ssid])
	return "\n".join(lines)

const Bands := preload("res://scripts/wifi_bands.gd")
const Radio := preload("res://scripts/radio_signal.gd")

static func office(host: Node) -> Dictionary:
	var dbm := Radio.measure(host,null,-36)
	if dbm<Radio.FLOOR_DBM: return {}
	return {"ssid":"Office","vid":NATIVE,"mode":"open","key":"","device":null,"dbm":dbm}

static func append_profiles(result: Array,unit: Node,dbm: int,band := "") -> void:
	for row in profiles(unit):
		if band=="6" and row.mode!="wpa3": continue
		var item: Dictionary = row.duplicate()
		item.device = unit
		item.dbm = dbm
		if band:
			item.band = band
			var cfg := Bands.settings(unit,band)
			item.channel = cfg.channel
			item.width = cfg.width
		result.append(item)

static func visible(host: Node) -> Array:
	var result := []
	if not host.is_inside_tree(): return result
	for unit in host.get_tree().get_nodes_in_group("wireless_routers"):
		if not Config.radio(unit) or Config.kind(unit)!="router": continue
		var dbm := Radio.measure(host,unit,-44)
		if dbm>=Radio.FLOOR_DBM: append_profiles(result,unit,dbm)
	var six := Bands.supports_6ghz(host)
	for ap in host.get_tree().get_nodes_in_group("ap_mounts"):
		if not Config.radio(ap): continue
		for band in Bands.supported(ap):
			if band=="6" and not six: continue
			if not Bands.broadcasts(ap,band): continue
			var dbm := Radio.measure(host,ap,Bands.signal_at_meter(ap,band))
			if dbm>=Radio.FLOOR_DBM: append_profiles(result,ap,dbm,band)
	result.sort_custom(func(a,b): return a.dbm>b.dbm)
	var built_in := office(host)
	if built_in: result.push_front(built_in)
	return result

static func lookup(host: Node,ssid: String,authenticated := false) -> Dictionary:
	if not ssid: return {}
	if ssid=="Office": return office(host)
	var cfg: Dictionary = host.startup.disk.config
	var saved: String = cfg.get("wifi_keys",{}).get(ssid,"")
	var mode: String = cfg.get("wifi_modes",{}).get(ssid,"")
	var previous: int = host.get_meta("wifi_ap_id",0)
	var best := {}
	var options := []
	for p in visible(host):
		if p.ssid!=ssid: continue
		if not authenticated: return p
		if saved!=p.key: continue
		if mode and mode!=p.mode and not (p.mode=="mixed" and mode in ["wpa2","wpa3"]): continue
		options.append(p)
		if not best or (p.device.get_instance_id()==previous and best.device!=p.device and best.dbm-p.dbm<Radio.ROAM_MARGIN):
			best = p
	# Roam by signal between APs, then choose the fastest compatible
	# radio on that AP. A strong 2.4 GHz beacon need not force a slow link.
	var speed := -1
	for p in options:
		if p.device!=best.device or p==best: continue
		var peak := Bands.adapter_speed(host)
		if speed<0: speed = Bands.throughput(host,best,peak)
		var candidate := Bands.throughput(host,p,peak)
		if candidate>speed:
			best = p
			speed = candidate
	return best

static func active(host: Node) -> Dictionary:
	var cfg: Dictionary = host.startup.disk.config
	var p := lookup(host,cfg.ssid,true) if cfg.wifi else {}
	var id: int = p.device.get_instance_id() if p and p.device else 0
	if host.get_meta("wifi_ap_id",0)!=id: host.set_meta("wifi_ap_id",id)
	return p

# Desktops show one row per SSID. The connected row describes the current
# radio even if another AP advertises the same name with an incompatible key.
static func summary(host: Node,current: Dictionary) -> Dictionary:
	var rows := {}
	for p in visible(host):
		if not rows.has(p.ssid): rows[p.ssid] = p
	if current: rows[current.ssid] = current
	return rows

static func station_label(p: Dictionary) -> String:
	return Config.hostname(p.device)+"  •  "+Config.ip(p.device) if p.device else "Office"

static func join(host: Node,ssid: String,password := "") -> String:
	var cfg: Dictionary = host.startup.disk.config
	var found := false
	var key := password.sha256_text() if password else ""
	for p in visible(host):
		if p.ssid!=ssid: continue
		found = true
		if p.key!=key: continue
		if not cfg.has("wifi_keys"): cfg.wifi_keys = {}
		cfg.wifi_keys[ssid] = key
		if not cfg.has("wifi_modes"): cfg.wifi_modes = {}
		cfg.wifi_modes[ssid] = "wpa3" if p.mode=="mixed" else p.mode
		host.set_meta("wifi_ap_id",p.device.get_instance_id() if p.device else 0)
		cfg.ssid = ssid
		cfg.wifi = true
		return ""
	return "Nieprawidłowe hasło Wi-Fi." if found else "Sieć jest niedostępna."

static func online(p: Dictionary) -> bool:
	var device: Node = p.device
	if not device: return true
	if Config.kind(device)=="router": return Config.value(device,"wan")
	if not Config.value(device,"lan"): return false
	if not device.has_meta("vlan_edges"): return p.vid==NATIVE and device.get_meta("internet",false)
	for items in device.get_meta("vlan_edges").values():
		for edge in items:
			if edge.wan and edge.local_vid==p.vid: return true
	return false
