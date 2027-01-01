extends RefCounted
## Physical radios are shared by all SSIDs on an AP. The channel
## plan is a subset for indoor use, with aligned 20 MHz subchannels.
const Config := preload("res://scripts/appliance.gd")
const Radio := preload("res://scripts/radio_signal.gd")
const CHANNELS := {
	"2.4":[1,2,3,4,5,6,7,8,9,10,11,12,13],
	"5":[36,40,44,48,52,56,60,64,100,104,108,112,116,120,124,128,132,136,140],
	"6":[1,5,9,13,17,21,25,29,33,37,41,45,49,53,57,61,65,69,73,77,81,85,89,93]
}
const GAIN := {"2.4":5,"5":0,"6":-2}

static func radios(tree: SceneTree) -> Array:
	return tree.get_nodes_in_group("ap_mounts")+tree.get_nodes_in_group("wireless_routers")

static func supported(ap: Node) -> Array:
	if ap.is_in_group("wireless_routers") and Config.has_wifi(ap): return ["2.4","5"]
	var spec: Dictionary = Config.Hardware.ACCESS_POINTS.get(Config.model_id(ap),{})
	if not spec: return []
	return ["2.4","5","6"] if spec.tier>=2 else ["2.4","5"]

static func label(band: String) -> String:
	return band.replace(".",",")+" GHz"

static func widths(ap: Node,band: String) -> Array:
	if band not in supported(ap): return []
	if band=="2.4": return [20,40]
	return [20,40,80,160] if "6" in supported(ap) else [20,40,80]

# Locate the first 20 MHz channel in the bonded block. The two 5 GHz
# ranges cannot be bonded across the gap between channels 64 and 100.
static func block_start(band: String,channel: int,width: int) -> int:
	if band=="2.4": return channel-4 if width==40 and channel>9 else channel
	var base := 1 if band=="6" else (36 if channel<100 else 100)
	return channel-posmod(channel-base,width/5)

static func channels(band: String,width: int) -> Array:
	if width==20 or band=="2.4": return CHANNELS[band]
	var result := []
	for channel in CHANNELS[band]:
		var last := block_start(band,channel,width)+width/5-4
		if last in CHANNELS[band]: result.append(channel)
	return result

static func settings(ap: Node,band: String) -> Dictionary:
	var cfg: Dictionary = Config.value(ap,"band_"+band,{})
	if cfg.has("width"): return cfg
	# Old saves only specify a primary channel.
	return {"enabled":cfg.get("enabled",band=="5"),"channel":cfg.get("channel",CHANNELS[band][0]),
		"power":cfg.get("power",20),"width":20,"auto":false}

static func configure(ap: Node,band: String,enabled: bool,channel: int,power: int,width := 20,automatic := false) -> String:
	if Config.wifi_managed(ap): return Config.wifi_lock(ap)
	if band=="5" and width==160:
		for member in Config.value(ap,"wifi_members",{}).values():
			if Config.Hardware.ACCESS_POINTS[member.model].tier<2: return "Jeden z zarządzanych AP obsługuje maks. 80 MHz."
	if band not in supported(ap): return "Ten model nie obsługuje wybranego pasma."
	if width not in widths(ap,band): return "Dostępne szerokości w MHz • "+", ".join(widths(ap,band))
	if power<1 or power>20: return "Moc nadajnika musi wynosić od 1 do 20 dBm."
	if automatic: channel = best_channel(ap,band,width,channel)
	if channel not in channels(band,width): return "Kanał niedostępny przy tej szerokości. Wybierz inny kanał lub Auto."
	Config.set_option(ap,"band_"+band,{"enabled":enabled,"channel":channel,"power":power,"width":width,"auto":automatic})
	return ""

static func best_channel(ap: Node,band: String,width: int,current: int) -> int:
	var valid := channels(band,width)
	var best: int = current if current in valid else valid[0]
	var minimum := contention(ap,band,best,null,width)
	for channel in valid:
		if minimum==0: break
		if channel==best: continue
		var cost := contention(ap,band,channel,null,width)
		if cost<minimum and not is_equal_approx(cost,minimum):
			best = channel
			minimum = cost
	return best

# Update one AP at a time so neighboring automatic radios see earlier
# decisions in the same scan. Keep the current channel on a tie.
static func rescan(tree: SceneTree) -> void:
	for ap in radios(tree):
		if not Config.radio(ap): continue
		for band in supported(ap):
			var cfg := settings(ap,band)
			if not cfg.auto or not broadcasts(ap,band): continue
			var chosen := best_channel(ap,band,cfg.width,cfg.channel)
			if chosen==cfg.channel: continue
			var updated := cfg.duplicate()
			updated.channel = chosen
			Config.set_option(ap,"band_"+band,updated)
			Config.record(ap,"Auto • %s • zmiana kanału z %d na %d" % [label(band),cfg.channel,chosen])

static func broadcasts(ap: Node,band: String) -> bool:
	if not Config.radio(ap) or band not in supported(ap) or not settings(ap,band).enabled: return false
	if band!="6": return true
	# 6 GHz radios stay silent until at least one WPA3 SSID is configured.
	var rows: Array = Config.value(ap,"wifi_profiles",[])
	return rows.any(func(p): return p.mode=="wpa3")

static func signal_at_meter(ap: Node,band: String) -> int:
	var tier: int = Config.Hardware.ACCESS_POINTS.get(Config.model_id(ap),{}).get("tier",0)
	return -44+2*tier+GAIN[band]+settings(ap,band).power-20

static func supports_6ghz(host: Node) -> bool:
	for key in host._slots:
		var slot: Dictionary = host._slots[key]
		if slot.comp=="wifi_pcie" and host.bios_settings.get(key,true) and not slot.get("faulty",false): return true
	return false

# Intersect occupied intervals in MHz. At 2.4 GHz include a small skirt
# for adjacent-channel leakage. Weight by the fraction of our band hit.
static func overlap(band: String,channel: int,width: int,other: Dictionary) -> float:
	var a := 5*block_start(band,channel,width)
	var b := 5*block_start(band,other.channel,other.width)
	var skirt := 5 if band=="2.4" else 0
	var shared := mini(a+width,b+other.width)+skirt-maxi(a,b)
	return maxf(0.0,float(shared)/(width+skirt))

static func contention(ap: Node,band: String,channel: int,client: Node = null,width := 0) -> float:
	if not ap.is_inside_tree(): return 0.0
	if not width: width = settings(ap,band).width
	var load_factor := 0.0
	for other in radios(ap.get_tree()):
		if other==ap or not broadcasts(other,band): continue
		var fraction := overlap(band,channel,width,settings(other,band))
		if fraction==0.0: continue
		var ref := signal_at_meter(other,band)
		var dbm := Radio.measure(ap,other,ref)
		if client: dbm = maxi(dbm,Radio.measure(client,other,ref))
		var weight := clampf(inverse_lerp(float(Radio.FLOOR_DBM),-60.0,float(dbm)),0.0,1.0)
		load_factor += weight*fraction
	return load_factor

static func adapter_speed(host: Node) -> int:
	return 2400 if supports_6ghz(host) else 600

static func throughput(host: Node,p: Dictionary,peak: int) -> int:
	if not p.has("band"): return Radio.rate(p.dbm,mini(1200,peak))
	var pcie := supports_6ghz(host)
	var width := mini(p.width,160 if pcie else 80)
	var capacity: int = {20:286,40:574,80:1200,160:2400}[width]
	if p.band=="2.4": capacity /= 2
	if not pcie: capacity /= 2
	var speed := Radio.rate(p.dbm,mini(peak,capacity))
	var load_factor := contention(p.device,p.band,p.channel,host,width)
	return maxi(1,roundi(speed/(1.0+load_factor)))

static func status(ap: Node,band: String) -> String:
	var cfg := settings(ap,band)
	if not cfg.enabled: return label(band)+"   WYŁ."
	var detail := "%s   %s%d   %d MHz   %d dBm" % [label(band),"Auto " if cfg.auto else "kanał ",cfg.channel,cfg.width,cfg.power]
	if not Config.radio(ap): return detail+"   •   radio wyłączone"
	if not broadcasts(ap,band): return detail+"   •   brak SSID WPA3"
	var loss := contention(ap,band,cfg.channel)
	return detail+"   •   szacowana strata %d%%" % roundi(100.0*loss/(1.0+loss))
