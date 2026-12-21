extends RefCounted
## Both the speaker and the printed guide use this table. Identify the board
## itself, including the OEM product line, independently of the installed CPU.
const Hardware := preload("res://scripts/hardware.gd")
enum Result { INACTIVE = -1, OK, CPU, COOLER, RAM, DISK, GPU }
const LABELS := [
	"Test zakończony pomyślnie",
	"Procesor • brak lub awaria",
	"Chłodzenie • brak lub awaria",
	"RAM • brak lub awaria",
	"Dysk • brak lub awaria",
	"Awaria karty graficznej"
]
const ACTIONS := [
	"Sprawdź obraz na monitorze lub KVM.",
	"Sprawdź CPU i główne gniazdo.",
	"Sprawdź chłodzenie każdego CPU.",
	"Sprawdź moduły DIMM po kolei.",
	"Sprawdź dyski HDD, SSD i NVMe.",
	"Wyjmij wadliwą kartę i ponów test."
]
# OEM codes start with two tones identifying the board brand.
const PROFILES := [
	{"type":"Serwer","brand":"Velqiron","boards":["motherboard_v4","motherboard"],"codes":[".","-.","..","-..",".--","---"]},
	{"type":"Serwer","brand":"Orvexa","boards":["motherboard_o4","motherboard_amd"],"codes":["..","--","-..",".-","--.","-.-"]},
	{"type":"PC OEM","brand":"Deltor","boards":["dt_board4","dt_board5"],"codes":["....","..-.","..--","...-","..-..","...-."]},
	{"type":"PC OEM","brand":"Havron","boards":["hv_board4","hv_board5"],"codes":["-...","-.-.","-.--","-..-","-.-..","-..-."]},
	{"type":"PC ATX","brand":"Velqiron","boards":["pc_v4","pc_v5"],"codes":[".","...","--","..-","-.-",".--"]},
	{"type":"PC ATX","brand":"Orvexa","boards":["pc_o4","pc_o5"],"codes":["..","-..",".-.","-.","---","--."]}
]

static func profile(board: String) -> int:
	for i in PROFILES.size():
		if board in PROFILES[i].boards:
			return i
	return -1

static func model(board: String) -> String:
	if board.is_empty():
		return "Bez płyty"
	return Hardware.part(board).label.trim_prefix("Płyta ").split(" · ")[0]

# Only read the optional fault flag. POST never creates faults.
static func _working(slot: Dictionary) -> bool:
	return slot.comp!="" and not slot.get("faulty",false)

static func can_start(unit: Node) -> bool:
	return _working(unit._slots.motherboard) and profile(unit._slots.motherboard.comp)>=0

static func check(unit: Node) -> Result:
	if not can_start(unit):
		return Result.INACTIVE
	if not _working(unit._slots.cpu):
		return Result.CPU
	if unit._slots.has("cpu2") and unit._occupied("cpu2") and not _working(unit._slots.cpu2):
		return Result.CPU
	for cpu in unit.CPU_COOLERS:
		if unit._slots.has(cpu) and unit._occupied(cpu) and not _working(unit._slots[unit.CPU_COOLERS[cpu]]):
			return Result.COOLER
	var has_ram := false
	var has_disk := false
	var disk_fault := false
	var gpu_fault := false
	for id in unit._slots:
		if not unit._occupied(id):
			continue
		var slot: Dictionary = unit._slots[id]
		if id.begins_with("ram"):
			if slot.get("faulty",false):
				return Result.RAM
			has_ram = true
		elif Hardware.kind(slot.comp)=="gpu":
			if slot.get("faulty",false):
				gpu_fault = true
		elif is_disk(unit,id):
			has_disk = true
			if slot.get("faulty",false):
				disk_fault = true
	if not has_ram:
		return Result.RAM
	if not has_disk or disk_fault:
		return Result.DISK
	if gpu_fault:
		return Result.GPU
	return Result.OK

static func is_disk(unit: Node, id: String) -> bool:
	return Hardware.kind(unit._slots[id].comp) in ["hdd","ssd","sata","nvme"] and (id not in unit.M2_SLOTS or unit._dep_ok(id))

static func code(unit: Node, result: Result) -> String:
	var index := profile(unit._slots.motherboard.comp)
	if result==Result.INACTIVE or index<0:
		return ""
	return PROFILES[index].codes[result]

static func diagnose(unit: Node) -> String:
	return code(unit,check(unit))

static func marks(pattern: String) -> String:
	return " ".join(pattern.replace(".","•").replace("-","—").split(""))
