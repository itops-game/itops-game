extends StaticBody3D
## A carryable reference like the screwdriver. Does not occupy the cable hand.
const Model := preload("res://scripts/pc_model.gd")
const Post := preload("res://scripts/post_codes.gd")
const Reader := preload("res://scripts/post_reader.gd")
var taken := false
var reader: Control
var page := 0
var _mode: int
var _hud: CanvasLayer

func _ready() -> void:
	name = "PostBook"
	collision_layer = 0
	collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = Vector3(0.189,0.038,0.240)
	col.position.y = 0.018
	add_child(col)
	var ink := Color("123845")
	var orange := Color("ff7845")
	var paper := Color("fff1cc")
	for h in [2,29]:
		Model._box(self,0,h,0,186,4,236,ink)
	Model._box(self,0,15,0,179,24,229,paper)
	for i in 5:
		Model._box(self,0,6+i*4,0,180,0.6,230,Color("c2b9a2"))
	Model._box(self,-90,15,0,8,30,236,ink)
	Model._box(self,-78,31,0,5,1,236,orange)
	Model._box(self,47,19,114,16,1.3,25,orange)
	Model._tag(self,"IT OPS    /    SERWIS",5,32,-88,13,paper)
	Model._tag(self,"POST",5,32,-35,51,paper)
	for x in [-50,-24,24]:
		Model._box(self,x,32,8,65 if x==24 else 17,1.5,15,orange)
	Model._tag(self,"KODY SYGNAŁÓW",5,32,46,15,paper)
	Model._tag(self,"SERWERY   +   PC",5,32,86,11,paper)

func get_prompt() -> String:
	return "[E] Weź poradnik POST   |   [B] Czytaj"

func interact(_actor: Node) -> void:
	if taken or not collision_layer:
		return
	taken = true
	hide()
	collision_layer = 0
	_open()

func _input(event: InputEvent) -> void:
	if reader or not (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_B):
		return
	var game := get_tree().get_first_node_in_group("game")
	if not game or game.player.input_locked:
		return
	if taken:
		var target: Node = game.field.target(game.player.ray.get_collider())
		if target and target.has_method("post_passed"):
			var match_index := Post.profile(target._slots.motherboard.comp)
			if match_index>=0:
				page = match_index
		_open()
	else:
		game._message("[E] Wysuń szufladę POST pod blatem stołu w magazynie i weź książkę")
	get_viewport().set_input_as_handled()

func _open() -> void:
	if reader:
		return
	var game := get_tree().get_first_node_in_group("game")
	game.player.input_locked = true
	game.player.velocity = Vector3.ZERO
	_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud = game.hud_hint.get_parent().get_parent()
	_hud.hide()
	var overlay := CanvasLayer.new()
	overlay.layer = 18
	game.add_child(overlay)
	reader = Reader.new()
	reader.page = page
	overlay.add_child(reader)
	reader.closed.connect(_close)

func _close() -> void:
	var game := get_tree().get_first_node_in_group("game")
	page = reader.page
	reader.get_parent().queue_free()
	reader = null
	_hud.show()
	Input.mouse_mode = _mode
	game.player._interact_held = true
	game.player._remove_held = true
	game.player.input_locked = false
