extends StaticBody3D

const Kit := preload("res://scripts/installation_kit.gd")
var device_type := "lan_socket"
var faceplate_off := false
var ports := 2
var trunk: Node = null

var _game: Node
var _face_pivot: Node3D
var contacts: Node3D

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_game = get_tree().get_first_node_in_group("game")
	_build()

func _build() -> void:
	_face_pivot = Node3D.new()
	add_child(_face_pivot)
	var face := Kit.model(device_type)
	face.position.z = 0.03
	_face_pivot.add_child(face)
	Kit._box(self, 0, 0, 0, 190, 140, 16, Kit.SLATE)
	refresh_contacts()

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.22, 0.17, 0.11)
	col.shape = bs
	col.position = Vector3(0, 0, 0.05)
	add_child(col)

func refresh_contacts() -> void:
	if device_type!="lan_socket": return
	if contacts: contacts.queue_free()
	contacts = Node3D.new()
	add_child(contacts)
	for side in [-1,1]:
		var x: int = side*44
		var pins := []
		var cable: Node
		for wire in get_meta("permanent",{}).values():
			for i in 2:
				var p: Dictionary = wire.ends[i]
				if i==1 and wire.laying: continue
				if p.unit==self and signf(to_local(wire.Ports.world(p)).x)==side:
					pins = wire.terminations[i]
					cable = wire
		Kit._box(contacts,x,19,13,78,32,9,Kit.INK)
		if cable:
			Kit._disc(contacts,x,-15,13,4,43,cable.color(cable.cable))
			Kit._box(contacts,x,-23,18,19,6,6,Kit.METAL)
		for j in 8:
			var px := x+(j-3.5)*9
			Kit._box(contacts,px,19,19,6,17,5,Kit.GOLD)
			if pins and pins[j]>=0:
				var id: int = pins[j]
				var bar := Kit._box(contacts,px,12,23,3,25,3,Color(preload("res://scripts/termination.gd").PAIR[id]))
				bar.rotation.z = -(j-3.5)*0.07

func get_prompt() -> String:
	var action := "Załóż" if faceplate_off else "Zdejmij"
	return "[E] %s osłonę  |  [R] Zabierz %s" % [action, Kit.ITEMS[device_type]]

func interact(_actor: Node) -> void:
	if get_meta("wired",0)>get_meta("permanent",{}).size():
		_msg("Najpierw odepnij przewody [T]")
		return
	faceplate_off = not faceplate_off
	_animate_face(faceplate_off)

func remove_item(_actor: Node = null) -> void:
	var g := _game
	if get_meta("wired",0)>0:
		_msg("Najpierw odepnij przewody [T]")
		return
	if g != null and g.held_device != "":
		_msg("Najpierw odłóż trzymany przedmiot")
		return
	# take the socket off the trunking and into the player's hand
	if g:
		if trunk and is_instance_valid(trunk) and trunk.has_method("detach_socket"):
			trunk.detach_socket(self)
		g.held_device = device_type
		g._update_held()
		_msg("Zdjęto " + Kit.ITEMS[device_type])
	queue_free()

func _animate_face(open: bool) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if open:
		tw.tween_property(_face_pivot, "position", Vector3(0, -0.17, 0.065), 0.32)
		tw.parallel().tween_property(_face_pivot, "rotation:x", deg_to_rad(-12.0), 0.32)
	else:
		tw.tween_property(_face_pivot, "position", Vector3.ZERO, 0.32)
		tw.parallel().tween_property(_face_pivot, "rotation:x", 0.0, 0.32)

func _msg(text: String) -> void:
	if _game and _game.has_method("_message"):
		_game._message(text)
