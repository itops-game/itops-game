extends RefCounted
## Physical radios are shared by all SSIDs on an AP. Only the primary
## channel is simulated. The channel plan is a subset for indoor use.
const Config := preload("res://scripts/appliance.gd")
const Radio := preload("res://scripts/radio_signal.gd")
const CHANNELS := {
	"2.4":[1,2,3,4,5,6,7,8,9,10,11,12,13],
	"5":[36,40,44,48,52,56,60,64,100,104,108,112,116,120,124,128,132,136,140],
	"6":[1,5,9,13,17,21,25,29,33,37,41,45,49,53,57,61,65,69,73,77,81,85,89,93]
}
const GAIN := {"2.4":5,"5":0,"6":-2}

static func supported(ap: Node) -> Array:
	var spec: Dictionary = Config.Hardware.ACCESS_POINTS.get(Config.model_id(ap),{})
	if not spec: return []
	return ["2.4","5","6"] if spec.tier>=2 else ["2.4","5"]

static func label(band: String) -> String:
	return band.replace(".",",")+" GHz"

static func settings(ap: Node,band: String) -> Dictionary:
	return Config.value(ap,"band_"+band,{"enabled":band=="5","channel":CHANNELS[band][0],"power":20})

static func configure(ap: Node,band: String,enabled: bool,channel: int,power: int) -> String:
	if band not in supported(ap): return "Ten model nie obsługuje wybranego pasma."
	if channel not in CHANNELS[band]: return "Niedostępny kanał w paśmie "+label(band)+"."
	if power<1 or power>20: return "Moc nadajnika musi wynosić od 1 do 20 dBm."
	Config.set_option(ap,"band_"+band,{"enabled":enabled,"channel":channel,"power":power})
	return ""

static func broadcasts(ap: Node,band: String) -> bool:
	if not Config.radio(ap) or band not in supported(ap) or not settings(ap,band).enabled: return false
	if band!="6": return true
	# 6 GHz radios stay silent until at least one WPA3 SSID is configured.
	var rows: Array = Config.value(ap,"wifi_profiles",[])
	return rows.any(func(p): return p.mode=="wpa3")

static func signal_at_meter(ap: Node,band: String) -> int:
	var tier: int = Config.Hardware.ACCESS_POINTS[Config.model_id(ap)].tier
	return -44+2*tier+GAIN[band]+settings(ap,band).power-20

static func supports_6ghz(host: Node) -> bool:
	for key in host._slots:
		var slot: Dictionary = host._slots[key]
		if slot.comp=="wifi_pcie" and host.bios_settings.get(key,true) and not slot.get("faulty",false): return true
	return false

# Approximate airtime contention at both ends of a wireless link. One
# strong co-channel AP adds one share regardless of the number of SSIDs.
static func contention(ap: Node,band: String,channel: int,client: Node = null) -> float:
	var load_factor := 0.0
	for other in ap.get_tree().get_nodes_in_group("ap_mounts"):
		if other==ap or not broadcasts(other,band): continue
		var distance := absi(settings(other,band).channel-channel)
		if distance and (band!="2.4" or distance>=5): continue
		var ref := signal_at_meter(other,band)
		var dbm := Radio.measure(ap,other,ref)
		if client: dbm = maxi(dbm,Radio.measure(client,other,ref))
		var weight := clampf(inverse_lerp(float(Radio.FLOOR_DBM),-60.0,float(dbm)),0.0,1.0)
		load_factor += weight*(1.0-distance/5.0)
	return load_factor

static func adapter_speed(host: Node) -> int:
	return 1200 if supports_6ghz(host) else 600

static func throughput(host: Node,p: Dictionary,peak: int) -> int:
	if not p.has("band"): return Radio.rate(p.dbm,peak)
	if p.band=="2.4": peak = mini(peak,286)
	var speed := Radio.rate(p.dbm,peak)
	var load_factor := contention(p.device,p.band,p.channel,host)
	return maxi(1,roundi(speed/(1.0+load_factor)))

static func status(ap: Node,band: String) -> String:
	var cfg := settings(ap,band)
	if not cfg.enabled: return label(band)+"   WYŁ."
	var detail := "%s   kanał %d   %d dBm" % [label(band),cfg.channel,cfg.power]
	if not Config.radio(ap): return detail+"   •   radio wyłączone"
	if not broadcasts(ap,band): return detail+"   •   brak SSID WPA3"
	var loss := contention(ap,band,cfg.channel)
	return detail+"   •   szacowana strata %d%%" % roundi(100.0*loss/(1.0+loss))
