extends RefCounted
## Embedded AirOS controller. Membership follows the physical AP, not
## the wall mount, management address or browser session.
const VL := preload("res://scripts/vlan.gd")
const Config := VL.Config
const Wifi := VL.Wifi
const Bands := Wifi.Bands
const Traffic := preload("res://scripts/wifi_traffic.gd")

static func identity(ap: Node) -> String:
	Config.ip(ap)
	return ap.get_meta("factory_ip")

static func members(ap: Node) -> Dictionary:
	return Config.value(ap,"wifi_members",{})

static func capable(ap: Node) -> bool:
	return Config.kind(ap)=="ap" and Wifi.tier(ap)>=2 and not Config.wifi_managed(ap)

# Discover only powered, wired APs reached over the management VLAN.
# Follow the same native/tagged port rules as the DHCP broadcast graph.
static func discover(source: Node) -> Dictionary:
	var result := {}
	if not source.get_meta("powered",false): return result
	var queue := [[source,1]]
	var seen := {}
	while queue:
		var step: Array = queue.pop_front()
		var unit: Node = step[0]
		var vid: int = step[1]
		if seen.has(step): continue
		seen[step] = true
		for link in unit.get_meta("lan_paths",[]):
			if not is_instance_id_valid(link.id): continue
			var peer := instance_from_id(link.id)
			if peer==source or not peer.get_meta("powered",false): continue
			var next := VL.hop(unit,link.dev,vid,peer,link.other)
			if not next: continue
			if VL.supported(peer) and Config.value(peer,"lan"):
				queue.append([peer,next])
			elif next==1 and Config.kind(peer)=="ap":
				var prefix := maxi(Config.value(source,"management_prefix",24),Config.value(peer,"management_prefix",24))
				if Config.ip(peer)!=Config.ip(source) and Config.Subnet.same(Config.ip(source),Config.ip(peer),prefix):
					result[identity(peer)] = peer
	return result

static func compatible(source: Node,target: Node) -> String:
	var error := Wifi.profile_error(Config.model_id(target),Wifi.profiles(source))
	if error: return error
	for band in Bands.supported(target):
		var cfg := Bands.settings(source,band)
		if cfg.width not in Bands.widths(target,band):
			return "Ustaw maks. 80 MHz w paśmie "+Bands.label(band)+" przed dodaniem AP."
	return ""

static func adopt(source: Node,id: String,password: String) -> String:
	if not capable(source): return "Ten AP nie może pełnić funkcji kontrolera."
	var target: Node = discover(source).get(id)
	if not target: return "Brak łączności z AP w sieci zarządzającej."
	if Config.wifi_managed(target) or members(target): return "AP już należy do grupy."
	var issue := compatible(source,target)
	if issue: return issue
	if not Config.login(target,"admin",password,"Kontroler "+Config.ip(source)): return "Nieprawidłowe hasło administratora AP."
	var group := members(source).duplicate()
	group[id] = {"ip":Config.ip(target),"name":Config.hostname(target),"model":Config.model_id(target)}
	Config.set_option(source,"wifi_members",group)
	Config.set_option(target,"wifi_owner",identity(source))
	Config.set_option(target,"controller_ip",Config.ip(source))
	Config.record(target,"Dołączono do kontrolera "+Config.ip(source))
	push(source,target)
	return ""

static func release(ap: Node) -> void:
	Config.set_option(ap,"wifi_owner","")
	Config.set_option(ap,"controller_ip","")
	Config.record(ap,"Odłączono kontroler • zachowano ustawienia Wi-Fi")

static func forget(source: Node,id: String) -> void:
	var group := members(source).duplicate()
	if not group.has(id): return
	group.erase(id)
	Config.set_option(source,"wifi_members",group)
	var target: Node = discover(source).get(id)
	if target and Config.value(target,"wifi_owner","")==identity(source): release(target)

static func leave(target: Node) -> void:
	var owner: String = Config.value(target,"wifi_owner","")
	if not owner: return
	var source: Node = discover(target).get(owner)
	if source: forget(source,identity(target))
	if Config.wifi_managed(target): release(target)

static func reset(ap: Node) -> void:
	if Config.kind(ap)!="ap": return
	leave(ap)
	for id in members(ap).keys(): forget(ap,id)

static func connected(source: Node) -> Array:
	var result := [source]
	if not members(source): return result
	var online := discover(source)
	for id in members(source):
		if online.has(id) and Config.value(online[id],"wifi_owner","")==identity(source):
			result.append(online[id])
	return result

static func push(source: Node,target: Node) -> bool:
	var settings := {"wifi_profiles":Wifi.profiles(source),"ssid":Config.ssid(source),
		"wifi_rules":Wifi.Policy.rules(source),"radio":Config.value(source,"radio"),"controller_ip":Config.ip(source)}
	for band in Bands.supported(target):
		if band not in Bands.supported(source): continue
		var desired := Bands.settings(source,band).duplicate()
		if desired.auto:
			var current := Bands.settings(target,band)
			if current.auto and current.width==desired.width:
				desired.channel = current.channel
			else:
				desired.channel = Bands.best_channel(target,band,desired.width,current.channel)
		settings["band_"+band] = desired
	var changed := false
	for key in settings:
		var value: Variant = settings[key]
		if Config.value(target,key,null)==value: continue
		if value is Dictionary or value is Array: value = value.duplicate(true)
		Config.set_option(target,key,value)
		changed = true
	if changed: Config.record(target,"Synchronizacja Wi-Fi • "+Config.ip(source))
	return changed

static func sync(tree: SceneTree) -> bool:
	var changed := false
	var budgets := {}
	var mounts := tree.get_nodes_in_group("ap_mounts")
	for source in mounts:
		var group := members(source)
		if not group or not source.get_meta("powered",false): continue
		var online := discover(source)
		for id in group.keys():
			var target: Node = online.get(id)
			if not target: continue
			# A member may have left or reset while the controller was down.
			if Config.value(target,"wifi_owner","")!=identity(source):
				group.erase(id)
				continue
			budgets[target] = source.get_instance_id()
			group[id].ip = Config.ip(target)
			group[id].name = Config.hostname(target)
			if push(source,target): changed = true
	for target in mounts:
		var previous: int = target.get_meta("wifi_budget",0)
		var budget: int = budgets.get(target,0)
		if previous!=budget:
			if budget: target.set_meta("wifi_budget",budget)
			else: target.remove_meta("wifi_budget")
			changed = true
		# A controller may also have forgotten a disconnected member.
		if not budget and Config.wifi_managed(target) and target.get_meta("powered",false):
			var owner: String = Config.value(target,"wifi_owner","")
			var source: Node = discover(target).get(owner)
			if source and not members(source).has(identity(target)): release(target)
	if changed: Traffic.rebalance(tree.root)
	return changed
