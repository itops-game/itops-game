extends StaticBody3D
## Stół roboczy (strefa serwisowa): połóż tu serwer albo części, otwórz serwer
## w trybie serwisowym (widok od góry) i montuj komponenty z blatu.

var placed_server: Node3D = null
var part_pickups: Array = []

const COMPONENT_TYPES := ["motherboard", "motherboard_dual", "motherboard_amd", "cpu", "cpu_amd", "cooler", "ram", "nic", "raid", "psu", "fan", "ssd", "hdd", "hdd_sled", "paste", "atx_power", "cpu_power", "fan_cable", "sata_power", "sata_data"]
const GRID_X := [-0.85, -0.58, -0.34]
const GRID_Z := [-0.22, 0.02, 0.26]

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.90, 0.02, 0.85)
	col.shape = bs
	col.position = Vector3(-0.25, 0.01, 0)
	add_child(col)

func register_part(p: Node) -> void:
	if not part_pickups.has(p):
		part_pickups.append(p)

func unregister_part(p: Node) -> void:
	part_pickups.erase(p)

func next_part_spot() -> Vector3:
	var valid_parts: Array = []
	for p in part_pickups:
		if is_instance_valid(p):
			valid_parts.append(p)
	part_pickups = valid_parts
	var idx := part_pickups.size()
	if idx >= 9:
		return Vector3.INF
	var col := idx % 3
	var row := idx / 3
	return global_position + Vector3(GRID_X[col], 0.02, GRID_Z[row])

func get_prompt() -> String:
	var g = get_tree().get_first_node_in_group("game")
	var held := str(g.get("held_device")) if g != null else ""
	if held in COMPONENT_TYPES:
		return "[E] Połóż %s na stole roboczym" % g.device_label(held)
	if is_instance_valid(placed_server):
		if held != "":
			return "Odłóż trzymane (Q), aby wziąć serwer ze stołu"
		return "[E] Weź serwer ze stołu roboczego"
	if held == "server":
		return "[E] Połóż serwer na stole roboczym"
	return "Stół roboczy — połóż tu serwer lub części, aby je serwisować"

func interact(_actor: Node) -> void:
	var g = get_tree().get_first_node_in_group("game")
	if g == null:
		return
	var held := str(g.get("held_device"))
	if held in COMPONENT_TYPES:
		if g.has_method("place_component_on_bench"):
			g.place_component_on_bench(self)
		return
	if is_instance_valid(placed_server):
		if g.has_method("take_bench_server"):
			g.take_bench_server(self)
	elif held == "server":
		if g.has_method("place_server_on_bench"):
			g.place_server_on_bench(self)
