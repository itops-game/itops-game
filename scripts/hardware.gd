extends RefCounted

const Kit := preload("res://scripts/installation_kit.gd")
const PC := preload("res://scripts/pc_catalog.gd")

static func on_rails(id: Variant) -> bool:
	return id in CASES or id in PC.RACK

static func is_unit(id: String) -> bool:
	return id in CASES or id in PC.CASES

static func is_part(id: String) -> bool:
	return id in PARTS or id in PC.PARTS or id in Kit.DEVICES

static func part(id: String) -> Dictionary:
	if id in Kit.DEVICES:
		return {"kind": "wifi_pcie" if id == "wifi_pcie" else "usb", "label": Kit.ITEMS[id]}
	return PC.PARTS[id] if id in PC.PARTS else PARTS.get(id,{})

## Model identifiers stay unchanged as parts move between the shelf, workbench and slots.

# The display has two banks of four brands. Models within a column run bottom to top.
const NETWORK_LINES := {
	"Voltera": ["ups_core", "ups", "ups_office", "v10", "ups_home"],
	"Keystone": ["patch_core", "patch", "k16", "patch_office", "patch_home"],
	"Cindral": ["f24", "firewall_core", "firewall", "firewall_office", "firewall_home"],
	"Straton": ["switch_core", "x24", "x16f", "g12", "router_core"],
	"Nuvio": ["router_home", "mesh", "safe", "s8", "switch_home"],
	"Klynt": ["s16", "s10", "r10", "router_office", "r4"],
	"Tevora": ["p48", "p24", "p16", "switch_office", "rv8"],
	"Lunera": ["switch", "s12", "g8", "router", "r4s"],
}
const BRAND_COLORS := {
	"Voltera": Color("ffbf64"), "Keystone": Color("93c7ff"),
	"Cindral": Color("ff7770"), "Straton": Color("72b9ff"),
	"Nuvio": Color("78e6bb"), "Klynt": Color("ff9473"),
	"Tevora": Color("55e4eb"), "Lunera": Color("c6afff"),
}

# Envelopes in mm include aerials.
const SEGMENTS := ["Dom", "Mała firma", "Średnia firma", "Duża firma"]
const ACCESS_POINTS := {
	"ap_nuvio": {"model": "Nuvio Halo", "wifi": "Wi-Fi 6", "speed": "1", "tier": 0, "diameter": 0.154},
	"ap_klynt": {"model": "Klynt Wall", "wifi": "Wi-Fi 6", "speed": "2,5", "tier": 1, "diameter": 0.158},
	"ap_lunera": {"model": "Lunera Arc", "wifi": "Wi-Fi 6E", "speed": "2,5", "tier": 2, "diameter": 0.188},
	"ap_straton": {"model": "Straton AX7", "wifi": "Wi-Fi 7", "speed": "10", "tier": 3, "diameter": 0.220},
}
const NETWORK := {
	"kvm": {"kind":"kvm", "model":"Straton KVM17", "channels":8, "tier":2, "mm":Vector3(438,43,530)},
	"kvm16": {"kind":"kvm", "model":"Straton KVM17-16", "channels":16, "tier":2, "mm":Vector3(438,43,530)},
	"kvm32": {"kind":"kvm", "model":"Straton KVM17-32", "channels":32, "tier":2, "mm":Vector3(438,87,530)},
	"guide1": {"kind":"guide","model":"Keystone Ring 5","tier":1,"mm":Vector3(438,42,165),"lanes":5},
	"guide2": {"kind":"guide","model":"Keystone Duct 12","tier":2,"mm":Vector3(438,86,215),"lanes":12},
	"rack_shelf": {"kind": "shelf", "model": "Keystone S300", "tier": 1, "mm": Vector3(438, 43, 300)},
	"pdu_eu": {"kind": "pdu", "model": "Voltera P8", "tier": 1, "mm": Vector3(438, 43, 74), "ports": 0, "sfp": 0, "va": 0, "outlets": 8, "socket": "Schuko"},
	"pdu_iec": {"kind": "pdu", "model": "Voltera P10", "tier": 2, "mm": Vector3(438, 43, 87), "ports": 0, "sfp": 0, "va": 0, "outlets": 10, "socket": "IEC C13"},
	"ups_home": {"kind": "ups", "model": "Voltera V700", "tier": 0, "mm": Vector3(120, 155, 251), "ports": 1, "sfp": 0, "va": 700},
	"ups_office": {"kind": "ups", "model": "Voltera V15", "tier": 1, "mm": Vector3(438, 85, 365), "ports": 1, "sfp": 0, "va": 1500},
	"ups": {"kind": "ups", "model": "Voltera V30", "tier": 2, "mm": Vector3(438, 85, 485), "ports": 1, "sfp": 0, "va": 3000},
	"ups_core": {"kind": "ups", "model": "Voltera V60", "tier": 3, "mm": Vector3(438, 130, 600), "ports": 1, "sfp": 0, "va": 6000},
	"patch_home": {"kind": "patch", "model": "Keystone K8", "tier": 0, "mm": Vector3(176, 34, 72), "ports": 8, "sfp": 0, "va": 0},
	"patch_office": {"kind": "patch", "model": "Keystone K12", "tier": 1, "mm": Vector3(254, 34, 86), "ports": 12, "sfp": 0, "va": 0},
	"patch": {"kind": "patch", "model": "Keystone K24", "tier": 2, "mm": Vector3(438, 42, 97), "ports": 24, "sfp": 0, "va": 0},
	"patch_core": {"kind": "patch", "model": "Keystone K48", "tier": 3, "mm": Vector3(438, 86, 115), "ports": 48, "sfp": 0, "va": 0},
	"firewall_home": {"kind": "firewall", "model": "Cindral F4", "tier": 0, "mm": Vector3(153, 33, 119), "ports": 4, "sfp": 0, "va": 0},
	"firewall_office": {"kind": "firewall", "model": "Cindral F6", "tier": 1, "mm": Vector3(220, 36, 151), "ports": 6, "sfp": 0, "va": 0},
	"firewall": {"kind": "firewall", "model": "Cindral F10", "tier": 2, "mm": Vector3(438, 42, 257), "ports": 10, "sfp": 2, "va": 0},
	"firewall_core": {"kind": "firewall", "model": "Cindral F16", "tier": 3, "mm": Vector3(438, 42, 355), "ports": 16, "sfp": 4, "va": 0},
	"switch_home": {"kind": "switch", "model": "Nuvio S5", "tier": 0, "mm": Vector3(138, 29, 92), "ports": 5, "sfp": 0, "va": 0},
	"switch_office": {"kind": "switch", "model": "Tevora P8", "tier": 1, "mm": Vector3(251, 36, 162), "ports": 8, "sfp": 2, "va": 0},
	"switch": {"kind": "switch", "model": "Lunera S24", "tier": 2, "mm": Vector3(438, 42, 255), "ports": 24, "sfp": 4, "va": 0},
	"switch_core": {"kind": "switch", "model": "Straton X48", "tier": 3, "mm": Vector3(438, 42, 365), "ports": 48, "sfp": 6, "va": 0},
	"router_home": {"kind": "router", "model": "Nuvio Air", "tier": 0, "mm": Vector3(224, 159, 153), "ports": 5, "sfp": 0, "va": 0},
	"router_office": {"kind": "router", "model": "Klynt R6", "tier": 1, "mm": Vector3(204, 35, 135), "ports": 6, "sfp": 1, "va": 0},
	"router": {"kind": "router", "model": "Lunera R8", "tier": 2, "mm": Vector3(438, 42, 232), "ports": 8, "sfp": 2, "va": 0},
	"router_core": {"kind": "router", "model": "Straton R12", "tier": 3, "mm": Vector3(438, 42, 330), "ports": 12, "sfp": 8, "va": 0},
	"v10": {"kind": "ups", "model": "Voltera V10", "tier": 1, "mm": Vector3(438, 42, 328), "ports": 1, "sfp": 0, "va": 1000},
	"k16": {"kind": "patch", "model": "Keystone K16", "tier": 1, "mm": Vector3(338, 36, 99), "ports": 16, "sfp": 0, "va": 0},
	"f24": {"kind": "firewall", "model": "Cindral F24", "tier": 3, "mm": Vector3(438, 42, 362), "ports": 24, "sfp": 4, "va": 0},
	"x24": {"kind": "switch", "model": "Straton X24", "tier": 2, "mm": Vector3(438, 42, 347), "ports": 24, "sfp": 8, "va": 0},
	"x16f": {"kind": "switch", "model": "Straton X16F", "tier": 3, "mm": Vector3(438, 42, 331), "ports": 4, "sfp": 16, "va": 0},
	"g12": {"kind": "firewall", "model": "Straton G12", "tier": 3, "mm": Vector3(438, 42, 361), "ports": 12, "sfp": 6, "va": 0},
	"mesh": {"kind": "router", "model": "Nuvio Mesh", "tier": 0, "mm": Vector3(114, 124, 111), "ports": 3, "sfp": 0, "va": 0},
	"s8": {"kind": "switch", "model": "Nuvio S8", "tier": 0, "mm": Vector3(208, 29, 115), "ports": 8, "sfp": 0, "va": 0},
	"safe": {"kind": "firewall", "model": "Nuvio Safe", "tier": 0, "mm": Vector3(158, 31, 104), "ports": 3, "sfp": 0, "va": 0},
	"r4": {"kind": "router", "model": "Klynt R4", "tier": 0, "mm": Vector3(167, 29, 107), "ports": 4, "sfp": 0, "va": 0},
	"r10": {"kind": "router", "model": "Klynt R10", "tier": 2, "mm": Vector3(438, 42, 208), "ports": 10, "sfp": 2, "va": 0},
	"s10": {"kind": "switch", "model": "Klynt S10", "tier": 1, "mm": Vector3(266, 36, 149), "ports": 10, "sfp": 1, "va": 0},
	"s16": {"kind": "switch", "model": "Klynt S16", "tier": 2, "mm": Vector3(438, 42, 210), "ports": 16, "sfp": 2, "va": 0},
	"rv8": {"kind": "router", "model": "Tevora RV8", "tier": 1, "mm": Vector3(266, 36, 168), "ports": 8, "sfp": 2, "va": 0},
	"p16": {"kind": "switch", "model": "Tevora P16", "tier": 1, "mm": Vector3(438, 42, 246), "ports": 16, "sfp": 2, "va": 0},
	"p24": {"kind": "switch", "model": "Tevora P24", "tier": 2, "mm": Vector3(438, 42, 288), "ports": 24, "sfp": 4, "va": 0},
	"p48": {"kind": "switch", "model": "Tevora P48", "tier": 3, "mm": Vector3(438, 86, 370), "ports": 48, "sfp": 4, "va": 0},
	"r4s": {"kind": "router", "model": "Lunera R4s", "tier": 1, "mm": Vector3(198, 36, 133), "ports": 4, "sfp": 1, "va": 0},
	"s12": {"kind": "switch", "model": "Lunera S12", "tier": 1, "mm": Vector3(303, 36, 184), "ports": 12, "sfp": 2, "va": 0},
	"g8": {"kind": "firewall", "model": "Lunera G8", "tier": 2, "mm": Vector3(438, 42, 275), "ports": 8, "sfp": 2, "va": 0},
}
const NET_NAMES := {"guide":"Organizer", "kvm":"Konsola KVM", "shelf": "Półka rack", "pdu": "Listwa PDU", "ups": "UPS", "patch": "Patch panel", "firewall": "Firewall", "switch": "Switch", "router": "Router"}

static func network_brand(id: String) -> String:
	return NETWORK[id].model.get_slice(" ", 0)


static func is_kvm(id: String) -> bool:
	return id in NETWORK and NETWORK[id].kind == "kvm"


static func has_console(id: String) -> bool:
	return id in ACCESS_POINTS or NETWORK.get(id,{}).get("kind") in ["switch","router","firewall","ups"]


# Business and core switches can route directly connected VLANs.
static func is_l3_switch(id: String) -> bool:
	var spec: Dictionary = NETWORK.get(id,{})
	return spec.get("kind")=="switch" and spec.tier>=2


static func switch_layers(id: String) -> String:
	return "L2/L3" if is_l3_switch(id) else "L2"


static func has_poe(id: String) -> bool:
	return id in ["switch_office", "switch", "p16", "p24", "p48", "s12"]


# Nominal rates of the copper interfaces in the guest network, in Mb/s.
# Simulated ISP subscription bundled with each router tier.
const WAN_MBPS := [300,600,2000,10000]
const OFFICE_MBPS := 1000
const COPPER_MBPS := [1000,1000,2500,10000]
const CABLE_MBPS := {"patch5e":1000,"patch6a":10000,"patch7":10000,"patch8":40000}

static func network_mbps(id: String) -> int:
	if id in ACCESS_POINTS: return speed_mbps(ACCESS_POINTS[id].speed)
	if id in NETWORK: return COPPER_MBPS[NETWORK[id].tier]
	return 1000

static func speed_mbps(speed: String) -> int:
	return roundi(speed.replace(",",".").to_float()*1000)

static func link_label(mbps: int) -> String:
	if mbps<1000: return str(mbps)+" Mb/s"
	return String.num(mbps/1000.0,2).trim_suffix(".0").replace(".",",")+" Gb/s"

static func network_specs(id: String) -> String:
	var spec: Dictionary = NETWORK[id]
	if spec.kind == "kvm":
		return "%d× VGA + %d× USB-B · %dU" % [spec.channels, spec.channels, units(id)]
	if spec.kind=="guide": return "19″ · %dU · %d torów" % [units(id),spec.lanes]
	if spec.kind == "shelf":
		return "19″ · 1U · 300 mm"
	if spec.kind == "pdu":
		return "%d× %s · 230 V" % [spec.outlets, spec.socket]
	var suffix := "%d VA · LAN" % spec.va if spec.va else "%d×RJ45" % spec.ports
	if spec.kind in ["switch","router","firewall"]: suffix += " "+link_label(network_mbps(id))
	if spec.kind=="switch": suffix = switch_layers(id)+" · "+suffix
	if spec.kind=="router": suffix += " · WAN "+link_label(WAN_MBPS[spec.tier])
	if spec.sfp:
		suffix += " + %d×SFP%s" % [spec.sfp, "+" if spec.tier >= 2 else ""]
	if has_poe(id):
		suffix += " PoE"
	if id in ["router_home", "mesh"]:
		suffix += " Wi-Fi 6"
	return suffix + (" · CONSOLE" if has_console(id) else "")


const CASES := {
	"server1": {"label": "Serwer 1U R1 EDGE", "units": 1, "psus": 1, "bays": 4},
	"server": {"label": "Serwer 2U R2", "units": 2, "psus": 2, "bays": 4},
	"server3": {"label": "Serwer 3U R3 CORE", "units": 3, "psus": 2, "bays": 8},
	"server4": {"label": "Serwer 4U R4 VAULT", "units": 4, "psus": 4, "bays": 12},
	"server_gpu": {"label": "Serwer 4U G4 GPU", "units": 4, "gpus": 6, "psus": 4, "bays": 4},
}

# Keys are drive kinds, values are the removable 3.5-inch carriers.
const CARRIERS := {"hdd": "hdd_sled", "ssd": "ssd_adapter"}

const PARTS := {
	"motherboard": {"kind": "motherboard", "label": "Płyta Velqiron VQ-2D · VQ5 DDR5", "socket": "VQ5", "ddr": 5, "brand": "Velqiron"},
	"cpu": {"kind": "cpu", "label": "CPU Velqiron VQ-32 · 32C VQ5 DDR5", "socket": "VQ5", "ddr": 5, "cores": 32, "brand": "Velqiron"},
	"cpu_v48": {"kind": "cpu", "label": "CPU Velqiron VQ-48 · 48C VQ5 DDR5", "socket": "VQ5", "ddr": 5, "cores": 48, "brand": "Velqiron"},
	"motherboard_v4": {"kind": "motherboard", "label": "Płyta Velqiron VX-4E · VQ4 DDR4", "socket": "VQ4", "ddr": 4, "brand": "Velqiron"},
	"cpu_v16": {"kind": "cpu", "label": "CPU Velqiron VX-16 · 16C VQ4 DDR4", "socket": "VQ4", "ddr": 4, "cores": 16, "brand": "Velqiron"},
	"cpu_v24": {"kind": "cpu", "label": "CPU Velqiron VX-24 · 24C VQ4 DDR4", "socket": "VQ4", "ddr": 4, "cores": 24, "brand": "Velqiron"},
	"motherboard_amd": {"kind": "motherboard", "label": "Płyta Orvexa OX-2D · OX8 DDR5", "socket": "OX8", "ddr": 5, "brand": "Orvexa"},
	"cpu_amd": {"kind": "cpu", "label": "CPU Orvexa OX-64 · 64C OX8 DDR5", "socket": "OX8", "ddr": 5, "cores": 64, "brand": "Orvexa"},
	"cpu_o96": {"kind": "cpu", "label": "CPU Orvexa OX-96 · 96C OX8 DDR5", "socket": "OX8", "ddr": 5, "cores": 96, "brand": "Orvexa"},
	"motherboard_o4": {"kind": "motherboard", "label": "Płyta Orvexa OR-4S · OX7 DDR4", "socket": "OX7", "ddr": 4, "brand": "Orvexa"},
	"cpu_o24": {"kind": "cpu", "label": "CPU Orvexa OR-24 · 24C OX7 DDR4", "socket": "OX7", "ddr": 4, "cores": 24, "brand": "Orvexa"},
	"cpu_o32": {"kind": "cpu", "label": "CPU Orvexa OR-32 · 32C OX7 DDR4", "socket": "OX7", "ddr": 4, "cores": 32, "brand": "Orvexa"},
	"ram4_16": {"kind": "ram", "label": "DDR4 · 16 GB ECC", "ddr": 4, "gb": 16},
	"ram4_32": {"kind": "ram", "label": "DDR4 · 32 GB ECC", "ddr": 4, "gb": 32},
	"ram4_64": {"kind": "ram", "label": "DDR4 · 64 GB ECC", "ddr": 4, "gb": 64},
	"ram": {"kind": "ram", "label": "DDR5 · 32 GB ECC", "ddr": 5, "gb": 32},
	"ram5_64": {"kind": "ram", "label": "DDR5 · 64 GB ECC", "ddr": 5, "gb": 64},
	"ram5_128": {"kind": "ram", "label": "DDR5 · 128 GB ECC", "ddr": 5, "gb": 128},
	"psu": {"kind": "psu", "label": "Zasilacz 800 W · Platinum", "watts": 800},
	"psu1200": {"kind": "psu", "label": "Zasilacz 1200 W · Platinum", "watts": 1200},
	"psu1600": {"kind": "psu", "label": "Zasilacz 1600 W · Platinum", "watts": 1600},
	"psu2400": {"kind": "psu", "label": "Zasilacz 2400 W · Platinum", "watts": 2400},
	"hdd4": {"kind": "hdd", "label": "HDD 3,5″ Core · 4 TB SATA", "series": "Core", "capacity": "4 TB", "interface": "SATA"},
	"ssd1": {"kind": "ssd", "label": "SSD 2,5″ Core · 960 GB SATA", "series": "Core", "capacity": "960 GB", "interface": "SATA"},
	"nvme1": {"kind": "nvme", "label": "NVMe Core · 1 TB PCIe 4.0", "series": "Core", "capacity": "1 TB", "interface": "PCIe 4.0"},
	"hdd": {"kind": "hdd", "label": "HDD 3,5″ Vault · 12 TB SAS", "series": "Vault", "capacity": "12 TB", "interface": "SAS"},
	"ssd": {"kind": "ssd", "label": "SSD 2,5″ Vault · 3.84 TB SAS", "series": "Vault", "capacity": "3.84 TB", "interface": "SAS"},
	"nvme": {"kind": "nvme", "label": "NVMe Vault · 2 TB PCIe 4.0", "series": "Vault", "capacity": "2 TB", "interface": "PCIe 4.0"},
	"hdd22": {"kind": "hdd", "label": "HDD 3,5″ Apex · 22 TB SAS", "series": "Apex", "capacity": "22 TB", "interface": "SAS"},
	"ssd8": {"kind": "ssd", "label": "SSD 2,5″ Apex · 7.68 TB SAS", "series": "Apex", "capacity": "7.68 TB", "interface": "SAS"},
	"nvme4": {"kind": "nvme", "label": "NVMe Apex · 4 TB PCIe 5.0", "series": "Apex", "capacity": "4 TB", "interface": "PCIe 5.0"},
	"gpu": {"kind": "gpu", "label": "Vela 70 · 16 GB aktywna · 182 mm", "gb": 16, "length_mm": 182, "passive": false},
	"gpu_p": {"kind": "gpu", "label": "Ion P40 · 24 GB pasywna · 182 mm", "gb": 24, "length_mm": 182, "passive": true},
	"gpu_x": {"kind": "gpu", "label": "Vela X90 · 24 GB aktywna · 262 mm", "gb": 24, "length_mm": 262, "passive": false},
	"gpu_px": {"kind": "gpu", "label": "Ion P80 · 80 GB pasywna · 262 mm", "gb": 80, "length_mm": 262, "passive": true},
	"gpu_v50": {"kind": "gpu", "label": "Vela 50 · 8 GB aktywna · 182 mm", "gb": 8, "length_mm": 182, "passive": false},
	"gpu_v60": {"kind": "gpu", "label": "Vela 60 Duo · 12 GB aktywna · 182 mm", "gb": 12, "length_mm": 182, "passive": false},
	"gpu_v80": {"kind": "gpu", "label": "Vela 80 Pro · 20 GB aktywna · 262 mm", "gb": 20, "length_mm": 262, "passive": false},
	"gpu_v100": {"kind": "gpu", "label": "Vela X100 · 32 GB aktywna · 262 mm", "gb": 32, "length_mm": 262, "passive": false},
	"gpu_i20": {"kind": "gpu", "label": "Ion P20 · 12 GB pasywna · 182 mm", "gb": 12, "length_mm": 182, "passive": true},
	"gpu_i60": {"kind": "gpu", "label": "Ion P60 · 48 GB pasywna · 182 mm", "gb": 48, "length_mm": 182, "passive": true},
	"gpu_i100": {"kind": "gpu", "label": "Ion P100 · 96 GB pasywna · 262 mm", "gb": 96, "length_mm": 262, "passive": true},
	"gpu_i120": {"kind": "gpu", "label": "Ion P120 · 128 GB pasywna · 262 mm", "gb": 128, "length_mm": 262, "passive": true},
	"nic": {"kind": "nic", "label": "2× RJ45 · 1 Gb/s", "ports": 2, "connector": "RJ45", "speed": "1"},
	"nic25": {"kind": "nic", "label": "4× RJ45 · 2,5 Gb/s", "ports": 4, "connector": "RJ45", "speed": "2,5"},
	"nic10": {"kind": "nic", "label": "2× RJ45 · 10 Gb/s", "ports": 2, "connector": "RJ45", "speed": "10"},
	"nic_sfp": {"kind": "nic", "label": "2× SFP · 1 Gb/s", "ports": 2, "connector": "SFP", "speed": "1"},
	"nic_sfp10": {"kind": "nic", "label": "4× SFP+ · 10 Gb/s", "ports": 4, "connector": "SFP+", "speed": "10"},
	"nic_sfp25": {"kind": "nic", "label": "2× SFP28 · 25 Gb/s", "ports": 2, "connector": "SFP28", "speed": "25"},
	"fan": {"kind": "fan", "label": "Wentylator"},
	"cooler": {"kind": "cooler", "brand": "Velqiron", "label": "Velqiron Fin V · pasywne"},
	"cooler_vfan": {"kind": "cooler", "brand": "Velqiron", "label": "Velqiron Flow V · wentylator"},
	"cooler_ox": {"kind": "cooler", "brand": "Orvexa", "label": "Orvexa Fin O · pasywne"},
	"cooler_ofan": {"kind": "cooler", "brand": "Orvexa", "label": "Orvexa Flow O · wentylator"},
	"ssd_adapter": {"kind": "ssd_adapter", "label": "Adapter SSD 2,5″ → 3,5″"},
	"hdd_sled": {"kind": "hdd_sled", "label": "Sanki HDD 3,5″"},
	"paste": {"kind": "paste", "label": "Pasta termoprzewodząca"},
	"nvme_card": {"kind": "nvme_card", "label": "Karta PCIe 4× NVMe"},
}


static func kind(id: String) -> String:
	return part(id).get("kind", id)


static func is_drive_part(id: String) -> bool:
	return kind(id) in CARRIERS or id in CARRIERS.values()


static func label_of(id: String) -> String:
	if id in Kit.ITEMS:
		return Kit.ITEMS[id]
	if id in ACCESS_POINTS:
		var ap: Dictionary = ACCESS_POINTS[id]
		return "AP %s · %s · %s Gb/s PoE · %d SSID" % [ap.model, ap.wifi, ap.speed,1<<ap.tier] + (" · VLAN" if ap.tier else "") + (" · WPA3" if ap.tier>=2 else "") + (" · CONSOLE" if has_console(id) else "")
	if id in NETWORK:
		var spec: Dictionary = NETWORK[id]
		return "%s %s · %s" % [NET_NAMES[spec.kind], spec.model, network_specs(id)]
	if CASES.has(id):
		return CASES[id].label
	if id in PC.CASES:
		return PC.CASES[id].label
	return part(id).get("label",id)


static func shelf_candidate(id: String) -> bool:
	return needs_tray(id) or (id in NETWORK and NETWORK[id].kind in ["router","switch","firewall"])


static func needs_ears(id: String) -> bool:
	return id in NETWORK and not needs_tray(id) and NETWORK[id].kind in ["router","switch","firewall","patch"]


static func needs_tray(id: String) -> bool:
	return id in NETWORK and NETWORK[id].kind!="patch" and NETWORK[id].mm.x < 438


static func units(id: String) -> int:
	if id in PC.RACK: return PC.RACK[id]
	if id in NETWORK:
		var size: Vector3 = NETWORK[id].mm
		var tray := 5 if needs_tray(id) else 0
		return ceili((size.y + tray) / 44.45)
	return CASES[id].units if CASES.has(id) else 1
