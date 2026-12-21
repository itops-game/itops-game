extends RefCounted
## OEM build sheets apply only when first creating a machine. Each tower keeps its own slots.
const CASES := {
	"pc_dt4": {"line": "Deltor", "label": "Deltor Office 410", "ddr": 4, "build": {"motherboard": "dt_board4", "cpu": "pc_v4_4", "cooler": "pc_vcool", "ram0": "pc_ram4_8", "ram1": "pc_ram4_8", "psu0": "dt_power4", "nvme": "pc_m2_512", "fan0": "pc_fan"}},
	"pc_dt5": {"line": "Deltor", "label": "Deltor Office 510", "ddr": 5, "build": {"motherboard": "dt_board5", "cpu": "pc_v5_8", "cooler": "pc_vcool", "ram0": "pc_ram5_16", "ram1": "pc_ram5_16", "psu0": "dt_power5", "nvme": "pc_m2_512", "fan0": "pc_fan", "graphics": "pc_gfx6", "sata": "pc_ssd1"}},
	"pc_hv4": {"line": "Havron", "label": "Havron Desk 440", "ddr": 4, "build": {"motherboard": "hv_board4", "cpu": "pc_o4_4", "cooler": "pc_ocool", "ram0": "pc_ram4_8", "ram1": "pc_ram4_8", "psu0": "hv_power4", "nvme": "pc_m2_512", "fan0": "pc_fan"}},
	"pc_hv5": {"line": "Havron", "label": "Havron Desk 540", "ddr": 5, "build": {"motherboard": "hv_board5", "cpu": "pc_o5_8", "cooler": "pc_ocool", "ram0": "pc_ram5_16", "ram1": "pc_ram5_16", "psu0": "hv_power5", "nvme": "pc_m2_512", "fan0": "pc_fan", "graphics": "pc_gfx8", "sata": "pc_ssd1"}},
	"pc_mesh": {"line": "ATX", "label": "Aeris Mesh · ATX", "ddr": 0, "build": {}},
	"pc_frost": {"line": "ATX", "label": "Aeris Frost · ATX", "ddr": 0, "build": {}},
}

# "line" identifies the product range. Only mainboards and power supplies
# have a proprietary fit. CPU and cooler "brand" describes the processor family.
const PARTS := {
	"dt_board4": {"line": "Deltor", "kind": "motherboard", "label": "Deltor DV4 · VL4 DDR4", "socket": "VL4", "ddr": 4, "brand": "Velqiron"},
	"dt_power4": {"line": "Deltor", "kind": "psu", "label": "Deltor 410 · PSU 350 W", "watts": 350, "ddr": 4},
	"dt_board5": {"line": "Deltor", "kind": "motherboard", "label": "Deltor DV5 · VL5 DDR5", "socket": "VL5", "ddr": 5, "brand": "Velqiron"},
	"dt_power5": {"line": "Deltor", "kind": "psu", "label": "Deltor 510 · PSU 500 W", "watts": 500, "ddr": 5},
	"hv_board4": {"line": "Havron", "kind": "motherboard", "label": "Havron HO4 · OM4 DDR4", "socket": "OM4", "ddr": 4, "brand": "Orvexa"},
	"hv_power4": {"line": "Havron", "kind": "psu", "label": "Havron 440 · PSU 350 W", "watts": 350, "ddr": 4},
	"hv_board5": {"line": "Havron", "kind": "motherboard", "label": "Havron HO5 · OM5 DDR5", "socket": "OM5", "ddr": 5, "brand": "Orvexa"},
	"hv_power5": {"line": "Havron", "kind": "psu", "label": "Havron 540 · PSU 500 W", "watts": 500, "ddr": 5},
	"pc_v4": {"line": "ATX", "kind": "motherboard", "label": "Velqiron VL4 · DDR4", "socket": "VL4", "ddr": 4, "brand": "Velqiron"},
	"pc_v4_4": {"line": "ATX", "kind": "cpu", "label": "Velqiron VL4 · 4C", "socket": "VL4", "ddr": 4, "brand": "Velqiron", "cores": 4},
	"pc_v4_6": {"line": "ATX", "kind": "cpu", "label": "Velqiron VL4 · 6C", "socket": "VL4", "ddr": 4, "brand": "Velqiron", "cores": 6},
	"pc_v5": {"line": "ATX", "kind": "motherboard", "label": "Velqiron VL5 · DDR5", "socket": "VL5", "ddr": 5, "brand": "Velqiron"},
	"pc_v5_8": {"line": "ATX", "kind": "cpu", "label": "Velqiron VL5 · 8C", "socket": "VL5", "ddr": 5, "brand": "Velqiron", "cores": 8},
	"pc_v5_12": {"line": "ATX", "kind": "cpu", "label": "Velqiron VL5 · 12C", "socket": "VL5", "ddr": 5, "brand": "Velqiron", "cores": 12},
	"pc_vcool": {"line": "ATX", "kind": "cooler", "label": "Cool 120 · Velqiron", "brand": "Velqiron"},
	"pc_o4": {"line": "ATX", "kind": "motherboard", "label": "Orvexa OM4 · DDR4", "socket": "OM4", "ddr": 4, "brand": "Orvexa"},
	"pc_o4_4": {"line": "ATX", "kind": "cpu", "label": "Orvexa OM4 · 4C", "socket": "OM4", "ddr": 4, "brand": "Orvexa", "cores": 4},
	"pc_o4_6": {"line": "ATX", "kind": "cpu", "label": "Orvexa OM4 · 6C", "socket": "OM4", "ddr": 4, "brand": "Orvexa", "cores": 6},
	"pc_o5": {"line": "ATX", "kind": "motherboard", "label": "Orvexa OM5 · DDR5", "socket": "OM5", "ddr": 5, "brand": "Orvexa"},
	"pc_o5_8": {"line": "ATX", "kind": "cpu", "label": "Orvexa OM5 · 8C", "socket": "OM5", "ddr": 5, "brand": "Orvexa", "cores": 8},
	"pc_o5_12": {"line": "ATX", "kind": "cpu", "label": "Orvexa OM5 · 12C", "socket": "OM5", "ddr": 5, "brand": "Orvexa", "cores": 12},
	"pc_ocool": {"line": "ATX", "kind": "cooler", "label": "Cool 120 · Orvexa", "brand": "Orvexa"},
	"pc_ram4_8": {"line": "ATX", "kind": "ram", "label": "Flux DDR4 · 8 GB", "ddr": 4, "gb": 8},
	"pc_ram4_16": {"line": "ATX", "kind": "ram", "label": "Flux DDR4 · 16 GB", "ddr": 4, "gb": 16},
	"pc_ram5_16": {"line": "ATX", "kind": "ram", "label": "Flux DDR5 · 16 GB", "ddr": 5, "gb": 16},
	"pc_ram5_32": {"line": "ATX", "kind": "ram", "label": "Flux DDR5 · 32 GB", "ddr": 5, "gb": 32},
	"pc_power450": {"line": "ATX", "kind": "psu", "label": "Volt 450 W · ATX", "watts": 450},
	"pc_power650": {"line": "ATX", "kind": "psu", "label": "Volt 650 W · ATX", "watts": 650},
	"pc_power850": {"line": "ATX", "kind": "psu", "label": "Volt 850 W · ATX", "watts": 850},
	"pc_gfx6": {"line": "ATX", "kind": "gpu", "label": "Nova 6 GB · 186 mm", "gb": 6, "length_mm": 186},
	"pc_gfx8": {"line": "ATX", "kind": "gpu", "label": "Nova 8 GB · 186 mm", "gb": 8, "length_mm": 186},
	"pc_gfx12": {"line": "ATX", "kind": "gpu", "label": "Nova 12 GB · 230 mm", "gb": 12, "length_mm": 230},
	"pc_gfx16": {"line": "ATX", "kind": "gpu", "label": "Nova 16 GB · 270 mm", "gb": 16, "length_mm": 270},
	"pc_ssd1": {"line": "ATX", "kind": "sata", "label": "Pulse SSD 1 TB"},
	"pc_m2_512": {"line": "ATX", "kind": "nvme", "label": "Pulse M.2 512 GB"},
	"pc_m2_1": {"line": "ATX", "kind": "nvme", "label": "Pulse M.2 1 TB"},
	"pc_ssd2": {"line": "ATX", "kind": "sata", "label": "Pulse SSD 2 TB"},
	"pc_m2_2": {"line": "ATX", "kind": "nvme", "label": "Pulse M.2 2 TB"},
	"pc_fan": {"line": "ATX", "kind": "fan", "label": "Air 120 Black"},
	"pc_fan_w": {"line": "ATX", "kind": "fan", "label": "Air 120 Frost"},
}

const OEM_SHELF := [
	"pc_dt4", "pc_dt4", "pc_dt5", "pc_dt5", "pc_hv4", "pc_hv4", "pc_hv5", "pc_hv5",
	"dt_board4", "dt_power4", "dt_board5", "dt_power5", "hv_board4", "hv_power4", "hv_board5", "hv_power5",
	"pdu_eu", "pdu_iec", "cord_pc", "cord_rack", "cord_ups", "power_socket", "lan_socket", "receiver",
	"reel5e", "reel6a", "reel7", "reel8", "patch5e", "patch6a", "patch7", "patch8",
	"anchors", "rj45", "flash", "wifi_pcie", "wifi_usb", "monitor", "keyboard", "mouse",
	"ap_nuvio", "ap_klynt", "ap_lunera", "ap_straton", "vga", "hdmi", "rack_shelf", "usb_ab",
	"", "cord_heavy", "cord_dc", "kvm", "kvm16", "kvm32", "", "",
	"duct20s", "duct20", "duct40", "duct40l", "duct", "duct60l", "duct90", "duct90l",
]
const ATX_SHELF := [
	"pc_mesh", "pc_mesh", "pc_mesh", "pc_mesh", "pc_frost", "pc_frost", "pc_frost", "pc_frost",
	"pc_v4", "pc_v4_4", "pc_v4_6", "pc_ram4_8", "pc_o4", "pc_o4_4", "pc_o4_6", "pc_ram4_16",
	"pc_v5", "pc_v5_8", "pc_v5_12", "pc_ram5_16", "pc_o5", "pc_o5_8", "pc_o5_12", "pc_ram5_32",
	"pc_vcool", "pc_ocool", "paste", "pc_fan", "pc_fan_w", "pc_power450", "pc_power650", "pc_power850",
	"pc_gfx6", "pc_gfx8", "pc_gfx12", "pc_gfx16", "pc_m2_512", "pc_m2_1", "pc_m2_2", "lan_socket",
	"nic", "nic25", "nic10", "nic_sfp", "nic_sfp10", "nic_sfp25", "pc_ssd1", "pc_ssd2",
]
