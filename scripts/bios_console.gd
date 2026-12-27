extends CanvasLayer
## Direct keyboard focus to a single connected screen and its host.
const Power := preload("res://scripts/device_power.gd")
const Bios := preload("res://scripts/bios.gd")
var field: Node
var host: Node
var display: Node
var hud: CanvasLayer
var image := TextureRect.new()
var mode: int

func _ready() -> void:
	layer = 19
	field = get_parent()
	hud = field.game.hud_hint.get_parent().get_parent()
	var background := ColorRect.new()
	background.color = Color.BLACK
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hide()
	set_process(false)

func _connected(device: Node, source: Node) -> bool:
	if not is_instance_valid(device) or not Power.ready(source):
		return false
	if device.is_in_group("kvm_ports"):
		return device.has_power() and device.hosts[device.selected]==source and device.links[device.selected]==(device.VGA | device.USB)
	return device.device_type=="monitor" and device.device.visible and Power.live(device) and device.video_host==source

func _find_display(source: Node) -> Node:
	for group in ["desk_slots","kvm_ports"]:
		for device in get_tree().get_nodes_in_group(group):
			if _connected(device,source):
				return device
	return null

func handle(event: InputEvent) -> bool:
	if visible:
		if event is InputEventKey and event.pressed and not event.echo and _valid():
			host.bios.handle(event.keycode,event.unicode)
			if not _valid():
				_close()
		return true
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode in Bios.KEYS.values()):
		return false
	if field.player.input_locked and not field.active:
		return false
	var target: Node = field.view.unit if field.active else field.target(field.player.ray.get_collider())
	if not target:
		return false
	var source: Node
	var device: Node
	if target.has_method("post_passed"):
		source = target
		device = _find_display(source)
	elif target.is_in_group("desk_slots") and target.device_type=="monitor":
		source = target.video_host
		device = target
	elif target.has_node("Chassis/Ports"):
		device = target.get_node("Chassis/Ports")
		source = device.hosts[device.selected]
	if not is_instance_valid(source) or not source.bios or source.bios.setup_key!=event.keycode:
		return false
	if not _connected(device,source):
		var message := "Podłącz zasilany monitor lub wybierz kanał KVM z VGA i USB."
		if field.active:
			field.view.notice = message
			field.view.queue_redraw()
		else:
			field.game._message(message)
		return true
	enter(source,device)
	return true

func enter(source: Node, device: Node) -> void:
	if not _connected(device,source) or not source.bios:
		return
	if field.active:
		field.view.close()
	host = source
	display = device
	host.bios.enter()
	image.texture = host.bios.get_texture()
	field.player.input_locked = true
	field.player.velocity = Vector3.ZERO
	mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	hud.hide()
	show()
	set_process(true)

func _valid() -> bool:
	return _connected(display,host) and is_instance_valid(host.bios) and host.bios.setup

func _process(_delta: float) -> void:
	if not _valid():
		if is_instance_valid(host) and host.bios and host.bios.setup:
			host.finish_bios(false)
		_close()

func _close() -> void:
	set_process(false)
	hide()
	image.texture = null
	host = null
	display = null
	hud.show()
	Input.mouse_mode = mode
	field.player._interact_held = true
	field.player._remove_held = true
	field.player.input_locked = false
