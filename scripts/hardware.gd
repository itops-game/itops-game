extends RefCounted
## Model identifiers stay unchanged as parts move between the shelf, workbench and slots.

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
	"nic": {"kind": "nic", "label": "Karta sieciowa · 2× LAN"},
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
	return PARTS[id].kind if PARTS.has(id) else id


static func is_drive_part(id: String) -> bool:
	return kind(id) in CARRIERS or id in CARRIERS.values()


static func label_of(id: String) -> String:
	if CASES.has(id):
		return CASES[id].label
	return PARTS[id].label if PARTS.has(id) else id


static func units(id: String) -> int:
	return CASES[id].units if CASES.has(id) else 1
