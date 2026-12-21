extends RefCounted
## Both the speaker and the printed guide use this table. Identify the board
## itself, including the OEM product line, independently of the installed CPU.
const Hardware := preload("res://scripts/hardware.gd")
enum Result { OK, CPU, COOLER, RAM, BOARD }
const LABELS := ["Test zakończony pomyślnie", "Brak procesora", "Brak chłodzenia", "Brak pamięci RAM", "Brak płyty głównej"]
const ACTIONS := [
	"Sprawdź obraz na monitorze lub KVM.",
	"Obsadź główne gniazdo CPU.",
	"Załóż radiator na każdy procesor.",
	"Włóż przynajmniej jeden moduł DIMM.",
	"Zamontuj płytę na stole serwisowym."
]
# With no board installed the case speaker gives the same long tone on all units.
# Four tones identify OEM boards. The first pair identifies the brand,
# the second pair identifies the result. The case-only tone is independent.
const PROFILES := [
	{"type":"Serwer","brand":"Velqiron","boards":["motherboard_v4","motherboard"],"codes":[".","-.","..","-..","-"]},
	{"type":"Serwer","brand":"Orvexa","boards":["motherboard_o4","motherboard_amd"],"codes":["..","--","-..",".-","-"]},
	{"type":"PC OEM","brand":"Deltor","boards":["dt_board4","dt_board5"],"codes":["....","..-.","..--","...-","-"]},
	{"type":"PC OEM","brand":"Havron","boards":["hv_board4","hv_board5"],"codes":["-...","-.-.","-.--","-..-","-"]},
	{"type":"PC ATX","brand":"Velqiron","boards":["pc_v4","pc_v5"],"codes":[".","...","--","..-","-"]},
	{"type":"PC ATX","brand":"Orvexa","boards":["pc_o4","pc_o5"],"codes":["..","-..",".-.","-.","-"]}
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

static func check(unit: Node) -> Result:
	if not unit._occupied("motherboard"):
		return Result.BOARD
	if not unit._occupied("cpu"):
		return Result.CPU
	if not unit._occupied("cooler") or (unit._slots.has("cpu2") and unit._occupied("cpu2") and not unit._occupied("cooler2")):
		return Result.COOLER
	for slot in unit._slots:
		if slot.begins_with("ram") and unit._occupied(slot):
			return Result.OK
	return Result.RAM

static func code(unit: Node, result: Result) -> String:
	var index := profile(unit._slots.motherboard.comp)
	return PROFILES[maxi(0,index)].codes[result]

static func diagnose(unit: Node) -> String:
	return code(unit,check(unit))

static func marks(pattern: String) -> String:
	return " ".join(pattern.replace(".","•").replace("-","—").split(""))
