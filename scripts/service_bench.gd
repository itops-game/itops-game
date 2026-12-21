extends StaticBody3D
## Stół roboczy (strefa serwisowa): połóż tu serwer albo części, otwórz serwer
## w trybie serwisowym (widok od góry) i montuj komponenty z blatu.

var tools := preload("res://scripts/toolbox.gd").new()
var placed_server: Node3D = null
var part_pickups: Array = []

const Hardware := preload("res://scripts/hardware.gd")
# The origin is at the centre of the server mat, 35 cm right of the bench centre.
const GRID := Vector2(0.126, 0.116)
const BOARD_SPOT := Vector3(-1.639, 0.002, -0.290)
const CAPACITY := 67

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.98, 0.96, 1.04)
	col.shape = bs
	col.position = Vector3(-0.35, -0.479, 0)
	add_child(col)
	# In front of the lid mat, outside the server and component grid.
	tools.position = Vector3(0.77, 0.006, 0.411)
	add_child(tools)
	var drawer := preload("res://scripts/post_drawer.gd").new()
	drawer.position = Vector3(-0.35,-0.23,0.52)
	add_child(drawer)
	for i in Hardware.Kit.TOOLS.size():
		var dock := preload("res://scripts/tool_dock.gd").new()
		dock.device_type = Hardware.Kit.TOOLS[i]
		dock.position = Vector3(-0.88 + i * 0.33, 0.62, -0.33)
		add_child(dock)

func register_part(p: Node) -> void:
	if not part_pickups.has(p):
		part_pickups.append(p)
		p.tree_exiting.connect(unregister_part.bind(p), CONNECT_ONE_SHOT)

func unregister_part(p: Node) -> void:
	part_pickups.erase(p)

func next_part_spot(type: String) -> Vector3:
	# Leave the double-width tray free for a motherboard, even when it comes out last.
	var used := {}
	for p in part_pickups:
		if is_instance_valid(p):
			used[p.position] = true
	var board := to_global(BOARD_SPOT)
	if Hardware.kind(type) == "motherboard" and not used.has(board):
		return board
	for row in range(6, -1, -1):
		for col in range(9, -1, -1):
			if row < 2 and col < 2:
				continue
			var spot := to_global(Vector3(-1.702 + col * GRID.x, 0.002, (row - 3) * GRID.y))
			if not used.has(spot):
				return spot
	return Vector3.INF

func get_prompt() -> String:
	var g = get_tree().get_first_node_in_group("game")
	var held := str(g.get("held_device")) if g != null else ""
	if Hardware.is_part(held):
		return "[E] Połóż %s na stole roboczym" % g.device_label(held)
	if is_instance_valid(placed_server):
		if held != "":
			return "Odłóż trzymane (Q), aby wziąć sprzęt ze stołu"
		return "[E] Serwisuj %s   |   [R] Zabierz ze stołu" % Hardware.label_of(placed_server.case_id)
	if Hardware.is_unit(held):
		return "[E] Połóż %s na stole roboczym" % Hardware.label_of(held)
	return "Stół roboczy — połóż tu komputer, serwer lub części  |  Szuflada POST pod blatem"

func interact(_actor: Node) -> void:
	var g = get_tree().get_first_node_in_group("game")
	if g == null:
		return
	var held := str(g.get("held_device"))
	if Hardware.is_part(held):
		if g.has_method("place_component_on_bench"):
			g.place_component_on_bench(self)
		return
	if is_instance_valid(placed_server):
		if held == "":
			g.enter_service_mode(placed_server)
	elif Hardware.is_unit(held):
		if g.has_method("place_server_on_bench"):
			g.place_server_on_bench(self)

func remove_item(_actor: Node) -> void:
	var game := get_tree().get_first_node_in_group("game")
	if game and is_instance_valid(placed_server):
		game.take_bench_server(self)
