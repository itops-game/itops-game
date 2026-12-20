extends StaticBody3D
## One interactive slot/part of a server (empty socket, installed component or lid).
## All behaviour lives in the owning ServerUnit; this body only forwards ray hits.

var slot_id := ""
var server: Node
var interactive := true
var chassis_only_when_loose := false

func _ready() -> void:
	collision_layer = 0 if chassis_only_when_loose else (1 if interactive else 0)
	collision_mask = 0

func get_prompt() -> String:
	if server != null and server.has_method("part_prompt"):
		return server.part_prompt(self)
	return ""

func interact(actor: Node) -> void:
	if server != null and server.has_method("part_interact"):
		server.part_interact(self, actor)

func remove_item(actor: Node) -> void:
	if not interactive or server == null:
		return
	if slot_id != "lid" and server.case_id not in server.Hardware.PC.CASES:
		return
	var parent := server.get_parent()
	if server._on_service_bench() or (parent.has_method("detach_device") and parent.last_device == server):
		parent.remove_item(actor)
