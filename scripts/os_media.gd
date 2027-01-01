extends RefCounted
const Wifi := preload("res://scripts/wireless.gd")
const Routes := preload("res://scripts/static_routes.gd")
const VL := preload("res://scripts/vlan.gd")
const Appliance := preload("res://scripts/appliance.gd")
## Simulated disk contents. Each dictionary travels with one physical item.
const Accounts := preload("res://scripts/os_accounts.gd")
const Plan := preload("res://scripts/netplan.gd")
const Linux := preload("res://scripts/linux_services.gd")
const Files := preload("res://scripts/virtual_files.gd")
const Post := preload("res://scripts/post_codes.gd")
const Hardware := Post.Hardware
const IMAGES := Files.IMAGES

static func format_disk(disk: Dictionary, edition: String, hostname: String, admin: String) -> void:
	disk.clear()
	disk.edition = edition
	disk.config = {
		"puls":false,"download_folder":"Pobrane","small_icons":false,"show_files":true,"seconds":false,"date":true,
		"single_click":false,"pointer_size":1.0,"mouse_speed":1.0,"scroll_rows":2,
		"invert_scroll":false,"editor_size":25,"double_ms":500,
		"host":hostname,"admin":admin,"dhcp":true,"ip":"192.168.10.20","prefix":"24",
		"gateway":"192.168.10.1","dns":"192.168.10.1","wifi":true,"ssid":"Office",
		"firewall":not IMAGES[edition].unix,"smb_rule":false,"remote":false,"updates":true,"files":false,
		"ftp":false,"vpn":false,"routing":false,"iscsi":false,"rds":false,
		"web":false,"directory":false,"dns_service":false,"dhcp_service":false
	}
	Accounts.initialize(disk)
	disk.journal = ["Zainstalowano "+IMAGES[edition].name]

static func disks(unit: Node) -> Array:
	return unit._slots.keys().filter(func(id):return Post.is_disk(unit,id))

static func sticks(unit: Node,settings := {}) -> Array:
	var firmware: Dictionary = settings if settings else unit.bios_settings
	return unit._slots.keys().filter(func(id):return unit._slots[id].comp=="flash" and firmware.get(id,true))

static func boot_usb(unit: Node,settings := {}) -> String:
	for slot in sticks(unit,settings):
		if Files.bootable(unit.medium(slot)) and unit.medium(slot).iso in IMAGES:
			return slot
	return ""

static func usb_label(unit: Node,settings := {}) -> String:
	var slot := boot_usb(unit,settings)
	if slot!="":
		return IMAGES[unit.medium(slot).iso].name
	for id in unit._slots:
		if unit._slots[id].comp=="flash" and id not in sticks(unit,settings) and Files.bootable(unit.medium(id)):
			return "Wyłączony port "+unit.target_label(id)
	return "Brak pendrive’a" if sticks(unit,settings).is_empty() else "Brak nośnika rozruchowego USB"

static func auto_disk(unit: Node) -> String:
	var ids := disks(unit)
	for id in ids:
		if unit.medium(id).get("edition","") in IMAGES:
			return id
	return ids.front() if ids else ""

static func boot(unit: Node) -> Dictionary:
	var slot: String = unit.bios_settings.get("boot","")
	if slot=="usb":
		var port := boot_usb(unit)
		if port=="":
			return {"mode":"error","message":usb_label(unit)}
		var stick: Dictionary = unit.medium(port)
		return {"mode":"install","slot":port,"stick":stick,"iso":stick.iso}
	var ids := disks(unit)
	if slot=="" or slot not in ids:
		slot = auto_disk(unit)
	if slot in ids and unit.medium(slot).get("edition","") in IMAGES:
		# Servers may start without a monitor or an active desktop.
		var disk: Dictionary = unit.medium(slot)
		Files.ensure_capacity(unit,slot,disk)
		var config: Dictionary = disk.config
		config.merge({"ftp":false,"vpn":false,"routing":false,"iscsi":false,"rds":false})
		for key in config.get("service_modes",{}):
			config[key] = config.service_modes[key]==0 and (key!="dhcp_service" or not config.dhcp)
		if IMAGES[disk.edition].unix:
			var data := Linux.state(disk)
			if not data.has("adapters"):
				data.adapters = data.profiles.duplicate(true)
				data.saved_adapters = data.adapters.duplicate(true)
			if disk.edition=="luna_srv":
				if not data.has("netplan_files"):
					data.files[Plan.DEFAULT] = Plan.INITIAL
					data.netplan_files = Plan.sources(disk)
				var files := Plan.sources(disk)
				if files!=data.netplan_files:
					var parsed := Plan.read(files,interfaces(unit))
					if parsed.has("error"): log_event(disk,"Netplan • "+parsed.error)
					else: install_plan(disk,parsed.profiles,files)
			data.adapters = data.saved_adapters.duplicate(true)
			if data.adapters: sync_primary(unit,disk,false)
			Linux.boot(disk)
			unit.remove_meta("lunaris_vpn")
		if config.get("deny_remote",false):
			config.remote = false
		return {"mode":"system","slot":slot,"disk":disk}
	return {"mode":"error","message":"Nie znaleziono systemu operacyjnego"}

static func valid_name(value: String) -> bool:
	if value.is_empty() or value.length()>20 or value.begins_with("-") or value.ends_with("-"):
		return false
	for c in value.to_lower():
		if c not in "abcdefghijklmnopqrstuvwxyz0123456789-":
			return false
	return true

static func ipv4(raw: String) -> int:
	if not raw.is_valid_ip_address() or raw.count(".")!=3 or raw.contains(":"):
		return -1
	var value := 0
	for part in raw.split("."):
		value = (value<<8)+int(part)
	return value

static func prefix(cfg: Dictionary) -> int:
	return 24 if cfg.dhcp and not cfg.get("lease") else int(cfg.get("prefix",24))

static func network_error(config: Dictionary) -> String:
	if config.dhcp:
		return ""
	var prefix := int(config.prefix)
	if str(prefix)!=config.prefix or prefix<1 or prefix>30:
		return "Prefiks musi być liczbą od 1 do 30."
	var mask := (1<<(32-prefix))-1
	for key in ["ip","gateway","dns"]:
		var address := ipv4(config[key])
		if address<=0 or (address>>24) in [0,127] or (address>>24)>=224:
			return "Nieprawidłowy adres IPv4 • "+key.to_upper()
		if key!="dns" and (address & mask) in [0,mask]:
			return "Adres sieci lub rozgłoszeniowy • "+key.to_upper()
	var ip := ipv4(config.ip)
	var gateway := ipv4(config.gateway)
	if ip==gateway or (ip & ~mask)!=(gateway & ~mask):
		return "Brama musi mieć inny adres w tej samej podsieci."
	return ""

static func has_radio(unit: Node) -> bool:
	if unit.get("startup") and unit.startup.get("disk",{}).get("config",{}).get("radio_disabled",false):
		return false
	if not unit.bios_settings.get("radio",true):
		return false
	for id in unit._slots:
		var slot: Dictionary = unit._slots[id]
		if slot.comp in ["wifi_pcie","wifi_usb"] and unit.bios_settings.get(id,true) and not slot.get("faulty",false):
			return true
	return false

static func port_enabled(unit: Node,dev: String) -> bool:
	if not unit.has_method("post_passed"): return true
	var cfg: Dictionary = unit.startup.get("disk",{}).get("config",{})
	return not cfg.get("lan_disabled",false) and dev not in cfg.get("ports_down",[])

static func path_up(unit: Node,link: Dictionary) -> bool:
	return is_instance_id_valid(link.id) and port_enabled(unit,link.dev) and port_enabled(instance_from_id(link.id),link.other)

static func lan_up(unit: Node) -> bool:
	if unit.get("startup") and unit.startup.get("disk",{}).get("config",{}).get("lan_disabled",false):
		return false
	if not unit.bios_settings.get("lan",true): return false
	var paths: Array = unit.get_meta("lan_paths",[])
	if paths: return paths.any(func(link):return path_up(unit,link))
	return port_enabled(unit,"eth0") and (unit.get_meta("internet",false) or not unit.get_meta("links",{}).is_empty())

static func networks(unit: Node) -> Dictionary:
	if not has_radio(unit):
		return {}
	var available := {}
	for p in Wifi.summary(unit,Wifi.active(unit)).values():
		available[p.ssid] = Wifi.online(p)
	return available

static func interfaces(host: Node) -> Array:
	var result := []
	if host.bios_settings.get("lan",true):
		if host.bios_settings.get("onboard",true): result.append("eth0")
		if host.bios_settings.get("expansion",true):
			var index := 1
			for key in host._slots:
				var slot: Dictionary = host._slots[key]
				if key not in ["nic","pcie"] or Hardware.kind(slot.comp)!="nic" or slot.get("faulty",false): continue
				var part: Dictionary = Hardware.part(slot.comp)
				if part.connector!="RJ45": continue
				for jack in part.ports:
					result.append("eth"+str(index))
					index += 1
	if has_radio(host): result.append("wlan0")
	return result

static func carrier(unit: Node,dev: String) -> bool:
	if dev=="wlan0":
		return has_radio(unit) and not Wifi.active(unit).is_empty()
	var paths: Array = unit.get_meta("lan_paths",[])
	if paths: return paths.any(func(link):return link.dev==dev and path_up(unit,link))
	return dev=="eth0" and lan_up(unit)

static func internet_on(unit: Node,dev: String,cfg: Dictionary,target := "203.0.113.10") -> bool:
	var route := Routes.internet(unit,dev,cfg,target)
	return route.has("isp") if route else VL.internet(unit,dev,cfg)

static func has_wan(unit: Node,dev: String,target := "203.0.113.10") -> bool:
	if not carrier(unit,dev): return false
	if dev=="wlan0":
		if VL.edges(unit,dev): return internet_on(unit,dev,adapter(unit,dev),target)
		return Wifi.online(Wifi.active(unit))
	if unit.has_meta("vlan_edges") and unit.get_meta("lan_paths",[]): return internet_on(unit,dev,adapter(unit,dev),target)
	if not unit.get_meta("internet",false): return false
	var paths: Array = unit.get_meta("lan_paths",[])
	return not paths or paths.any(func(link):return link.dev==dev and path_up(unit,link) and instance_from_id(link.id).get_meta("internet",false))

static func managed(unit: Node) -> bool:
	return not unit.startup.disk.get("lunaris",{}).get("adapters",{}).is_empty()

static func adapter(unit: Node,dev: String) -> Dictionary:
	var disk: Dictionary = unit.startup.disk
	if not managed(unit): return disk.config
	return disk.lunaris.adapters.get(dev,{"dhcp":true,"ip":"","prefix":"24","gateway":"192.168.10.1","dns":"192.168.10.1"})

static func device_ip(unit: Node,dev: String) -> String:
	var p := adapter(unit,dev)
	if not p.dhcp: return p.ip
	if p.get("lease",""): return p.lease
	if not has_wan(unit,dev): return ""
	var index := (11 if dev=="wlan0" else int(dev.trim_prefix("eth"))) if managed(unit) else 0
	return office_ip(unit,index)

# The built-in office gateway hands out stable leases. Instance IDs alone
# are not unique after folding them into the available address pool.
static func office_ip(unit: Node,index := 0) -> String:
	var leases: Dictionary = unit.get_meta("office_leases",{})
	if leases.has(index): return leases[index]
	var used := {}
	if unit.is_inside_tree():
		for peer in unit.get_tree().get_nodes_in_group("system_hosts"):
			for ip in peer.get_meta("office_leases",{}).values(): used[ip] = true
	for offset in 210:
		var candidate := "192.168.10.%d" % (30+(unit.get_instance_id()+index*17+offset)%210)
		if used.has(candidate): continue
		leases[index] = candidate
		unit.set_meta("office_leases",leases)
		return candidate
	return ""

static func primary(unit: Node,disk: Dictionary,live := true) -> String:
	var chosen := ""
	var best := 999999
	for dev in interfaces(unit):
		var p: Dictionary = disk.lunaris.adapters.get(dev,{"dhcp":true,"gateway":"192.168.10.1"})
		var score: int = p.get("metric",100) if p.gateway else 70000
		if live and not carrier(unit,dev): score += 200000
		elif live and p.dhcp and not device_ip(unit,dev): score += 100000
		if not disk.lunaris.adapters.has(dev): score += 80000
		if score<best:
			chosen = dev
			best = score
	return chosen

static func sync_primary(unit: Node,disk: Dictionary,live := true) -> void:
	var dev := primary(unit,disk,live)
	var data: Dictionary = disk.lunaris
	if not data.adapters.has(dev): return
	var p: Dictionary = data.adapters[dev]
	for key in ["ip","prefix","gateway","dns","dhcp","lease","lease_server"]:
		if key in p: disk.config[key] = p[key]
		else: disk.config.erase(key)
	var dns: Array = p.get("servers",[]).duplicate()
	if not dns and p.dns: dns.append(p.dns)
	data.files["/etc/resolv.conf"] = ""
	for ip in dns: data.files["/etc/resolv.conf"] += "nameserver "+ip+"\n"

static func install_plan(disk: Dictionary,profiles: Dictionary,files: Dictionary) -> void:
	var data: Dictionary = disk.lunaris
	data.profiles = profiles.duplicate(true)
	data.saved_adapters = profiles.duplicate(true)
	data.adapters = profiles.duplicate(true)
	data.netplan_files = files.duplicate()
	for dev in profiles:
		if dev=="wlan0":
			disk.config.wifi = true
			if profiles[dev].has("ssid"):
				disk.config.ssid = profiles[dev].ssid
				if not disk.config.has("wifi_keys"): disk.config.wifi_keys = {}
				disk.config.wifi_keys[disk.config.ssid] = profiles[dev].get("wifi_key","")
				disk.config.get("wifi_modes",{}).erase(disk.config.ssid)
		else: disk.config.get("ports_down",[]).erase(dev)

static func uplink(unit: Node,config: Dictionary,target := "203.0.113.10") -> String:
	var direct := physical_uplink(unit,config,target)
	if direct or not unit.get("startup") or unit.startup.get("mode")!="system": return direct
	if not managed(unit) and config.dhcp and not config.get("lease",""): return ""
	if not unit.is_inside_tree() or not (lan_up(unit) or config.wifi): return ""
	# Discovery also uses Media to read the physical links. Resolve it only here.
	return load("res://scripts/network_discovery.gd").shared_uplink(unit,target)

static func physical_uplink(unit: Node, config: Dictionary,target := "203.0.113.10") -> String:
	if unit.get("startup") and unit.startup.get("mode")=="system" and managed(unit):
		var dev := primary(unit,unit.startup.disk)
		if not dev or not has_wan(unit,dev,target): return ""
		var p := adapter(unit,dev)
		if internet_on(unit,dev,p,target): return "Wi-Fi • "+config.ssid if dev=="wlan0" else "Ethernet"
		if p.gateway!="192.168.10.1" or not device_ip(unit,dev).begins_with("192.168.10."): return ""
		return "Wi-Fi • "+config.ssid if dev=="wlan0" else "Ethernet"
	if lan_up(unit):
		for dev in unit.get_meta("vlan_edges",{}):
			if carrier(unit,dev) and internet_on(unit,dev,config,target): return "Ethernet"
	if config.wifi and config.ssid and config.ssid!="Office" and has_radio(unit) and VL.edges(unit,"wlan0"):
		return "Wi-Fi • "+config.ssid if internet_on(unit,"wlan0",config,target) else ""
	if config.dhcp and config.get("lease","") and not config.lease.begins_with("192.168.10."): return ""
	if not config.dhcp and (config.gateway!="192.168.10.1" or not config.ip.begins_with("192.168.10.")):
		return ""
	if lan_up(unit) and not unit.has_meta("vlan_edges") and unit.get_meta("internet",false):
		var paths: Array = unit.get_meta("lan_paths",[])
		if not paths or paths.any(func(link):return path_up(unit,link) and instance_from_id(link.id).get_meta("internet",false)): return "Ethernet"
	if config.wifi and config.ssid!="" and has_radio(unit):
		var profile := Wifi.active(unit)
		if profile and Wifi.online(profile):
			return "Wi-Fi • "+config.ssid
	return ""

static func log_event(disk: Dictionary, message: String) -> void:
	if disk.has("lunaris"): Linux.log_line(disk,message)
	if not disk.has("events"):
		disk.events = []
	disk.events.push_front({"time":Time.get_datetime_string_from_system(false,true),"message":message})
	if disk.events.size()>100:
		disk.events.pop_back()
	disk.journal.push_front(message)
	disk.journal.resize(mini(12,disk.journal.size()))
